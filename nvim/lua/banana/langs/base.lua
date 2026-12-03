-- Always copied into a dev container: Lua for the config itself, plus the
-- data formats and markdown parsers that the generic plugins rely on.
local container = (vim.env.DEVNVIM or "") ~= ""

return {
  parsers = { "lua", "vim", "vimdoc", "json", "toml", "markdown", "markdown_inline" },
  servers = { lua_ls = {} },
  -- Mason builds luacheck with luarocks, which dev container images rarely have.
  tools = container and { "stylua", "prettier" } or { "stylua", "luacheck", "prettier" },
  formatters_by_ft = {
    lua = { "stylua" },
    json = { "prettier" },
    markdown = { "prettier" },
  },
  linters_by_ft = container and {} or { lua = { "luacheck" } },
}
