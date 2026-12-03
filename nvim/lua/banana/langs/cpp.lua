return {
  parsers = { "c", "cpp" },
  servers = { clangd = {} },
  tools = { "clang-format" },
  formatters_by_ft = {
    c = { "clang_format" },
    cpp = { "clang_format" },
  },
  dap = {
    adapters = { "codelldb" },
    -- Runs after mason-nvim-dap.setup(), so these override its defaults.
    setup = function(dap)
      local mason_path = vim.fn.stdpath("data") .. "/mason"
      local codelldb_path = mason_path .. "/packages/codelldb/extension/adapter/codelldb"
      dap.adapters.codelldb = {
        type = "server",
        port = "${port}",
        executable = {
          command = codelldb_path,
          args = { "--port", "${port}" },
        },
      }

      dap.configurations.cpp = {
        {
          name = "Launch (codelldb)",
          type = "codelldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/", "file")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
          args = function()
            local input = vim.fn.input("Args: ")
            return vim.split(input, " ", { trimempty = true })
          end,
        },
      }
      dap.configurations.c = dap.configurations.cpp
    end,
  },
}
