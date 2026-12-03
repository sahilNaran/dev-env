return {
	"WhoIsSethDaniel/mason-tool-installer.nvim",
	-- nvim-lspconfig loads first so server commands are known when deciding
	-- which servers to take from PATH instead of Mason.
	dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
	config = function()
		require("mason-tool-installer").setup({
			-- Tools, language servers, and debug adapters from lua/banana/langs/*.lua.
			ensure_installed = require("banana.langs").mason_packages(),
			auto_update = false,
			run_on_start = true,
		})
	end,
}
