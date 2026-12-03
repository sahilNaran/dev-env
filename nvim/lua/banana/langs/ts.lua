return {
  -- javascriptreact buffers use the javascript parser; typescriptreact needs tsx.
  parsers = { "javascript", "typescript", "tsx" },
  servers = { ts_ls = {} },
  tools = { "prettier", "eslint_d" },
  formatters_by_ft = {
    javascript = { "prettier" },
    typescript = { "prettier" },
    javascriptreact = { "prettier" },
    typescriptreact = { "prettier" },
    css = { "prettier" },
    html = { "prettier" },
  },
  linters_by_ft = {
    javascript = { "eslint_d" },
    typescript = { "eslint_d" },
    javascriptreact = { "eslint_d" },
    typescriptreact = { "eslint_d" },
  },
}
