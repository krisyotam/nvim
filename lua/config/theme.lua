local M = {}
-- Share the choice across NVIM_APPNAME profiles, outside the checkout.
local state = vim.fs.dirname(vim.fn.stdpath("state")) .. "/nvim/writing-mode"

local palettes = {
  dark = {
    bg = "#1a1a1a", fg = "#c8c8c8", dim = "#585858", muted = "#999999",
    line = "#222222", selection = "#333333", match = "#444444",
    red = "#cc6666", blue = "#6699cc", purple = "#b294bb", green = "#8abeb7",
    add = "#1d2e1d", change = "#2e2e1d", delete = "#2e1d1d", text = "#3e3e1d",
  },
  light = {
    bg = "#fafafa", fg = "#333333", dim = "#bcbcbc", muted = "#707070",
    line = "#f1f1f1", selection = "#e0e0e0", match = "#cccccc",
    red = "#ac4141", blue = "#5a6a8c", purple = "#7a5a8c", green = "#476f47",
    add = "#e1efe1", change = "#f2efd9", delete = "#f6e1e1", text = "#e6dfac",
  },
}

function M.palette()
  return palettes[vim.o.background]
end

function M.wrapped()
  local c = M.palette()
  return { bg = c.bg, fg = c.fg, dim = c.dim, accents = { c.green, c.blue, c.red, c.purple } }
end

local function apply(mode)
  vim.o.background = mode
  vim.cmd.colorscheme("writing")
  vim.g.limelight_conceal_guifg = M.palette().dim
end

function M.setup()
  local saved = vim.fn.filereadable(state) == 1 and vim.fn.readfile(state)[1]
  apply(saved == "light" and "light" or "dark")
  vim.keymap.set("n", "<leader>p", function()
    apply(vim.o.background == "dark" and "light" or "dark")
    vim.fn.mkdir(vim.fs.dirname(state), "p")
    vim.fn.writefile({ vim.o.background }, state)
  end, { desc = "Toggle Writing light / dark" })
end

return M
