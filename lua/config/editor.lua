-- Use editor-local binaries before PATH. No package manager runs at startup.
local bin = vim.fs.dirname(vim.fn.stdpath("data")) .. "/nvim/lsp/bin/"
local function command(name)
  return vim.fn.executable(bin .. name) == 1 and bin .. name or vim.fn.exepath(name)
end
local settings = {
  lua_ls = { Lua = { runtime = { version = "LuaJIT" }, diagnostics = { globals = { "vim" } },
    workspace = { checkThirdParty = false }, telemetry = { enable = false } } },
  rust_analyzer = { ["rust-analyzer"] = { checkOnSave = false,
    cargo = { buildScripts = { enable = false } }, procMacro = { enable = false } } },
}
local servers = {
  clangd = { { "clangd", "--background-index=false" }, { "c", "cpp", "objc", "objcpp" }, { "compile_commands.json", ".clangd", ".git" } },
  lua_ls = { { "lua-language-server" }, { "lua" }, { ".luarc.json", ".git" } },
  rust_analyzer = { { "rust-analyzer" }, { "rust" }, { "Cargo.toml", ".git" } },
  gopls = { { "gopls" }, { "go", "gomod" }, { "go.work", "go.mod", ".git" } },
  pyright = { { "pyright-langserver", "--stdio" }, { "python" }, { "pyproject.toml", ".git" } },
  ts_ls = { { command("vtsls") ~= "" and "vtsls" or "typescript-language-server", "--stdio" }, { "javascript", "typescript", "javascriptreact", "typescriptreact" }, { "tsconfig.json", "package.json", ".git" } },
}
for name, spec in pairs(servers) do
  spec[1][1] = command(spec[1][1])
  if spec[1][1] ~= "" then
    vim.lsp.config(name, { cmd = spec[1], filetypes = spec[2], root_markers = spec[3], settings = settings[name] })
    vim.lsp.enable(name)
  end
end
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(ev)
    vim.keymap.set("n", "gd", vim.lsp.buf.definition, { buffer = ev.buf, desc = "Go to definition" })
  end,
})
require("oil").setup({ default_file_explorer = false })
require("diffview").setup({})
require("trouble").setup({})
vim.keymap.set("n", "-", "<cmd>Oil<cr>", { desc = "Edit parent directory" })
vim.keymap.set("n", "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", { desc = "Diagnostics" })
