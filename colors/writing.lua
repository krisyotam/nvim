local c = require("config.theme").palette()
vim.cmd("highlight clear")
vim.g.colors_name = "writing"

local function hi(groups, opts)
  for group in groups:gmatch("%S+") do
    vim.api.nvim_set_hl(0, group, opts)
  end
end

-- Keep the same ink in every split, including the inactive editor.
hi("Normal NormalNC NormalFloat SignColumn FoldColumn NvimTreeNormal NvimTreeNormalNC", { bg = c.bg, fg = c.fg })
hi("EndOfBuffer NvimTreeEndOfBuffer", { fg = c.bg, bg = c.bg })
hi("CursorLine ColorColumn Pmenu PmenuSbar Folded", { bg = c.line })
hi("CursorLineNr TabLineSel WinBar", { fg = c.fg, bg = c.line, bold = true })
hi("LineNr LineNrAbove LineNrBelow NonText Conceal SpecialKey NvimTreeFolderIcon", { fg = c.muted })
hi("WinSeparator VertSplit FloatBorder NvimTreeWinSeparator", { fg = c.dim, bg = c.bg })
hi("StatusLine StatusLineNC TabLine TabLineFill WinBarNC", { fg = c.muted, bg = c.line })
hi("Cursor", { fg = c.bg, bg = c.fg })
hi("Search PmenuSel Visual VisualNOS", { bg = c.selection, fg = c.fg })
hi("IncSearch CurSearch MatchParen", { bg = c.match, fg = c.fg })
hi("PmenuThumb", { bg = c.dim })
hi("Title NvimTreeRootName", { fg = c.fg, bold = true })
hi("Directory NvimTreeFolderName NvimTreeOpenedFolderName Question MoreMsg", { fg = c.fg })
hi("ErrorMsg WarningMsg DiagnosticError GitSignsDelete", { fg = c.red })
hi("DiagnosticWarn", { fg = c.purple })
hi("DiagnosticInfo GitSignsChange", { fg = c.blue })
hi("DiagnosticHint GitSignsAdd", { fg = c.green })
hi("SpellBad", { undercurl = true, sp = c.red })
hi("SpellCap", { undercurl = true, sp = c.blue })
hi("SpellRare", { undercurl = true, sp = c.purple })
hi("SpellLocal", { undercurl = true, sp = c.green })
hi("DiffAdd", { bg = c.add })
hi("DiffChange", { bg = c.change })
hi("DiffDelete", { bg = c.delete, fg = c.red })
hi("DiffText", { bg = c.text })
hi([[
  Comment Constant String Character Number Boolean Float Identifier Function Statement
  Conditional Repeat Label Operator Keyword Exception PreProc Include Define Macro
  PreCondit Type StorageClass Structure Typedef Special SpecialChar Tag Delimiter
  SpecialComment Debug Underlined Error Todo @variable @property @module @constructor
]], { fg = c.fg })

for i, color in ipairs({
  c.bg, c.red, c.green, c.purple, c.blue, c.purple, c.green, c.fg,
  c.muted, c.red, c.green, c.purple, c.blue, c.purple, c.green, c.fg,
}) do
  vim.g["terminal_color_" .. (i - 1)] = color
end
