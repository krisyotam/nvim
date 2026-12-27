-- lualine (statusline)
require("lualine").setup({
  options = {
    -- acme tag colors: tagcols[BACK] #EAFFFF, [HIGH] #9EEEEE, [BORD] #8888CC
    theme = {
      normal = {
        a = { fg = "#000000", bg = "#EAFFFF" },
        b = { fg = "#000000", bg = "#EAFFFF" },
        c = { fg = "#000000", bg = "#EAFFFF" },
      },
      insert = {
        a = { fg = "#000000", bg = "#9EEEEE" },
      },
      visual = {
        a = { fg = "#000000", bg = "#EEEE9E" },
      },
      command = {
        a = { fg = "#000000", bg = "#8888CC" },
      },
      inactive = {
        c = { fg = "#000000", bg = "#EAFFFF" },
      },
    },
    icons_enabled = false,
    component_separators = { left = "|", right = "|" },
    section_separators = { left = "", right = "" },
  },
  sections = {
    lualine_a = { "mode" },
    lualine_b = { "branch" },
    lualine_c = { "filename" },
    lualine_x = { "filetype" },
    lualine_y = { "progress" },
    lualine_z = { "location" },
  },
})

-- Wrapped: lines changed + time per project, :Wrapped for the dashboard
require("wrapped").setup({
  unit = "lines",
  goals = { units = 50000, hours = 1000, top = 50 },
  -- acme palette from colors/vacme.lua: black rules on pale yellow
  border = "single",
  colors = {
    bg = "#FFFFEA", fg = "#000000", dim = "#99994C",
    accents = { "#448844", "#000099", "#AA0000", "#8888CC" },
  },
})
