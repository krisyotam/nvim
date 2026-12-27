local M = {}
local api = vim.api
local tools = { claude = "Claude Code", codex = "Codex", agy = "Antigravity" }
local short = { claude = "Claude", codex = "Codex", agy = "agy" }
local workers = require("config.workers")
local claude = require("claudecode")
local terminal = require("claudecode.terminal")
local activity = require("config.activity")
local sessions = require("config.sessions")
local projects, owners = {}, {}
local focus, cycle

local function project()
  local path = api.nvim_buf_get_name(0)
  local cwd = vim.b.agent_root or (vim.bo.buftype == "" and vim.fs.root(path, ".git"))
    or vim.fs.root(vim.fn.getcwd(), ".git") or vim.fn.getcwd()
  cwd = owners[cwd] or cwd
  projects[cwd] = projects[cwd] or { cwd = cwd, chats = {}, last = {}, serial = 0 }
  return projects[cwd]
end

local function sidebar()
  for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
    if vim.b[api.nvim_win_get_buf(win)].agent_root then return win end
  end
end

local function label(chat)
  return activity.mark(chat) .. short[chat.name] .. " " .. (chat.title or chat.id)
end

-- The existing winbar stays a plain title until there is a second chat.
local function bar(p, current, win)
  if #p.chats == 1 and not current.title then return "%=" .. activity.mark(current) .. tools[current.name] .. " " end
  local width = api.nvim_win_get_width(win)
  local total = 0
  for _, chat in ipairs(p.chats) do total = total + vim.fn.strdisplaywidth(label(chat)) + 2 end
  local tabs = {}
  for _, chat in ipairs(p.chats) do
    local text = label(chat)
    if total > width and chat ~= current then text = activity.mark(chat) .. tostring(chat.id) end
    local hl = chat == current and "TabLineSel" or "TabLine"
    table.insert(tabs, "%#" .. hl .. "#%" .. chat.buf .. "@v:lua.NvimAgentChat@ "
      .. text:gsub("%%", "%%%%") .. " %X")
  end
  return table.concat(tabs)
end

function _G.NvimAgentChat(buf, _, button)
  if button ~= "l" or not api.nvim_buf_is_valid(buf) then return end
  local p = projects[vim.b[buf].agent_root]
  if not p then return end
  for _, chat in ipairs(p.chats) do
    if chat.buf == buf then focus(p, chat); return end
  end
end

local function decorate(p, chat, win)
  local wo = vim.wo[win]
  wo.number, wo.relativenumber, wo.spell = false, false, false
  wo.signcolumn, wo.winfixwidth = "no", true
  wo.winbar = bar(p, chat, win)
end

local function remember(p, chat)
  p.active = chat
  p.last[chat.name] = chat
end

local function forget(p, chat)
  local index
  for i, item in ipairs(p.chats) do
    if item == chat then index = i; break end
  end
  if not index then return end
  table.remove(p.chats, index)
  if p.last[chat.name] == chat then
    p.last[chat.name] = nil
    for _, item in ipairs(p.chats) do
      if item.name == chat.name then p.last[item.name] = item end
    end
  end
  if p.active == chat then
    p.active = p.chats[index] or p.chats[#p.chats]
    if p.active then remember(p, p.active) end
  end
  local win = sidebar()
  if not win then return end
  local buf = api.nvim_win_get_buf(win)
  if buf == chat.buf then
    if not p.active then
      if #api.nvim_tabpage_list_wins(0) > 1 then api.nvim_win_hide(win) end
      return
    end
    api.nvim_win_set_buf(win, p.active.buf)
    if win == api.nvim_get_current_win() then vim.cmd.startinsert() end
  elseif not p.active or buf ~= p.active.buf then
    return
  end
  decorate(p, p.active, win)
end

local function register(p, name, buf, title, ide)
  p.opened = true
  p.serial = p.serial + 1
  local chat = { name = name, buf = buf, title = title, ide = ide, id = p.serial }
  table.insert(p.chats, chat)
  vim.b[buf].agent_root = p.cwd
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].buflisted = false
  local function map(key, action, desc)
    vim.keymap.set("t", key, action, { buffer = buf, desc = desc })
  end
  map("<C-h>", [[<C-\><C-n><C-w>h]], "Return to editor")
  map("<Esc>", "<Esc>", "Pass Escape to chat")
  map("<M-,>", function() cycle(p, -1) end, "Previous chat")
  map("<M-.>", function() cycle(p, 1) end, "Next chat")
  api.nvim_create_autocmd({ "TermClose", "BufWipeout" }, {
    buffer = buf, once = true,
    callback = function(ev)
      local status = vim.v.event.status
      vim.schedule(function()
        if vim.v.exiting ~= vim.NIL then return end
        forget(p, chat)
        if ev.event == "TermClose" and api.nvim_buf_is_valid(buf) then
          if status and status ~= 0 then
            vim.notify(label(chat) .. " exited with status " .. status, vim.log.levels.WARN)
          end
          api.nvim_buf_delete(buf, { force = true })
        end
      end)
    end,
  })
  return chat
