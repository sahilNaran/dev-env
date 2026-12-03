-- Discovers the language modules next to this file and merges what they
-- declare. The generic plugin files read the merged tables, so copying only
-- some modules (as devnvim does for a dev container) scaffolds the config for
-- just those languages. Keep this file and every module free of top-level
-- plugin requires: set.lua loads it before lazy.nvim has run.
local M = {}

-- devnvim exports DEVNVIM=1 inside the container.
M.container = (vim.env.DEVNVIM or "") ~= ""

local function notify(msg, level)
  vim.schedule(function()
    vim.notify("banana.langs: " .. msg, level or vim.log.levels.WARN)
  end)
end

local function discover(dir)
  local names = {}
  for name, kind in vim.fs.dir(dir) do
    local mod = name:match("^(.+)%.lua$")
    if mod and mod ~= "init" and (kind == "file" or kind == "link") then
      names[#names + 1] = mod
    end
  end
  table.sort(names)
  return names
end

local function add_list(dst, src)
  for _, v in ipairs(src or {}) do
    if not vim.tbl_contains(dst, v) then
      dst[#dst + 1] = v
    end
  end
end

local function add_map(dst, src)
  for k, v in pairs(src or {}) do
    dst[k] = v
  end
end

M.names = {}
M.modules = {}
M.parsers, M.tools, M.lsp_exclude = {}, {}, {}
M.dap_adapters, M.dap_setups, M.plugins = {}, {}, {}
M.servers, M.formatters_by_ft, M.linters_by_ft = {}, {}, {}
M.format_timeout_ms, M.options_by_ft = {}, {}

local here = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))

for _, name in ipairs(discover(here)) do
  local ok, mod = pcall(require, "banana.langs." .. name)
  if not ok then
    notify(("failed to load %s: %s"):format(name, mod), vim.log.levels.ERROR)
  elseif type(mod) ~= "table" then
    notify(name .. " did not return a table", vim.log.levels.ERROR)
  else
    M.names[#M.names + 1] = name
    M.modules[name] = mod
    add_list(M.parsers, mod.parsers)
    add_map(M.servers, mod.servers)
    add_list(M.lsp_exclude, mod.lsp_exclude)
    add_list(M.tools, mod.tools)
    add_map(M.formatters_by_ft, mod.formatters_by_ft)
    add_map(M.linters_by_ft, mod.linters_by_ft)
    add_map(M.format_timeout_ms, mod.format_timeout_ms)
    add_map(M.options_by_ft, mod.options_by_ft)
    if mod.dap then
      add_list(M.dap_adapters, mod.dap.adapters)
      if mod.dap.setup then
        M.dap_setups[#M.dap_setups + 1] = mod.dap.setup
      end
    end
    vim.list_extend(M.plugins, mod.plugins or {})
  end
end

if not M.modules.base then
  notify("base.lua is missing, so lua_ls, stylua, and the markdown parsers are absent")
end

-- Finds an executable on PATH while ignoring Mason's own bin directory. With
-- probe set it also runs `--version`, because rustup ships proxy shims that
-- exist but fail when the component isn't installed.
local found = {}
function M.system_bin(bin, probe)
  local key = bin .. (probe and "?" or "")
  if found[key] ~= nil then
    return found[key]
  end
  local mason_bin = vim.fs.normalize(vim.fn.stdpath("data") .. "/mason/bin")
  local result = false
  for dir in vim.gsplit(vim.env.PATH or "", ":", { plain = true, trimempty = true }) do
    local candidate = dir .. "/" .. bin
    if vim.fs.normalize(dir) ~= mason_bin and vim.fn.executable(candidate) == 1 then
      result = candidate
      break
    end
  end
  if result and probe then
    local ok, res = pcall(function()
      return vim.system({ result, "--version" }):wait(3000)
    end)
    if not ok or res.code ~= 0 then
      result = false
    end
  end
  found[key] = result
  return result
end

-- Splits the declared servers into those Mason should install and those to
-- enable straight from PATH. Only the container prefers PATH, so the host
-- keeps installing everything through Mason. Call this before mason.setup(),
-- which prepends Mason's bin directory to PATH.
function M.lsp_servers()
  local mason, system = {}, {}
  for name in pairs(M.servers) do
    local cmd
    if M.container then
      local ok, cfg = pcall(function()
        return vim.lsp.config[name]
      end)
      cmd = ok and cfg and type(cfg.cmd) == "table" and cfg.cmd[1] or nil
    end
    if cmd and M.system_bin(cmd) then
      system[#system + 1] = name
    else
      mason[#mason + 1] = name
    end
  end
  table.sort(mason)
  table.sort(system)
  return mason, system
end

-- Everything Mason should install: tools, servers not taken from PATH, and
-- debug adapters. mason-tool-installer takes all three (it maps server and
-- adapter names to packages) and waits for Mason's registry to download
-- first. The ensure_installed lists of mason-lspconfig and mason-nvim-dap
-- don't wait, so on a fresh install they skip everything.
function M.mason_packages()
  local packages = vim.deepcopy(M.mason_tools())
  add_list(packages, (M.lsp_servers()))
  add_list(packages, M.dap_adapters)
  return packages
end

-- Tools for mason-tool-installer. In the container, tools the image already
-- provides are skipped. Every tool listed by the modules has a binary of the
-- same name, which is what makes this check possible.
function M.mason_tools()
  if not M.container then
    return M.tools
  end
  return vim.tbl_filter(function(tool)
    return not M.system_bin(tool, true)
  end, M.tools)
end

return M
