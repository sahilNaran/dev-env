-- Extra plugins declared by lua/banana/langs/*.lua (rustaceanvim, iron.nvim).
-- Copied so lazy.nvim never mutates the aggregator's tables.
return vim.deepcopy(require("banana.langs").plugins)