end

local function pane(win, buf)
  if win then
    api.nvim_set_current_win(win)
    if api.nvim_win_get_buf(win) ~= buf then api.nvim_win_set_buf(win, buf) end
  else
    vim.cmd("botright vertical sbuffer " .. buf)
    win = api.nvim_get_current_win()
    api.nvim_win_set_width(win, math.floor(vim.o.columns * 0.30))
  end
  return win
end

local function launch(p, name, title, saved)
  if vim.fn.executable(name) == 0 then
    vim.notify(name .. " is missing from PATH", vim.log.levels.ERROR)
    return
  end
  local win = sidebar()
  saved = saved or {}
  local cwd = saved.cwd or p.cwd
  if vim.fn.isdirectory(cwd) == 0 then
    vim.notify("Chat directory missing: " .. cwd, vim.log.levels.WARN)
    return
  end
  local env = workers.environment(cwd)
  local argv, session = sessions.args(name, saved.session)
  local function attach(buf, ide)
    local chat = register(p, name, buf, title, ide)
    chat.cwd, chat.session = cwd, session or saved.session
    chat.base, chat.branch = saved.base, saved.branch
    owners[cwd] = p.cwd
    return chat
  end
  -- claudecode.nvim has one IDE terminal and broadcasts mentions to its clients.
  -- Other Claude chats use ordinary PTYs, with context pasted only into their own buffer.
  if name == "claude" and not terminal.get_active_terminal_bufnr() then
    if not claude.state.server and not claude.start(false) then return end
    if win then api.nvim_win_hide(win) end
    terminal.defaults.env = env
    terminal.open({ cwd_provider = function() return cwd end }, argv[2] .. " " .. argv[3])
    local buf = terminal.get_active_terminal_bufnr()
    if buf then return attach(buf, true) end
    return
  end
  if name == "claude" then
    env.ENABLE_IDE_INTEGRATION = "false"
    env.CLAUDE_CODE_SSE_PORT = ""
  end
  local buf = api.nvim_create_buf(false, true)
  pane(win, buf)
  local job = vim.fn.jobstart(argv, { term = true, cwd = cwd, env = env })
  if job <= 0 then
    api.nvim_buf_delete(buf, { force = true })
    return
  end
  vim.bo[buf].filetype = name
  return attach(buf, false)
end

focus = function(p, chat)
  if not chat or not api.nvim_buf_is_valid(chat.buf) then return end
  local win = pane(sidebar(), chat.buf)
  remember(p, chat)
  decorate(p, chat, win)
  vim.cmd.startinsert()
  return chat
end

cycle = function(p, delta)
  for i, chat in ipairs(p.chats) do
    if chat == p.active then return focus(p, p.chats[(i - 1 + delta) % #p.chats + 1]) end
  end
end

local function show(name, toggle)
  local p = project()
  local chat = p.active
  if name then chat = p.last[name] end
  local win = sidebar()
  if toggle and chat and win and api.nvim_win_get_buf(win) == chat.buf then
    api.nvim_win_hide(win)
    return
  end
  return focus(p, chat or launch(p, name or "claude"))
end

local function new_chat(title)
  local p = project()
  local name = p.active and p.active.name or "claude"
  focus(p, launch(p, name, title))
end

local function pick()
  local p = project()
  if #p.chats == 0 then return vim.notify("No open chats in this project") end
  if #p.chats == 1 then focus(p, p.active); return end
  vim.ui.select(p.chats, { prompt = "Switch chat", format_item = label }, function(chat)
    if chat then focus(p, chat) end
  end)
end

local function paste(chat, ref)
  if #ref > 32768 then
    if vim.fn.confirm("Context exceeds 32 KiB. Attach only the first 32 KiB?", "&Attach\n&Cancel", 2) ~= 1 then return end
    ref = ref:sub(1, 32768):gsub("[\194-\244][\128-\191]*$", "") .. "\n[truncated]"
  end
  ref = ref:gsub("[%z\1-\8\11-\31\127]", "")
  if not focus(project(), chat) then return end
  local job = vim.b[chat.buf].terminal_job_id
  if job then api.nvim_chan_send(job, "\27[200~" .. ref .. " \27[201~") end
end

local function send(visual)
  local file = api.nvim_buf_get_name(0)
  if file == "" or vim.bo.buftype ~= "" or file:find("%c") then
    return vim.notify("Select a file in the editor first", vim.log.levels.WARN)
  end
  local first, last, text
  if visual then
    first, last = vim.fn.line("v"), vim.fn.line(".")
    if first > last then first, last = last, first end
    text = table.concat(vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), {
      type = vim.fn.mode(), exclusive = vim.o.selection == "exclusive",
    }), "\n")
    vim.cmd.normal({ args = { vim.keycode("<Esc>") }, bang = true })
  end
  local chat = show()
  if not chat then return end
  if chat.ide then
    local relative = vim.fs.relpath(vim.b.agent_root, file)
    if chat.branch and relative and vim.fn.filereadable(chat.cwd .. "/" .. relative) == 1 then
      file = chat.cwd .. "/" .. relative
    end
    claude.send_at_mention(file, first and first - 1, last and last - 1)
    return
  end
  local path = vim.fs.relpath(chat.cwd, file) or vim.fs.relpath(vim.b.agent_root, file) or file
  paste(chat, path .. (visual and ("#L%d-L%d\n%s"):format(first, last, text) or ""))
