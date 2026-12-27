-- Kenya Hara "100 Whites" Colorscheme for Neovim
-- Inspired by the subtle variations and quiet beauty found in shades of white
-- Minimal, monochromatic aesthetic

local M = {}

-- Color palette
local colors = {
  -- Light mode
  light = {
    bg = "#fafafa",           -- 0 0% 98% - rice paper
    bg_alt = "#fcfcfc",       -- 0 0% 99% - snow
    bg_subtle = "#f7f7f7",    -- 0 0% 97% - silk
    surface = "#e6e6e6",      -- 0 0% 90% - secondary
    muted = "#ebebeb",        -- 0 0% 92% - mist
    accent = "#f5f5f5",       -- 0 0% 96% - ivory

    fg = "#333333",           -- 0 0% 20% - charcoal
    fg_dim = "#808080",       -- 0 0% 50% - muted text
    fg_subtle = "#4d4d4d",    -- 0 0% 30% - secondary text

    border = "#e0e0e0",       -- 0 0% 88% - stone

    red = "#d94848",          -- destructive
    green = "#5a8c5a",        -- success (muted)
    yellow = "#b8a038",       -- warning (muted)
    blue = "#5a6a8c",         -- info (muted)
    purple = "#7a5a8c",       -- accent (muted)
    cyan = "#5a7a7a",         -- secondary accent (muted)
    orange = "#b87840",       -- tertiary (muted)
  },

  -- Dark mode
  dark = {
    bg = "#121212",           -- 0 0% 7% - deep charcoal
    bg_alt = "#171717",       -- 0 0% 9% - elevated
    bg_subtle = "#1a1a1a",    -- slightly lighter
    surface = "#1f1f1f",      -- 0 0% 12% - surface
    muted = "#1f1f1f",        -- 0 0% 12% - muted surface
    accent = "#1f1f1f",       -- 0 0% 12% - accent surface

    fg = "#d9d9d9",           -- 0 0% 85% - matte white (not pure)
    fg_dim = "#b3b3b3",       -- 0 0% 70% - muted text
    fg_subtle = "#a6a6a6",    -- softer

    border = "#262626",       -- 0 0% 15% - subtle divider

    red = "#804040",          -- destructive (darker)
    green = "#406040",        -- success (muted dark)
    yellow = "#806830",       -- warning (muted dark)
    blue = "#405060",         -- info (muted dark)
    purple = "#504060",       -- accent (muted dark)
    cyan = "#405050",         -- secondary accent (muted dark)
    orange = "#805030",       -- tertiary (muted dark)
  },
}

