-- Shared entry point for the native pack and lazy.nvim profiles in dots.
local repo = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
local packages = vim.fs.dirname(vim.fn.stdpath("data")) .. "/nvim/site/pack/coding/"
local profile = vim.env.NVIM_APPNAME or "nvim"
local function package_path(path)
  vim.opt.runtimepath:append(packages .. path)
end
vim.opt.runtimepath:prepend(repo)
require("config.theme").setup()

package_path("opt/claudecode.nvim")
require("config.agents").setup()
if profile ~= "write" then
  if profile ~= "code" then
    for _, plugin in ipairs({ "nvim-web-devicons", "lualine.nvim", "gitsigns.nvim" }) do
      package_path("start/" .. plugin)
    end
    require("gitsigns").setup()
  end
  for _, plugin in ipairs({ "plenary.nvim", "diffview.nvim", "oil.nvim", "trouble.nvim" }) do
    package_path("opt/" .. plugin)
  end
  if profile ~= "code" then
    vim.opt.runtimepath:append(vim.fs.dirname(vim.fn.stdpath("data")) .. "/code/site/pack/plugins/start/snacks.nvim")
    require("snacks").setup({ picker = { enabled = true } })
  end
  require("config.editor")
  if not vim.o.loadplugins then vim.cmd("runtime plugin/diffview.lua") end
  package_path("start/nvim-tree.lua")
  require("plugins.nvim-tree")
  if not vim.o.loadplugins then vim.cmd("runtime plugin/nvim-tree.lua") end
  require("plugins.lualine")
  vim.o.winbar = "%{%&filetype == 'NvimTree' ? ' ' : '%=%t %m'%}"
end
