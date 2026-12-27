local api = vim.api
local function width()
  return math.max(20, math.min(46, math.floor(vim.o.columns * 0.23)))
end
require("nvim-tree").setup({
  view = { side = "left", width = width },
  filters = { dotfiles = true },
  renderer = { root_folder_label = ":~", icons = { show = { git = true } } },
  sync_root_with_cwd = true,
  update_focused_file = { enable = true },
})
local tree = require("nvim-tree.api").tree
local function open()
  if vim.bo.buftype ~= "" or vim.o.diff or tree.is_visible() then return end
  local path = api.nvim_buf_get_name(0)
  local dir = vim.fn.isdirectory(path) == 1
  if dir then vim.cmd.enew() end
  local editor = api.nvim_get_current_win()
  tree.open({ path = dir and path or vim.fs.root(path, ".git") or vim.fn.getcwd(), find_file = not dir })
  if not dir and path ~= "" then api.nvim_set_current_win(editor) end
end
api.nvim_create_autocmd("VimEnter", {
  once = true,
  callback = function()
    -- Tiling window managers may resize the terminal just after VimEnter.
    if vim.o.columns >= 95 or vim.fn.isdirectory(api.nvim_buf_get_name(0)) == 1 then
      open()
    else
      vim.defer_fn(function() if vim.o.columns >= 95 then open() end end, 350)
    end
  end,
})
vim.keymap.set("n", "<leader>e", function() tree.toggle() end, { desc = "Toggle explorer" })
