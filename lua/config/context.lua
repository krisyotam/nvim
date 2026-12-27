local api = vim.api
local M = {}

local function diagnostics(p, chat)
  local lines = {}
  for _, d in ipairs(vim.diagnostic.get(nil)) do
    local file = api.nvim_buf_get_name(d.bufnr)
    local relative = vim.fs.relpath(chat.cwd, file) or vim.fs.relpath(p.cwd, file)
    if relative then
      table.insert(lines, ("%s:%d:%d [%s] %s"):format(relative, d.lnum+1, d.col+1,
        vim.diagnostic.severity[d.severity], d.message))
    end
  end
  table.sort(lines)
  return table.concat(lines, "\n")
end

function M.setup(project, send, paste)
  local function attach(kind)
    local p = project()
    local chat = p.active
    if not chat then return vim.notify("Open a chat first") end
    if kind == "file" then return send(false) end
    local text
    if kind == "directory" then
      local path = vim.bo.filetype == "oil" and require("oil").get_current_dir() or vim.fn.expand("%:p:h")
      if vim.bo.filetype == "NvimTree" then
        local node = require("nvim-tree.api").tree.get_node_under_cursor()
        if node then path = node.absolute_path end
      end
      if not path or path == "" then return end
      if vim.fn.isdirectory(path) == 0 then path = vim.fs.dirname(path) end
      text = (vim.fs.relpath(chat.cwd, path) or vim.fs.relpath(p.cwd, path) or path) .. "/"
    elseif kind == "diagnostics" then
      text = diagnostics(p, chat)
    elseif kind == "diff" then
      local ok, diff = pcall(require("config.agent_git").diff, chat.cwd, chat.base)
      if not ok then return vim.notify(diff, vim.log.levels.WARN) end
      text = diff
    end
    if not text or text == "" then return vim.notify("No " .. kind .. " to attach") end
    paste(chat, kind .. ":\n" .. text)
  end
  local choices = { "file", "directory", "diagnostics", "diff" }
  api.nvim_create_user_command("AgentContext", function(o)
    if o.args ~= "" then attach(o.args); return end
    vim.ui.select(choices, { prompt = "Attach context" }, function(kind) if kind then attach(kind) end end)
  end, { nargs = "?", complete = function() return choices end })
  vim.keymap.set("n", "<leader>ai", "<cmd>AgentContext<cr>", { desc = "Attach context" })
end
return M