function M.setup(opts)
  opts = opts or {}
  local style = opts.style or "dark"
  local transparent = opts.transparent or false

  vim.cmd("hi clear")
  if vim.fn.exists("syntax_on") then
    vim.cmd("syntax reset")
  end

  vim.o.termguicolors = true
  vim.g.colors_name = "kenyahara"

  local c = colors[style]
  local bg = transparent and "NONE" or c.bg

  local highlights = {
    -- Editor
    Normal = { fg = c.fg, bg = bg },
    NormalFloat = { fg = c.fg, bg = c.bg_alt },
    NormalNC = { fg = c.fg, bg = bg },

    Cursor = { fg = c.bg, bg = c.fg },
    CursorLine = { bg = c.bg_alt },
    CursorLineNr = { fg = c.fg, bold = true },
    CursorColumn = { bg = c.bg_alt },

    LineNr = { fg = c.fg_dim },
    SignColumn = { fg = c.fg_dim, bg = bg },
    ColorColumn = { bg = c.bg_alt },

    Folded = { fg = c.fg_dim, bg = c.bg_alt },
    FoldColumn = { fg = c.fg_dim, bg = bg },

    VertSplit = { fg = c.border, bg = bg },
    WinSeparator = { fg = c.border, bg = bg },

    StatusLine = { fg = c.fg, bg = c.surface },
    StatusLineNC = { fg = c.fg_dim, bg = c.bg_alt },

    TabLine = { fg = c.fg_dim, bg = c.bg_alt },
    TabLineFill = { bg = c.bg },
    TabLineSel = { fg = c.fg, bg = c.surface },

    Pmenu = { fg = c.fg, bg = c.bg_alt },
    PmenuSel = { fg = c.bg, bg = c.fg },
    PmenuSbar = { bg = c.surface },
    PmenuThumb = { bg = c.fg_dim },

    Search = { fg = c.bg, bg = c.fg },
    IncSearch = { fg = c.bg, bg = c.fg_dim },
    CurSearch = { fg = c.bg, bg = c.fg },
    Substitute = { fg = c.bg, bg = c.orange },

    Visual = { bg = c.surface },
    VisualNOS = { bg = c.surface },

    MatchParen = { fg = c.fg, bg = c.surface, bold = true },

    NonText = { fg = c.border },
    SpecialKey = { fg = c.border },
    Whitespace = { fg = c.border },
    EndOfBuffer = { fg = c.border },

    Directory = { fg = c.fg },
    Title = { fg = c.fg, bold = true },
    Question = { fg = c.fg },
    MoreMsg = { fg = c.fg },
    ModeMsg = { fg = c.fg },

    ErrorMsg = { fg = c.red },
    WarningMsg = { fg = c.yellow },

    DiffAdd = { fg = c.green, bg = c.bg },
    DiffChange = { fg = c.yellow, bg = c.bg },
    DiffDelete = { fg = c.red, bg = c.bg },
    DiffText = { fg = c.fg, bg = c.surface },

    SpellBad = { sp = c.red, undercurl = true },
    SpellCap = { sp = c.yellow, undercurl = true },
    SpellRare = { sp = c.purple, undercurl = true },
    SpellLocal = { sp = c.cyan, undercurl = true },

    -- Syntax
    Comment = { fg = c.fg_dim, italic = true },

    Constant = { fg = c.fg },
    String = { fg = c.fg_subtle },
    Character = { fg = c.fg_subtle },
    Number = { fg = c.fg },
    Boolean = { fg = c.fg },
    Float = { fg = c.fg },

    Identifier = { fg = c.fg },
    Function = { fg = c.fg },

    Statement = { fg = c.fg },
    Conditional = { fg = c.fg },
    Repeat = { fg = c.fg },
    Label = { fg = c.fg },
    Operator = { fg = c.fg_dim },
    Keyword = { fg = c.fg, bold = true },
    Exception = { fg = c.fg },

    PreProc = { fg = c.fg_dim },
    Include = { fg = c.fg },
    Define = { fg = c.fg },
    Macro = { fg = c.fg },
    PreCondit = { fg = c.fg },

    Type = { fg = c.fg },
    StorageClass = { fg = c.fg },
    Structure = { fg = c.fg },
    Typedef = { fg = c.fg },

    Special = { fg = c.fg },
    SpecialChar = { fg = c.fg_subtle },
    Tag = { fg = c.fg },
    Delimiter = { fg = c.fg_dim },
    SpecialComment = { fg = c.fg_dim, italic = true },
    Debug = { fg = c.orange },

    Underlined = { underline = true },
    Ignore = { fg = c.fg_dim },
    Error = { fg = c.red },
    Todo = { fg = c.fg, bg = c.surface, bold = true },

    -- Treesitter
    ["@comment"] = { link = "Comment" },
    ["@punctuation"] = { fg = c.fg_dim },
    ["@punctuation.delimiter"] = { fg = c.fg_dim },
    ["@punctuation.bracket"] = { fg = c.fg_dim },
    ["@punctuation.special"] = { fg = c.fg_dim },

    ["@constant"] = { fg = c.fg },
    ["@constant.builtin"] = { fg = c.fg },
    ["@constant.macro"] = { fg = c.fg },

    ["@string"] = { fg = c.fg_subtle },
    ["@string.regex"] = { fg = c.fg_subtle },
    ["@string.escape"] = { fg = c.fg_dim },
    ["@character"] = { fg = c.fg_subtle },

    ["@number"] = { fg = c.fg },
    ["@boolean"] = { fg = c.fg },
    ["@float"] = { fg = c.fg },

    ["@function"] = { fg = c.fg },
    ["@function.builtin"] = { fg = c.fg },
    ["@function.macro"] = { fg = c.fg },
    ["@function.call"] = { fg = c.fg },
    ["@method"] = { fg = c.fg },
    ["@method.call"] = { fg = c.fg },

    ["@constructor"] = { fg = c.fg },
    ["@parameter"] = { fg = c.fg, italic = true },

    ["@keyword"] = { fg = c.fg, bold = true },
    ["@keyword.function"] = { fg = c.fg, bold = true },
    ["@keyword.operator"] = { fg = c.fg },
    ["@keyword.return"] = { fg = c.fg, bold = true },

    ["@conditional"] = { fg = c.fg },
    ["@repeat"] = { fg = c.fg },
    ["@label"] = { fg = c.fg },
    ["@operator"] = { fg = c.fg_dim },
    ["@exception"] = { fg = c.fg },

    ["@variable"] = { fg = c.fg },
    ["@variable.builtin"] = { fg = c.fg },

    ["@type"] = { fg = c.fg },
    ["@type.builtin"] = { fg = c.fg },
    ["@type.qualifier"] = { fg = c.fg },
    ["@type.definition"] = { fg = c.fg },

    ["@namespace"] = { fg = c.fg },
    ["@include"] = { fg = c.fg },

    ["@property"] = { fg = c.fg },
    ["@field"] = { fg = c.fg },

    ["@tag"] = { fg = c.fg },
    ["@tag.attribute"] = { fg = c.fg_subtle, italic = true },
    ["@tag.delimiter"] = { fg = c.fg_dim },

    ["@text"] = { fg = c.fg },
    ["@text.strong"] = { bold = true },
    ["@text.emphasis"] = { italic = true },
    ["@text.underline"] = { underline = true },
    ["@text.strike"] = { strikethrough = true },
    ["@text.title"] = { fg = c.fg, bold = true },
    ["@text.literal"] = { fg = c.fg_subtle },
    ["@text.uri"] = { fg = c.fg_dim, underline = true },
    ["@text.reference"] = { fg = c.fg },

    -- LSP
    DiagnosticError = { fg = c.red },
    DiagnosticWarn = { fg = c.yellow },
    DiagnosticInfo = { fg = c.blue },
    DiagnosticHint = { fg = c.fg_dim },

    DiagnosticUnderlineError = { sp = c.red, undercurl = true },
    DiagnosticUnderlineWarn = { sp = c.yellow, undercurl = true },
    DiagnosticUnderlineInfo = { sp = c.blue, undercurl = true },
    DiagnosticUnderlineHint = { sp = c.fg_dim, undercurl = true },

    LspReferenceText = { bg = c.surface },
    LspReferenceRead = { bg = c.surface },
    LspReferenceWrite = { bg = c.surface },

    -- Git
    GitSignsAdd = { fg = c.green },
    GitSignsChange = { fg = c.yellow },
    GitSignsDelete = { fg = c.red },

    -- Nvim-tree
    NvimTreeNormal = { fg = c.fg, bg = bg },
    NvimTreeFolderIcon = { fg = c.fg_dim },
    NvimTreeFolderName = { fg = c.fg },
    NvimTreeOpenedFolderName = { fg = c.fg, bold = true },
    NvimTreeRootFolder = { fg = c.fg_dim },
    NvimTreeGitDirty = { fg = c.yellow },
    NvimTreeGitNew = { fg = c.green },
    NvimTreeGitDeleted = { fg = c.red },
    NvimTreeSpecialFile = { fg = c.fg },
    NvimTreeIndentMarker = { fg = c.border },
    NvimTreeImageFile = { fg = c.fg },
    NvimTreeSymlink = { fg = c.fg_dim },

    -- Barbar (bufferline)
    BufferCurrent = { fg = c.fg, bg = c.surface },
    BufferCurrentIndex = { fg = c.fg, bg = c.surface },
    BufferCurrentMod = { fg = c.yellow, bg = c.surface },
    BufferCurrentSign = { fg = c.fg, bg = c.surface },
    BufferCurrentTarget = { fg = c.red, bg = c.surface, bold = true },

    BufferVisible = { fg = c.fg_dim, bg = c.bg_alt },
    BufferVisibleIndex = { fg = c.fg_dim, bg = c.bg_alt },
    BufferVisibleMod = { fg = c.yellow, bg = c.bg_alt },
    BufferVisibleSign = { fg = c.fg_dim, bg = c.bg_alt },
    BufferVisibleTarget = { fg = c.red, bg = c.bg_alt },

    BufferInactive = { fg = c.fg_dim, bg = c.bg },
    BufferInactiveIndex = { fg = c.fg_dim, bg = c.bg },
    BufferInactiveMod = { fg = c.yellow, bg = c.bg },
    BufferInactiveSign = { fg = c.fg_dim, bg = c.bg },
    BufferInactiveTarget = { fg = c.red, bg = c.bg },

    BufferTabpages = { fg = c.fg, bg = c.bg },
    BufferTabpageFill = { bg = c.bg },

    -- Which-key
    WhichKey = { fg = c.fg },
    WhichKeyGroup = { fg = c.fg_dim },
    WhichKeyDesc = { fg = c.fg_subtle },
    WhichKeySeparator = { fg = c.border },
    WhichKeyFloat = { bg = c.bg_alt },

    -- Telescope
    TelescopeNormal = { fg = c.fg, bg = c.bg_alt },
    TelescopeBorder = { fg = c.border, bg = c.bg_alt },
    TelescopePromptNormal = { fg = c.fg, bg = c.surface },
    TelescopePromptBorder = { fg = c.border, bg = c.surface },
    TelescopePromptTitle = { fg = c.fg, bg = c.surface },
    TelescopePreviewTitle = { fg = c.fg, bg = c.bg_alt },
    TelescopeResultsTitle = { fg = c.fg, bg = c.bg_alt },
    TelescopeSelection = { bg = c.surface },
    TelescopeSelectionCaret = { fg = c.fg },
    TelescopeMatching = { fg = c.fg, bold = true },

    -- Alpha (dashboard)
    AlphaHeader = { fg = c.fg_dim },
    AlphaButtons = { fg = c.fg },
    AlphaShortcut = { fg = c.fg_dim },
    AlphaFooter = { fg = c.fg_dim, italic = true },
  }

  for group, settings in pairs(highlights) do
    vim.api.nvim_set_hl(0, group, settings)
  end
end

-- Lualine theme
M.lualine = function()
  local c = vim.o.background == "light" and colors.light or colors.dark
  return {
    normal = {
      a = { fg = c.bg, bg = c.fg, gui = "bold" },
      b = { fg = c.fg, bg = c.surface },
      c = { fg = c.fg_dim, bg = c.bg_alt },
    },
    insert = {
      a = { fg = c.bg, bg = c.fg_dim, gui = "bold" },
    },
    visual = {
      a = { fg = c.bg, bg = c.fg_subtle, gui = "bold" },
    },
    replace = {
      a = { fg = c.bg, bg = c.fg_dim, gui = "bold" },
    },
    command = {
      a = { fg = c.bg, bg = c.fg, gui = "bold" },
    },
    inactive = {
      a = { fg = c.fg_dim, bg = c.bg_alt },
      b = { fg = c.fg_dim, bg = c.bg_alt },
      c = { fg = c.fg_dim, bg = c.bg_alt },
    },
  }
end

return M
