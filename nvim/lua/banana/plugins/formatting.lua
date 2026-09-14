return {
	"stevearc/conform.nvim",
	config = function()
		require("conform").setup({
			formatters_by_ft = {
				lua = { "stylua" },
				javascript = { "prettier" },
				typescript = { "prettier" },
				javascriptreact = { "prettier" },
				typescriptreact = { "prettier" },
				css = { "prettier" },
				html = { "prettier" },
				json = { "prettier" },
				markdown = { "prettier" },
				cpp = { "clang_format" },
				python = { "ruff_format" },
			},
			-- Rust has no conform formatter here, so it falls back to rust-analyzer,
			-- which shells out to rustfmt and needs longer than the default budget.
			format_on_save = function(bufnr)
				local slow = vim.bo[bufnr].filetype == "rust"
				return { timeout_ms = slow and 2000 or 500, lsp_fallback = true }
			end,
		})
	end,
}
