-- Neovim configuration
-- keymaps are in lua/config/mappings.lua
-- install a patched font & ensure your terminal supports glyphs
-- enjoy :D

-- auto install vim-plug and plugins, if not found
local data_dir = vim.fn.stdpath('data')
if vim.fn.empty(vim.fn.glob(data_dir .. '/site/autoload/plug.vim')) == 1 then
	vim.cmd('silent !curl -fLo ' .. data_dir .. '/site/autoload/plug.vim --create-dirs https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim')
	vim.o.runtimepath = vim.o.runtimepath
	local plug = data_dir .. '/site/autoload/plug.vim'
  vim.cmd.source(plug)
end

local vim = vim
local Plug = vim.fn['plug#']

vim.g.start_time = vim.fn.reltime()
vim.loader.enable() --  SPEEEEEEEEEEED 
vim.call('plug#begin')

Plug('coder/claudecode.nvim')
Plug('stevearc/oil.nvim')
Plug('nvim-lua/plenary.nvim')
Plug('sindrets/diffview.nvim')
Plug('folke/trouble.nvim')
Plug('folke/snacks.nvim')
Plug('nvim-lualine/lualine.nvim') --statusline
Plug('nvim-tree/nvim-web-devicons') --pretty icons
Plug('folke/which-key.nvim') --mappings popup
Plug('romgrk/barbar.nvim') --bufferline
Plug('goolord/alpha-nvim') --pretty startup
Plug('nvim-treesitter/nvim-treesitter', { branch = 'master' }) --improved syntax
Plug('mfussenegger/nvim-lint') --async linter
Plug('nvim-tree/nvim-tree.lua') --file explorer
Plug('windwp/nvim-autopairs') --autopairs 
Plug('lewis6991/gitsigns.nvim') --git
Plug('numToStr/Comment.nvim') --easier comments
Plug('catgoose/nvim-colorizer.lua') --color highlight
Plug('ibhagwan/fzf-lua') --fuzzy finder and grep
Plug('numToStr/FTerm.nvim') --floating terminal
Plug('ron-rs/ron.vim') --ron syntax highlighting
Plug('MeanderingProgrammer/render-markdown.nvim') --render md inline
Plug('emmanueltouzery/decisive.nvim') --view csv files
Plug('folke/twilight.nvim') --surrounding dim

vim.call('plug#end')
for _, spec in pairs(vim.g.plugs) do
  if vim.fn.isdirectory(spec.dir) == 0 then
    vim.cmd('PlugInstall --sync')
    break
  end
end

vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
vim.g.mapleader = " "
require("config.options")
require("config.theme").setup()
require("config.mappings")
require("config.autocmd")
require("snacks").setup({ picker = { enabled = true } })
require("config.editor")
require("config.agents").setup()
vim.o.winbar = "%{%&filetype == 'NvimTree' ? ' ' : '%=%t %m'%}"
for _, plugin in ipairs({
  "nvim-tree", "gitsigns", "lualine", "barbar", "colorizer", "comment",
  "nvim-lint", "render-markdown", "autopairs", "fterm", "fzf-lua",
  "treesitter", "twilight", "which-key",
}) do
  require("plugins." .. plugin)
end
