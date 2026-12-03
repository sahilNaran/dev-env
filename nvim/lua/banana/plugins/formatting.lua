return {
	"stevearc/conform.nvim",
	config = function()
		local langs = require("banana.langs")
		require("conform").setup({
			formatters_by_ft = langs.formatters_by_ft,
			-- Slow formatters (rust-analyzer shelling out to rustfmt) get a longer budget.
			format_on_save = function(bufnr)
				local timeout = langs.format_timeout_ms[vim.bo[bufnr].filetype] or 500
				return { timeout_ms = timeout, lsp_format = "fallback" }
			end,
		})
	end,
}
