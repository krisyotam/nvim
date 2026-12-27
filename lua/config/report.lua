local M = {}
local api = vim.api
function M.open(title)
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  local width = math.min(vim.o.columns - 6, 92)
  local height = math.min(vim.o.lines - 6, 22)
  local win = api.nvim_open_win(buf, true, { relative = "editor", border = "single", style = "minimal",
    width = width, height = height, title = " " .. title .. " ", title_pos = "left",
    row = math.floor((vim.o.lines - height)/2)-1, col = math.floor((vim.o.columns-width)/2) })
  vim.wo[win].wrap = true
  vim.wo[win].linebreak = true
  vim.wo[win].breakindent = true
  vim.wo[win].winbar = ""
  for _, key in ipairs({ "q", "<Esc>" }) do
    vim.keymap.set("n", key, function() api.nvim_win_close(win, true) end, { buffer = buf })
  end
  return { buf = buf, update = function(lines)
    if not api.nvim_buf_is_valid(buf) then return end
    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
  end }
end
return M
