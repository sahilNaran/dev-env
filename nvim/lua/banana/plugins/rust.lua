return {
  {
    "mrcjkb/rustaceanvim",
    version = "^6",
    -- The plugin lazy-loads itself on rust files, so no ft/lazy keys here.
    lazy = false,
    init = function()
      -- A function is evaluated when rustaceanvim loads, which keeps the
      -- cmp_nvim_lsp require off the startup path.
      vim.g.rustaceanvim = function()
        return {
          server = {
            capabilities = require("cmp_nvim_lsp").default_capabilities(),
            on_attach = function(_, bufnr)
              local map = function(lhs, rhs, desc)
                vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
              end

              map("<leader>ra", "<cmd>RustLsp codeAction<cr>", "Rust code action")
              map("<leader>rr", "<cmd>RustLsp runnables<cr>", "Rust runnables")
              map("<leader>rd", "<cmd>RustLsp debuggables<cr>", "Rust debuggables")
              map("<leader>rt", "<cmd>RustLsp testables<cr>", "Rust testables")
              map("<leader>rm", "<cmd>RustLsp expandMacro<cr>", "Expand macro")
              map("<leader>rc", "<cmd>RustLsp openCargo<cr>", "Open Cargo.toml")
              map("<leader>rp", "<cmd>RustLsp parentModule<cr>", "Parent module")
              map("<leader>re", "<cmd>RustLsp explainError<cr>", "Explain error")
              map("<leader>rD", "<cmd>RustLsp renderDiagnostic<cr>", "Render diagnostic")
              map("<leader>rh", function()
                vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
              end, "Toggle inlay hints")

              vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })

              -- lsp.lua's LspAttach autocmd runs after on_attach and would
              -- clobber K, so claim it once that has settled.
              vim.schedule(function()
                map("K", "<cmd>RustLsp hover actions<cr>", "Hover actions")
              end)
            end,
            default_settings = {
              ["rust-analyzer"] = {
                cargo = {
                  allFeatures = true,
                  buildScripts = { enable = true },
                },
                checkOnSave = true,
                check = {
                  command = "clippy",
                  extraArgs = { "--no-deps" },
                },
                procMacro = { enable = true },
                inlayHints = {
                  parameterHints = { enable = true },
                  typeHints = { enable = true },
                  closureReturnTypeHints = { enable = "with_block" },
                },
              },
            },
          },
        }
      end
    end,
  },
  {
    "saecki/crates.nvim",
    tag = "stable",
    event = { "BufRead Cargo.toml" },
    opts = {
      completion = {
        crates = { enabled = true },
      },
      -- Acts as an LSP source, so the existing nvim_lsp cmp source picks it up.
      lsp = {
        enabled = true,
        actions = true,
        completion = true,
        hover = true,
      },
    },
  },
}
