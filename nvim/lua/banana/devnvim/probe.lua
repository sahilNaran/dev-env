-- devnvim probe: prints the state of the Neovim server at arg[1]. Run with
-- `nvim -l`. It only makes a request Neovim answers straight away, so it
-- doesn't get stuck on a server waiting at a prompt. A server running a :!
-- command answers nothing until the command ends, so callers need a timeout.
--
--   prompt    waiting for input, such as "Press ENTER or type command"
--   running   answering; it may still be starting up
--   down      not reachable

local function say(state)
  io.stdout:write(state, "\n")
end

local ok, chan = pcall(vim.fn.sockconnect, "pipe", arg[1] or "", { rpc = true })
if not ok or chan == 0 then
  return say("down")
end
local ok_mode, mode = pcall(vim.rpcrequest, chan, "nvim_get_mode")
if not ok_mode or type(mode) ~= "table" then
  return say("down")
end
say(mode.blocking and "prompt" or "running")
