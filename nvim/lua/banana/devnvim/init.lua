-- devnvim integration.
--
-- On the host this adds :DevOpen, which runs bin/devnvim to start the
-- project's dev container and a Neovim server inside it, then moves this UI
-- into that server with :connect. Inside the container (DEVNVIM is set) it
-- sets up the clipboard, PATH, and shell for that environment and adds
-- :DevBack to return to the host session.
local M = {}

M.container = (vim.env.DEVNVIM or "") ~= ""

local function notify(msg, level)
  vim.notify("devnvim: " .. msg, level or vim.log.levels.INFO)
end

local function setup_container()
  -- Neovim and the tree-sitter CLI live in the data volume. Node lives there
  -- too but goes last, so a node the project's image provides wins.
  local bin = vim.env.DEVNVIM_BIN
  if bin and bin ~= "" then
    vim.env.PATH = bin .. ":" .. (vim.env.PATH or "")
  end
  local fallback = vim.env.DEVNVIM_FALLBACK_PATH
  if fallback and fallback ~= "" then
    vim.env.PATH = (vim.env.PATH or "") .. ":" .. fallback
  end

  -- There is no clipboard tool in the container. Copy with OSC 52 so the host
  -- terminal writes the system clipboard. Paste reads the unnamed register
  -- instead of asking the terminal, because most terminals refuse OSC 52 reads
  -- and Neovim would wait for a reply. Use the terminal's own paste to bring
  -- text in from the host.
  local osc52 = require("vim.ui.clipboard.osc52")
  local function paste_unnamed()
    return { vim.fn.getreg('"', 1, true), vim.fn.getregtype('"') }
  end
  vim.g.clipboard = {
    name = "OSC 52 (devnvim)",
    copy = { ["+"] = osc52.copy("+"), ["*"] = osc52.copy("*") },
    paste = { ["+"] = paste_unnamed, ["*"] = paste_unnamed },
  }

  -- Shell commands and :terminal shouldn't inherit the variables that point
  -- this Neovim at the devnvim volume, or tools such as gh would look there
  -- for their own config. 'shell' becomes a small wrapper script rather than
  -- a command with arguments, because plugins such as lazy.nvim spawn it
  -- directly as a program. The wrapper carries the real shell's name, because
  -- Neovim picks 'shellpipe' and 'shellredir' from it (without that, :make
  -- loses compiler errors written to stderr).
  local real_shell = vim.env.SHELL
  if not real_shell or real_shell == "" then
    local passwd = vim.uv.os_get_passwd()
    real_shell = passwd and passwd.shell and passwd.shell ~= "" and passwd.shell or "/bin/sh"
  end
  local wrapper = vim.fs.joinpath(vim.fn.stdpath("state"), "devnvim", "shell", vim.fs.basename(real_shell))
  local script = {
    "#!/bin/sh",
    "unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME DEVNVIM",
    "exec '" .. real_shell:gsub("'", [['\'']]) .. "' \"$@\"",
  }
  if vim.fn.filereadable(wrapper) == 0 or not vim.deep_equal(vim.fn.readfile(wrapper), script) then
    vim.fn.mkdir(vim.fs.dirname(wrapper), "p")
    vim.fn.writefile(script, wrapper)
    vim.uv.fs_chmod(wrapper, tonumber("755", 8))
  end
  vim.o.shell = wrapper

  local function host()
    local addr = vim.g.devnvim_host_server
    return type(addr) == "string" and addr ~= "" and addr or nil
  end

  -- Called by `devnvim prepare` over RPC before :DevOpen attaches. Reports the
  -- attached windows and the current return address, and records the new
  -- address only when no window is attached, so one window can't overwrite
  -- another's way back.
  function M.handshake(opts)
    local uis = #vim.api.nvim_list_uis()
    local previous = host() or ""
    if opts and opts.set and opts.set ~= 0 and uis == 0 then
      vim.g.devnvim_host_server = opts.addr ~= "" and opts.addr or nil
    end
    return vim.json.encode({ uis = uis, previous = previous })
  end

  vim.api.nvim_create_user_command("DevBack", function(opts)
    local addr = host()
    if not addr then
      return notify("no host session to return to; use :detach to leave Neovim running", vim.log.levels.WARN)
    end
    vim.cmd({ cmd = "connect", args = { addr }, bang = opts.bang })
    -- That session has its UI back, so later UIs here mustn't return to it.
    vim.g.devnvim_host_server = nil
  end, {
    bang = true,
    desc = "Move this UI back to the host Neovim session (! also stops the container Neovim)",
  })

  vim.api.nvim_create_user_command("DevStatus", function()
    local lines = {
      "project:   " .. (vim.env.DEVNVIM_PROJECT or "?"),
      "languages: " .. ((vim.env.DEVNVIM_LANGS or "") ~= "" and vim.env.DEVNVIM_LANGS or "none"),
      "server:    " .. vim.v.servername,
      "host:      " .. (host() or "none (:detach to leave)"),
    }
    vim.api.nvim_echo({ { table.concat(lines, "\n") } }, false, {})
  end, { desc = "Show devnvim container details" })

  -- Quitting the container Neovim hands the UI back to the host session it
  -- came from, if that session was kept.
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("banana_devnvim", { clear = true }),
    callback = function()
      local addr = host()
      if addr then
        pcall(vim.cmd.connect, addr)
      end
    end,
  })
