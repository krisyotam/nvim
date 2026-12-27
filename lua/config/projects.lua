local api = vim.api
local sessions = require("config.sessions")
local M = {}

function M.setup(project, projects, restore, focus)
  local function switch(path)
    local root = vim.uv.fs_realpath(vim.fn.fnamemodify(path, ":p"))
    if not root or vim.fn.isdirectory(root) == 0 then return vim.notify("Project not found", vim.log.levels.WARN) end
    root = vim.fs.root(root, ".git") or root
    local p = project()
    if root == p.cwd then return end
    p.tab = api.nvim_get_current_tabpage()
    sessions.capture(p)
    p.opened = true
    local target = projects[root]
    if target and target.tab and api.nvim_tabpage_is_valid(target.tab)
      and target.tab ~= p.tab then
      api.nvim_set_current_tabpage(target.tab)
      return
    end
    vim.cmd.tabnew()
    vim.cmd.tcd(vim.fn.fnameescape(root))
    local next_project = project()
    next_project.tab, next_project.opened = api.nvim_get_current_tabpage(), true
    local tree = package.loaded["nvim-tree.api"]
    if #next_project.chats > 0 then
      sessions.restore_files(next_project)
      if next_project.visible then focus(next_project, next_project.active) end
    elseif sessions.load(root) then
      restore(next_project)
    elseif tree then
      tree.tree.open({ path = root })
      tree.change_root(root)
    end
  end

  local function picker()
    local seen, items = {}, {}
    local function add(path)
      if not seen[path] and vim.fn.isdirectory(path) == 1 then
        seen[path] = true
        table.insert(items, path)
      end
    end
    for root in pairs(projects) do add(root) end
    for _, root in ipairs(sessions.recent()) do add(root) end
    local dir = vim.fn.expand("~/src")
    if vim.fn.isdirectory(dir) == 1 then
      for name, kind in vim.fs.dir(dir) do
        if kind == "directory" and name:sub(1, 1) ~= "." then add(dir .. "/" .. name) end
      end
    end
    table.sort(items, function(a, b)
      if (projects[a] ~= nil) ~= (projects[b] ~= nil) then return projects[a] ~= nil end
      return a < b
    end)
    vim.ui.select(items, { prompt = "Projects", format_item = function(path)
      local p = projects[path]
      local n = p and #p.chats or 0
      return vim.fn.fnamemodify(path, ":~") .. (n > 0 and ("  [" .. n .. "]") or "")
    end }, function(path) if path then switch(path) end end)
  end

  api.nvim_create_user_command("AgentProject", function(o)
    if o.args == "" then picker() else switch(o.args) end
  end, { nargs = "?", complete = "dir" })
  vim.keymap.set("n", "<leader>ap", picker, { desc = "Switch project and chats" })
  api.nvim_create_autocmd("TabLeave", { callback = function()
    local current = api.nvim_get_current_tabpage()
    for _, p in pairs(projects) do
      if p.tab == current then sessions.capture(p) end
    end
  end })
end
return M
