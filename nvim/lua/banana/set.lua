vim.opt.number = true
vim.opt.relativenumber = true

vim.opt.clipboard:append("unnamedplus")
vim.opt.backspace = "indent,eol,start"

vim.opt.tabstop = 2
vim.opt.softtabstop = 2
vim.opt.shiftwidth = 2
vim.opt.expandtab = true
vim.opt.smartindent = true

vim.opt.hlsearch = true
vim.opt.incsearch = true
vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.opt.termguicolors = true
vim.opt.signcolumn = "yes"
vim.opt.scrolloff = 8
vim.opt.wrap = false
vim.opt.linebreak = true
vim.opt.breakindent = true

vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.undofile = true

vim.opt.updatetime = 50
vim.opt.isfname:append("@-@")

vim.opt.splitright = true
vim.opt.splitbelow = true

vim.cmd([[highlight WinSeparator guifg=NONE guibg=NONE ctermfg=NONE ctermbg=NONE]])

-- Per-filetype options declared by the language modules (Rust wants 4 spaces).
local options_by_ft = require("banana.langs").options_by_ft
if next(options_by_ft) then
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("banana_indent", { clear = true }),
    pattern = vim.tbl_keys(options_by_ft),
    callback = function(ev)
      for opt, value in pairs(options_by_ft[ev.match]) do
        vim.opt_local[opt] = value
      end
    end,
  })
end

-- Prose reads better wrapped; linebreak and breakindent above keep it tidy.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("banana_prose", { clear = true }),
  pattern = { "markdown", "text", "gitcommit" },
  callback = function()
    vim.opt_local.wrap = true
  end,
})

-- Providers for languages that are not installed; skipping them trims startup.
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
