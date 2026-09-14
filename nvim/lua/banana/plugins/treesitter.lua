return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")
		local ts_config = require("nvim-treesitter.config")

		ts.setup()

		local parsers = {
			"c",
			"cpp",
			"lua",
			"vim",
			"vimdoc",
			"javascript",
			"typescript",
			"json",
			"python",
			"markdown",
			"markdown_inline",
			"rust",
			"toml",
		}

		-- The main branch dropped ensure_installed, so install the gaps ourselves.
		local installed = ts_config.get_installed("parsers")
		local missing = vim.tbl_filter(function(parser)
			return not vim.tbl_contains(installed, parser)
		end, parsers)
		if #missing > 0 then
			ts.install(missing)
		end

		-- Rescans only when a language is not in the cache, so parsers that finish
		-- installing after startup still get picked up.
		local cache
		local function is_installed(lang)
			if not cache or not cache[lang] then
				cache = {}
				for _, parser in ipairs(ts_config.get_installed("parsers")) do
					cache[parser] = true
				end
			end
			return cache[lang] == true
		end

		-- The main branch dropped highlight.enable and indent.enable too.
		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("banana_treesitter", { clear = true }),
			callback = function(ev)
				local lang = vim.treesitter.language.get_lang(ev.match)
				if not lang or not is_installed(lang) then
					return
				end
				if pcall(vim.treesitter.start, ev.buf, lang) then
					vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
				end
			end,
		})
	end,
}