end

local function devnvim_cmd()
  if vim.fn.executable("devnvim") == 1 then
    return "devnvim"
  end
  local candidates = { vim.fn.expand("~/.local/bin/devnvim") }
  local config = vim.uv.fs_realpath(vim.fn.stdpath("config"))
  if config then
    candidates[#candidates + 1] = vim.fs.joinpath(vim.fs.dirname(config), "bin", "devnvim")
  end
  for _, candidate in ipairs(candidates) do
    if vim.fn.executable(candidate) == 1 then
      return candidate
    end
  end
end

-- A session with nothing but empty, unmodified buffers can be stopped when
-- the UI leaves it; anything else is kept so :DevBack can return to it.
local function pristine()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and (vim.api.nvim_buf_get_name(buf) ~= "" or vim.bo[buf].modified) then
      return false
    end
  end
  return true
end

-- :connect needs the built-in terminal UI; GUIs don't implement it.
local function has_tui()
  for _, ui in ipairs(vim.api.nvim_list_uis()) do
    if ui.stdout_tty then
      return true
    end
  end
  return false
end

local PROGRESS_ID = "banana.devnvim.open"
local PREPARE_TIMEOUT_MS = 30 * 60 * 1000

local function progress(msg, status)
  vim.api.nvim_echo({ { msg } }, status ~= "running", {
    id = PROGRESS_ID,
    kind = "progress",
    source = "devnvim",
    title = "devnvim",
    status = status,
  })
end

-- Runs devnvim in a terminal tab. Used for --tty and whenever :connect
-- isn't possible.
local function open_terminal(cmd, args, cwd)
  vim.cmd.tabnew()
  vim.fn.jobstart(vim.list_extend({ cmd }, args), { term = true, cwd = cwd })
  vim.cmd.startinsert()
end

-- Records `addr` as the container's return address, without blocking the UI
-- (the container Neovim may be slow to answer), then calls `done(ok)`.
local function record_host(sock, addr, done)
  local expr = ("luaeval('require(\"banana.devnvim\").handshake(_A)', {'set': v:true, 'addr': '%s'})"):format(
    (addr:gsub("'", "''"))
  )
  vim.system({ vim.v.progpath, "--headless", "--server", sock, "--remote-expr", expr }, { text = true, timeout = 15000 }, function(res)
    local ok, info = pcall(vim.json.decode, res.stdout or "")
    vim.schedule(function()
      done(res.code == 0 and ok and type(info) == "table" and info.uis == 0)
    end)
  end)
end

local function setup_host()
  local running = false

  local function attach(info, stop_host, cmd, fallback_args, cwd)
    local function fallback(reason)
      progress("opening a terminal session instead", "success")
      notify(reason .. ", so the container Neovim opens in a terminal tab instead", vim.log.levels.WARN)
      open_terminal(cmd, fallback_args, cwd)
    end
    if info.attach == "tty" then
      return fallback(info.reason ~= "" and info.reason or "the socket bridge isn't available")
    end
    if info.state == "prompt" or info.state == "busy" then
      progress(info.state, "failed")
      return notify(
        (info.state == "prompt" and "Neovim in the container is waiting at a prompt" or "Neovim in the container is busy")
          .. "; run `devnvim attach` in a terminal to reach it, or try again shortly",
        vim.log.levels.WARN
      )
    end
    -- One window at a time: the container keeps a single return address.
    if (info.attachedUis or -1) > 0 then
      progress("already open elsewhere", "failed")
      return notify(
        "the container Neovim already has a window attached; use :DevBack or :detach there first, or :DevOpen --tty",
        vim.log.levels.WARN
      )
    end
    if (info.attachedUis or -1) < 0 then
      progress("failed", "failed")
      return notify(
        "couldn't check the container Neovim; if it started before devnvim was updated, quit it (:qa) and try again, or use `devnvim attach`",
        vim.log.levels.WARN
      )
    end
    local previous = info.previousHostServer or ""
    if previous ~= "" and previous ~= vim.v.servername then
      vim.api.nvim_echo({ { "devnvim: an earlier host session may still run at " .. previous, "WarningMsg" } }, true, {})
    end

    local function connect(bang)
      progress("attaching to " .. vim.fs.basename(info.workspace), "success")
      vim.cmd({ cmd = "connect", args = { info.uiSock }, bang = bang })
    end
    -- The session was pristine when :DevOpen started, but prepare can take
    -- minutes. If it has been edited since, keep it and record it as the
    -- return address instead of stopping it.
    if stop_host and not pristine() then
      progress("keeping this session, it changed while the container started", "running")
      return record_host(info.uiSock, vim.v.servername, function(ok)
        if not ok then
          notify("couldn't record this session in the container, so :DevBack won't find it; it stays at " .. vim.v.servername, vim.log.levels.WARN)
        end
        connect(false)
      end)
    end
    connect(stop_host)
  end

  vim.api.nvim_create_user_command("DevOpen", function(opts)
    local cmd = devnvim_cmd()
    if not cmd then
      return notify("devnvim isn't installed; run install.sh in the dev-env repo", vim.log.levels.ERROR)
    end
    if running then
      return notify("already starting a dev container", vim.log.levels.WARN)
    end
    local cwd = vim.fn.getcwd()
    if cwd == "" or vim.fn.isdirectory(cwd) == 0 then
      return notify("the current directory no longer exists; :cd somewhere first", vim.log.levels.ERROR)
    end

    local args, tty, has_path, skip = {}, false, false, false
    for _, arg in ipairs(opts.fargs) do
      if skip then
        skip = false
        args[#args + 1] = arg
      elseif arg == "--tty" then
        tty = true
      elseif arg == "--langs" then
        args[#args + 1] = arg
        skip = true
      elseif arg:sub(1, 1) == "-" then
        args[#args + 1] = arg
      else
        -- Arguments of a command with nargs=* don't get ~ expanded, and a
        -- relative path must not change meaning if the directory changes later.
        args[#args + 1] = vim.fn.fnamemodify(vim.fs.normalize(arg), ":p")
        has_path = true
      end
    end
    if not has_path then
      args[#args + 1] = cwd
    end
    local fallback_args = vim.list_extend({ "open", "--tty" }, args)
    if tty then
      return open_terminal(cmd, fallback_args, cwd)
    end
    -- :connect needs the built-in terminal UI. Check before prepare, which
    -- records this session as the container's return address.
    if not has_tui() then
      notify("this UI can't use :connect, so the container Neovim opens in a terminal tab", vim.log.levels.WARN)
      return open_terminal(cmd, fallback_args, cwd)
    end
    -- The container records where :DevBack and :qa return to. A pristine host
    -- session (or :DevOpen!) is stopped when the UI leaves, so it gets none.
    local stop_host = opts.bang or pristine()

    local tail = {}
    local pending = false
    local timed_out = false
    local proc

    local function on_stderr(_, data)
      if not data then
        return
      end
      for line in data:gmatch("[^\r\n]+") do
        line = line:gsub("\27%[[%d;?]*%a", ""):gsub("^devnvim: ", ""):gsub("^%s+", "")
        if line ~= "" then
          tail[#tail + 1] = line
          if #tail > 12 then
            table.remove(tail, 1)
          end
        end
      end
      if not pending then
        pending = true
        vim.schedule(function()
          pending = false
          if running and tail[#tail] then
            progress(tail[#tail]:sub(1, math.max(vim.v.echospace - 12, 20)), "running")
          end
        end)
      end
    end

    local function on_exit(res)
      vim.schedule(function()
        running = false
        if timed_out then
          progress("timed out", "failed")
          return notify("devnvim prepare didn't finish within 30 minutes:\n" .. table.concat(tail, "\n"), vim.log.levels.ERROR)
        end
        if res.code ~= 0 then
          progress("failed", "failed")
          return notify("failed:\n" .. table.concat(tail, "\n"), vim.log.levels.ERROR)
        end
        local ok, info = pcall(vim.json.decode, res.stdout or "")
        if not ok or type(info) ~= "table" or not info.uiSock then
          progress("failed", "failed")
          return notify("unexpected output from devnvim prepare:\n" .. (res.stdout or ""), vim.log.levels.ERROR)
        end
        attach(info, stop_host, cmd, fallback_args, cwd)
      end)
    end

    local prepare_cmd = { cmd, "--json", "prepare", "--host-server", stop_host and "" or vim.v.servername }

    running = true
    progress("starting the dev container", "running")
    local ok, err = pcall(function()
      -- detach puts devnvim in its own process group, so a timeout can stop
      -- it together with the devcontainer and docker processes it started.
      proc = vim.system(vim.list_extend(prepare_cmd, args), {
        text = true,
        cwd = cwd,
        detach = true,
        stderr = on_stderr,
      }, on_exit)
    end)
    if not ok then
      running = false
      progress("failed", "failed")
      return notify("couldn't start devnvim: " .. tostring(err), vim.log.levels.ERROR)
    end
    vim.defer_fn(function()
      if running and proc and proc.pid then
        timed_out = true
        pcall(vim.uv.kill, -proc.pid, "sigterm")
      end
    end, PREPARE_TIMEOUT_MS)
  end, {
    nargs = "*",
    bang = true,
    complete = "dir",
    desc = "Open this project's dev container in Neovim ([path] [--langs a,b] [--tty]; ! stops this session)",
  })

  vim.api.nvim_create_user_command("DevShell", function(opts)
    local cmd = devnvim_cmd()
    if not cmd then
      return notify("devnvim isn't installed; run install.sh in the dev-env repo", vim.log.levels.ERROR)
    end
    open_terminal(cmd, { "shell", opts.args ~= "" and opts.args or vim.fn.getcwd() })
  end, { nargs = "?", complete = "dir", desc = "Open a shell in this project's dev container" })

  vim.api.nvim_create_user_command("DevStatus", function(opts)
    local cmd = devnvim_cmd()
    if not cmd then
      return notify("devnvim isn't installed; run install.sh in the dev-env repo", vim.log.levels.ERROR)
    end
    -- Asynchronous: a busy container Neovim can take a while to report on.
    vim.system({ cmd, "status", opts.args ~= "" and opts.args or vim.fn.getcwd() }, { text = true, timeout = 60000 }, function(res)
      local out = vim.trim((res.stdout or "") .. (res.stderr or ""))
      vim.schedule(function()
        vim.api.nvim_echo({ { out ~= "" and out or "devnvim status gave no output" } }, true, {})
      end)
    end)
  end, { nargs = "?", complete = "dir", desc = "Show this project's devnvim state" })
end

if M.container then
  setup_container()
else
  setup_host()
end

return M
