vim.o.laststatus = 3
vim.o.showmode = false
local function refresh()
  local c = require("config.theme").palette()
  require("lualine").setup({
    options = {
      globalstatus = true,
      theme = {
        normal = {
          a = { fg = c.bg, bg = c.fg, gui = "bold" },
          b = { fg = c.fg, bg = c.selection },
          c = { fg = c.fg, bg = c.line },
        },
        insert = { a = { fg = c.bg, bg = c.green } },
        visual = { a = { fg = c.bg, bg = c.purple } },
        terminal = { a = { fg = c.bg, bg = c.blue } },
      },
      component_separators = { left = "", right = "" },
      section_separators = { left = "", right = "" },
    },
    sections = {
      lualine_a = { "mode" },
      lualine_b = { "branch", "diagnostics" },
      lualine_c = { { "filename", path = 1, cond = function() return vim.bo.buftype ~= "terminal" end } },
      lualine_x = { "filetype" },
      lualine_y = { "progress", "location" },
      lualine_z = { function() return os.date("%H:%M") end },
    },
  })
end
refresh()
vim.api.nvim_create_autocmd("ColorScheme", { pattern = "writing", callback = refresh })