end

local function restore(p)
  local state = sessions.load(p.cwd)
  if not state then return vim.notify("No saved workspace here") end
  if #p.chats > 0 then return vim.notify("This project already has live chats") end
  local tree = package.loaded["nvim-tree.api"]
  local count = tree and tree.tree.is_visible() and 2 or 1
  if vim.bo.modified or vim.fn.winnr("$") > count then
    vim.cmd.tabnew()
    vim.cmd.tcd(vim.fn.fnameescape(p.cwd))
  end
  p.tab, p.opened = api.nvim_get_current_tabpage(), true
  sessions.restore_files(state)
  local editor = api.nvim_get_current_win()
  local active
  for index, item in ipairs(state.chats) do
    if tools[item.name] and (not item.session or item.session:match("^[%x%-]+$")) then
      local chat = launch(p, item.name, item.title, item)
      if chat then
        focus(p, chat)
        if index == state.active then active = chat end
      end
    end
  end
  if active then focus(p, active) end
  local win = sidebar()
  if win and not state.visible then api.nvim_win_hide(win)
  elseif win and state.width then api.nvim_win_set_width(win, state.width) end
  vim.cmd.stopinsert()
  if api.nvim_win_is_valid(editor) then api.nvim_set_current_win(editor) end
end

function M.setup()
  claude.setup({
    auto_start = false, focus_after_send = true,
    terminal = { provider = "native", split_side = "right", split_width_percentage = 0.30,
      show_native_term_exit_tip = false, auto_close = false, cwd_provider = function() return project().cwd end },
    diff_opts = { layout = "vertical", open_in_new_tab = false },
  })
  for name, key in pairs({ claude = "c", codex = "x", agy = "g" }) do
    vim.keymap.set("n", "<leader>a" .. key, function() show(name, true) end, { desc = "Toggle " .. tools[name] })
  end
  local function refresh()
    for _, p in pairs(projects) do
      local c = p.active
      if c and api.nvim_buf_is_valid(c.buf) then
        for _, win in ipairs(vim.fn.win_findbuf(c.buf)) do
          vim.wo[win].winbar = bar(p, c, win)
        end
      end
    end
  end
  api.nvim_create_autocmd("WinResized", { callback = refresh })
  activity.watch(projects, refresh)
  workers.setup(project)
  require("config.usage").setup(project)
  require("config.projects").setup(project, projects, restore, focus)
  require("config.context").setup(project, send, paste)
  if vim.env.NVIM_APPNAME ~= "write" then
    require("config.agent_git").setup(project, function(p, name, title, tree)
      focus(p, launch(p, name, title, tree))
    end)
  end
  api.nvim_create_user_command("AgentRestore", function() restore(project()) end, {})
  api.nvim_create_user_command("AgentSave", function()
    local p = project()
    sessions.capture(p)
    sessions.save(p)
    vim.notify("Saved " .. vim.fs.basename(p.cwd) .. " with " .. #p.chats .. " chats")
  end, {})
  api.nvim_create_autocmd("VimLeavePre", { callback = function()
    local current = project()
    for _, p in pairs(projects) do
      if #p.chats > 0 or p.opened then
        if p == current then sessions.capture(p) end
        sessions.save(p)
      end
    end
  end })
  api.nvim_create_user_command("AgentNew", function(opts)
    new_chat(opts.args ~= "" and opts.args or nil)
  end, { nargs = "*", desc = "New chat with the current provider" })
  vim.keymap.set("n", "<leader>an", "<cmd>AgentNew<cr>", { desc = "New chat" })
  vim.keymap.set("n", "<leader>al", pick, { desc = "Switch chat" })
  vim.keymap.set("n", "<leader>af", function() show() end, { desc = "Focus agent" })
  vim.keymap.set("n", "<leader>ab", function() send(false) end, { desc = "Send file to agent" })
  vim.keymap.set("x", "<leader>as", function() send(true) end, { desc = "Send selection to agent" })
  vim.keymap.set("n", "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", { desc = "Accept Claude diff" })
  vim.keymap.set("n", "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>", { desc = "Reject Claude diff" })
  vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained", "CursorHold" }, {
    callback = function()
      if vim.bo.buftype == "" and not vim.bo.modified then vim.cmd("silent! checktime %") end
    end,
  })
end

return M
