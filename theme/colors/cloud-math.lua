-- Cloud Math -- Neovim colorscheme
-- Cloud paper (#D8EFFF) background, deep ink text, pink/blue/yellow accents.

vim.cmd('hi clear')
if vim.fn.exists('syntax_on') then vim.cmd('syntax reset') end
vim.g.colors_name = 'cloud-math'
vim.o.termguicolors = true
vim.o.background = 'light'

local c = {
  bg         = '#D8EFFF',  -- cloud paper (base)
  bg_alt     = '#C8E4F8',  -- slightly deeper for cursorline/panels
  panel      = '#B8D8F0',  -- completion menu, floats
  panel_alt  = '#A8CDE8',  -- selection, visual
  fg         = '#07111F',  -- night cloud (primary text)
  fg_soft    = '#152940',  -- slightly softer text
  muted      = '#4A6580',  -- comments, line numbers
  cloud      = '#1F8ED0',  -- functions, links
  cloud_deep = '#1574AD',  -- preproc, includes
  pink       = '#BE185D',  -- keywords, statements
  pink_soft  = '#DB2777',  -- operators, special
  pink_hot   = '#EC4899',  -- cursor, incremental search
  yellow     = '#A16207',  -- constants, booleans
  yellow_bg  = '#FDE68A',  -- search highlight bg
  yellow_hot = '#CA8A04',  -- cursorline number
  green      = '#15803D',  -- strings
  green_bg   = '#BBF7D0',  -- diff add bg
  purple     = '#7C3AED',  -- types
  red        = '#DC2626',  -- errors, exceptions
  red_bg     = '#FECACA',  -- diff delete bg
  blue_bg    = '#BFDBFE',  -- diff change bg
  none       = 'NONE',
}

local hi = function(group, opts)
  vim.api.nvim_set_hl(0, group, opts)
end

-- Editor chrome
hi('Normal',       { fg = c.fg, bg = c.bg })
hi('NormalFloat',  { fg = c.fg, bg = c.panel })
hi('FloatBorder',  { fg = c.cloud, bg = c.panel })
hi('Cursor',       { fg = c.bg, bg = c.fg })
hi('CursorLine',   { bg = c.bg_alt })
hi('CursorLineNr', { fg = c.yellow_hot, bg = c.bg_alt, bold = true })
hi('LineNr',       { fg = '#8EAABE' })
hi('SignColumn',   { bg = c.bg })
hi('ColorColumn',  { bg = c.bg_alt })
hi('VertSplit',    { fg = c.panel_alt })
hi('WinSeparator', { fg = c.panel_alt })
hi('StatusLine',   { fg = c.fg, bg = c.panel })
hi('StatusLineNC', { fg = c.muted, bg = c.bg_alt })
hi('TabLine',      { fg = c.muted, bg = c.bg_alt })
hi('TabLineFill',  { bg = c.bg_alt })
hi('TabLineSel',   { fg = c.fg, bg = c.panel, bold = true })
hi('Folded',       { fg = c.muted, bg = c.bg_alt })
hi('FoldColumn',   { fg = c.panel_alt, bg = c.bg })
hi('NonText',      { fg = c.panel_alt })
hi('SpecialKey',   { fg = c.panel_alt })
hi('EndOfBuffer',  { fg = c.bg })

-- Search & visual
hi('Search',       { fg = c.fg, bg = c.yellow_bg })
hi('IncSearch',    { fg = '#FFFFFF', bg = c.pink_hot })
hi('CurSearch',    { fg = c.fg, bg = c.yellow_bg, bold = true })
hi('Visual',       { bg = c.panel_alt })
hi('VisualNOS',    { bg = c.panel_alt })

-- Pmenu (completion)
hi('Pmenu',        { fg = c.fg, bg = c.panel })
hi('PmenuSel',     { fg = '#FFFFFF', bg = c.cloud })
hi('PmenuSbar',    { bg = c.panel_alt })
hi('PmenuThumb',   { bg = c.cloud })

-- Messages
hi('ErrorMsg',     { fg = c.red, bold = true })
hi('WarningMsg',   { fg = c.yellow })
hi('ModeMsg',      { fg = c.cloud, bold = true })
hi('MoreMsg',      { fg = c.green })
hi('Question',     { fg = c.green })

-- Diff
hi('DiffAdd',      { bg = c.green_bg })
hi('DiffChange',   { bg = c.blue_bg })
hi('DiffDelete',   { fg = c.red, bg = c.red_bg })
hi('DiffText',     { bg = '#93C5FD' })

-- Diagnostics
hi('DiagnosticError', { fg = c.red })
hi('DiagnosticWarn',  { fg = c.yellow })
hi('DiagnosticInfo',  { fg = c.cloud })
hi('DiagnosticHint',  { fg = c.muted })

-- Syntax: base
hi('Comment',      { fg = '#6B8DA8', italic = true })
hi('Constant',     { fg = c.yellow })
hi('String',       { fg = c.green })
hi('Character',    { fg = c.green })
hi('Number',       { fg = c.yellow })
hi('Boolean',      { fg = c.yellow })
hi('Float',        { fg = c.yellow })

hi('Identifier',   { fg = c.fg })
hi('Function',     { fg = c.cloud })

hi('Statement',    { fg = c.pink })
hi('Conditional',  { fg = c.pink })
hi('Repeat',       { fg = c.pink })
hi('Label',        { fg = c.pink_soft })
hi('Operator',     { fg = c.pink_soft })
hi('Keyword',      { fg = c.pink })
hi('Exception',    { fg = c.red })

hi('PreProc',      { fg = c.cloud_deep })
hi('Include',      { fg = c.cloud_deep })
hi('Define',       { fg = c.cloud_deep })
hi('Macro',        { fg = c.cloud_deep })
hi('PreCondit',    { fg = c.cloud_deep })

hi('Type',         { fg = c.purple })
hi('StorageClass', { fg = c.purple })
hi('Structure',    { fg = c.purple })
hi('Typedef',      { fg = c.purple })

hi('Special',      { fg = c.pink_soft })
hi('SpecialChar',  { fg = c.pink_soft })
hi('Tag',          { fg = c.cloud })
hi('Delimiter',    { fg = c.muted })
hi('SpecialComment', { fg = c.cloud_deep, italic = true })
hi('Debug',        { fg = c.red })

hi('Underlined',   { fg = c.cloud, underline = true })
hi('Bold',         { bold = true })
hi('Italic',       { italic = true })
hi('Ignore',       { fg = c.muted })
hi('Error',        { fg = c.red, bold = true })
hi('Todo',         { fg = c.yellow, bg = c.yellow_bg, bold = true })

-- TeX / LaTeX specific
hi('texCmd',           { fg = c.pink })
hi('texCmdEnv',        { fg = c.pink, bold = true })
hi('texCmdPart',       { fg = c.pink, bold = true })
hi('texEnvArgName',    { fg = c.cloud })
hi('texArg',           { fg = c.fg })
hi('texOpt',           { fg = c.muted })
hi('texMathZone',      { fg = c.fg_soft })
hi('texMathDelim',     { fg = c.cloud_deep })
hi('texMathOper',      { fg = c.pink_soft })
hi('texMathCmd',       { fg = c.cloud })
hi('texMathSuperSub',  { fg = c.pink_soft })
hi('texCmdMathEnv',    { fg = c.pink, bold = true })
hi('texMathEnvArgName',{ fg = c.cloud })
hi('texCmdRef',        { fg = c.cloud_deep })
hi('texRefArg',        { fg = c.yellow, underline = true })
hi('texComment',       { fg = '#6B8DA8', italic = true })
hi('texLength',        { fg = c.yellow })
hi('texCmdTitle',      { fg = c.pink, bold = true })
hi('texCmdAuthor',     { fg = c.pink })
hi('texTitleArg',      { fg = c.fg, bold = true })
hi('texCmdPackage',    { fg = c.cloud_deep })
hi('texFileArg',       { fg = c.green })
hi('texCmdNewcmd',     { fg = c.pink })
hi('texCmdClass',      { fg = c.pink, bold = true })
hi('texFileOpt',       { fg = c.muted })
hi('texSpecialChar',   { fg = c.pink_soft })

-- Treesitter (if loaded)
hi('@text.math',       { fg = c.fg_soft })
hi('@text.environment', { fg = c.pink })
hi('@text.environment.name', { fg = c.cloud })
hi('@punctuation.special.latex', { fg = c.cloud_deep })
hi('@function.latex',  { fg = c.cloud })
hi('@keyword.latex',   { fg = c.pink })

-- LuaSnip placeholder highlight
hi('LuasnipInsertNodeActive',   { bg = c.panel_alt })
hi('LuasnipChoiceNodeActive',   { bg = c.panel_alt })

-- Markdown (for .md files in math/)
hi('markdownH1',       { fg = c.pink, bold = true })
hi('markdownH2',       { fg = c.cloud, bold = true })
hi('markdownH3',       { fg = c.yellow, bold = true })
hi('markdownCode',     { fg = c.green, bg = c.bg_alt })
hi('markdownCodeBlock', { fg = c.green, bg = c.bg_alt })
hi('markdownLink',     { fg = c.cloud, underline = true })
hi('markdownUrl',      { fg = c.muted, underline = true })
hi('markdownBold',     { fg = c.fg, bold = true })
hi('markdownItalic',   { fg = c.fg, italic = true })
