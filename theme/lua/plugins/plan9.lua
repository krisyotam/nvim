-- Colorscheme configuration
-- Default: plan9
-- Alternatives: acme, base16-grayscale-light, base16-grayscale-dark,
--               catppuccin-latte, tokyonight-night
--
-- Or use keymaps:
--   <leader>up - Plan9 (default)
--   <leader>ua - Acme (monochrome)
--   <leader>ug - Base16 Grayscale Light
--   <leader>uG - Base16 Grayscale Dark
--   <leader>uc - Catppuccin Latte (light)
--   <leader>ut - TokyoNight (dark)

return {
  -- Base16 (grayscale light/dark)
  {
    "RRethy/base16-nvim",
    lazy = true,
  },

  -- Catppuccin (light theme option)
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = true,
    opts = {
      flavour = "latte",
    },
  },

  -- TokyoNight (dark theme option)
  {
    "folke/tokyonight.nvim",
    lazy = true,
    opts = {
      style = "day",
      transparent = false,
      terminal_colors = true,
      styles = {
        comments = { italic = true },
        keywords = { italic = true },
        functions = {},
        variables = {},
        sidebars = "dark",
        floats = "dark",
      },
    },
  },

  -- Set plan9 as the default colorscheme
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight-day",
    },
  },

  -- Keymaps for switching themes
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        { "<leader>up", "<cmd>colorscheme plan9<cr>", desc = "Plan9 (default)" },
        { "<leader>ua", "<cmd>colorscheme acme<cr>", desc = "Acme (monochrome)" },
        { "<leader>ug", "<cmd>colorscheme base16-grayscale-light<cr>", desc = "Grayscale Light" },
        { "<leader>uG", "<cmd>colorscheme base16-grayscale-dark<cr>", desc = "Grayscale Dark" },
        { "<leader>uc", "<cmd>colorscheme catppuccin-latte<cr>", desc = "Catppuccin Latte (light)" },
        { "<leader>ud", "<cmd>colorscheme tokyonight-day<cr>", desc = "TokyoNight Day (light)" },
        { "<leader>ut", "<cmd>colorscheme tokyonight-night<cr>", desc = "TokyoNight Night (dark)" },
      },
    },
  },
}
