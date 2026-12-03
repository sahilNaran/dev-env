return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")
		local ts_config = require("nvim-treesitter.config")

		ts.setup()

		local parsers = require("banana.langs").parsers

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
		local function start(buf, filetype)
			local lang = vim.treesitter.language.get_lang(filetype)
			if not lang or not is_installed(lang) then
				return
			end
			if pcall(vim.treesitter.start, buf, lang) then
				vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			end
		end

		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("banana_treesitter", { clear = true }),
			callback = function(ev)
				start(ev.buf, ev.match)
			end,
		})

		-- The main branch dropped ensure_installed, so install the gaps ourselves.
		-- Buffers opened while they install (on a fresh machine or in a new dev
		-- container) get highlighting once the parsers are ready.
		local installed = ts_config.get_installed("parsers")
		local missing = vim.tbl_filter(function(parser)
			return not vim.tbl_contains(installed, parser)
		end, parsers)
		if #missing > 0 then
			ts.install(missing):await(function()
				vim.schedule(function()
					for _, buf in ipairs(vim.api.nvim_list_bufs()) do
						if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype ~= "" then
							start(buf, vim.bo[buf].filetype)
						end
					end
				end)
			end)
		end
	end,
}
