-- devnvim bridge: carries Neovim's RPC stream between a unix socket on the
-- host and the headless server inside the container. Docker Desktop can't
-- share unix sockets across its VM boundary, so the bytes travel over
-- `docker exec -i` instead. Run it with `nvim -l`, which skips the user
-- config. In connect mode stdout is the data channel, so nothing may print.
--
--   nvim -l bridge.lua listen <socket> -- <command> [args...]
--       Accept connections on <socket>. For each one, spawn <command> and
--       pump bytes between the connection and the command's stdin/stdout.
--
--   nvim -l bridge.lua connect <socket>
--       Pump stdin to <socket> and <socket> to stdout until either side ends.

local uv = vim.uv
local mode, address = arg[1], arg[2]
local done = false

-- Reading pauses while this much data waits to be written, so a slow reader
-- can't make the bridge buffer without limit.
local HIGH_WATER = 4 * 1024 * 1024

local function fail(msg)
  io.stderr:write("devnvim bridge: " .. msg .. "\n")
  os.exit(2)
end

local function close(handle)
  if handle and not handle:is_closing() then
    handle:close()
  end
end

-- Copies everything read from `from` into `to`. On EOF or error it shuts down
-- the write side of `to` once queued data is flushed, then calls `on_end`.
local function pump(from, to, on_end)
  local paused = false
  local on_read

  local function resume()
    if paused and to:get_write_queue_size() < HIGH_WATER / 4 and not from:is_closing() then
      paused = false
      from:read_start(on_read)
    end
  end

  on_read = function(err, data)
    if data then
      if to:is_closing() then
        return
      end
      to:write(data, resume)
      if to:get_write_queue_size() > HIGH_WATER then
        paused = true
        from:read_stop()
      end
      return
    end
    from:read_stop()
    if to:is_closing() then
      on_end(err)
      return
    end
    to:shutdown(function()
      on_end(err)
    end)
  end

  from:read_start(on_read)
end

local function wait_until_done()
  while not done do
    vim.wait(60000, function()
      return done
    end, 200)
  end
end

if mode == "connect" then
  if not address then
    fail("usage: connect <socket>")
  end
  local input, output, sock = uv.new_pipe(false), uv.new_pipe(false), uv.new_pipe(false)
  input:open(0)
  output:open(1)
  -- Either side ending ends the session: the UI going away, or the server.
  local function finished()
    close(input)
    close(output)
    close(sock)
    done = true
  end
  sock:connect(address, function(err)
    if err then
      io.stderr:write("devnvim bridge: cannot connect to " .. address .. ": " .. err .. "\n")
      done = true
      return
    end
    pump(input, sock, finished)
    pump(sock, output, finished)
  end)
  wait_until_done()
  return
end

if mode == "listen" then
  if not address or arg[3] ~= "--" or not arg[4] then
    fail("usage: listen <socket> -- <command> [args...]")
  end
  local cmd = {}
  for i = 5, #arg do
    cmd[#cmd + 1] = arg[i]
  end

  -- Leave the terminal's session, so closing the terminal or pressing Ctrl-C
  -- where devnvim was started can't take down windows attached through here.
  pcall(function()
    local ffi = require("ffi")
    ffi.cdef("int setsid(void);")
    ffi.C.setsid()
  end)

  -- The socket grants full control of the container's editor. devnvim keeps
  -- it in a mode 700 directory, and the socket itself is made private too.
  pcall(uv.fs_unlink, address)
  local server = uv.new_pipe(false)
  local ok, err = server:bind(address)
  if not ok then
    fail("cannot bind " .. address .. ": " .. tostring(err))
  end
  uv.fs_chmod(address, tonumber("600", 8))

  local sessions = {}
  server:listen(16, function(listen_err)
    if listen_err then
      return
    end
    local client = uv.new_pipe(false)
    server:accept(client)
    local stdin, stdout = uv.new_pipe(false), uv.new_pipe(false)
    local session = {}

    local function teardown()
      if session.closed then
        return
      end
      session.closed = true
      sessions[session] = nil
      close(client)
      close(stdin)
      close(stdout)
      if session.proc and not session.proc:is_closing() then
        pcall(session.proc.kill, session.proc, "sigterm")
      end
    end

    local proc, spawn_err = uv.spawn(arg[4], { args = cmd, stdio = { stdin, stdout, 2 } }, function()
      close(session.proc)
      -- The command's output normally reaches EOF right after it exits, and
      -- that path flushes it to the client first. This is a backstop.
      local timer = uv.new_timer()
      timer:start(2000, 0, function()
        close(timer)
        teardown()
      end)
    end)
    if not proc then
      io.stderr:write("devnvim bridge: cannot start " .. arg[4] .. ": " .. tostring(spawn_err) .. "\n")
      teardown()
      return
    end
    session.proc = proc
    sessions[session] = true
    -- The client closing its side ends the command's input; the command then
    -- exits and its output reaches EOF.
    pump(client, stdin, function() end)
    -- The command's output ending flushes to the client, then ends the session.
    pump(stdout, client, teardown)
  end)

  local function stop()
    for session in pairs(sessions) do
      if session.proc and not session.proc:is_closing() then
        pcall(session.proc.kill, session.proc, "sigterm")
      end
    end
    close(server)
    pcall(uv.fs_unlink, address)
    done = true
  end
  for _, name in ipairs({ "sigint", "sigterm" }) do
    local signal = uv.new_signal()
    signal:start(name, stop)
  end

  wait_until_done()
  return
end

fail("unknown mode " .. tostring(mode) .. " (expected listen or connect)")
