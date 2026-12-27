local M = {}
local api = vim.api
local dir = vim.fn.stdpath("state") .. "/agents"
local repo = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))
M.reader = repo .. "/bin/agent-info"

function M.args(name, session)
  if name == "codex" then
    local args = { "codex", "-c", 'tui.terminal_title=["activity","thread-id"]' }
    if session then vim.list_extend(args, { "resume", session }) end
    return args
  elseif name == "agy" then
    local args = { "agy", "--no-server", "--settings", vim.json.encode({
      title = { type = "command", command = vim.fn.shellescape(M.reader) .. " title" },
    }) }
    if session then vim.list_extend(args, { "--conversation", session }) end
    return args
  end
  local id = session or vim.trim(vim.fn.readfile("/proc/sys/kernel/random/uuid")[1])
  return { "claude", session and "--resume" or "--session-id", id }, id
end

function M.info(chats, usage)
  local requests = {}
  for i, c in ipairs(chats) do
    local title = c.buf and api.nvim_buf_is_valid(c.buf) and vim.b[c.buf].term_title or ""
    local id = c.name ~= "claude" and title:match("(%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x+)") or c.session
    requests[i] = { name = c.name, prefix = id or "", cwd = c.cwd }
  end
  if #requests == 0 then return {} end
  local res = vim.system({ M.reader, usage and "usage" or "ids" },
    { stdin = vim.json.encode(requests), text = true }):wait(3000)
  return res.code == 0 and vim.json.decode(res.stdout) or {}
end

local function file(cwd)
  return dir .. "/" .. vim.fn.sha256(cwd) .. ".json"
end

local function layout(node)
  if node[1] == "leaf" then
    local win = node[2]
    local buf = api.nvim_win_get_buf(win)
    local path = api.nvim_buf_get_name(buf)
    if vim.bo[buf].buftype ~= "" or path == "" then return end
    return { path = path, cursor = api.nvim_win_get_cursor(win),
      active = win == api.nvim_get_current_win(), width = api.nvim_win_get_width(win),
      height = api.nvim_win_get_height(win) }
  end
  local items = {}
  for _, child in ipairs(node[2]) do
    local item = layout(child)
    if item then table.insert(items, item) end
  end
  if #items == 1 then return items[1] end
  if #items > 1 then return { direction = node[1], children = items } end
end

function M.capture(p)
  p.layout = layout(vim.fn.winlayout()) or p.layout
  p.tree, p.visible = false, false
  for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
    local buf = api.nvim_win_get_buf(w)
    if vim.bo[buf].filetype == "NvimTree" then p.tree = true end
    if vim.b[buf].agent_root == p.cwd then
      p.visible, p.width = true, api.nvim_win_get_width(w)
    end
  end
  p.files = {}
  for _, b in ipairs(api.nvim_list_bufs()) do
    local path = api.nvim_buf_get_name(b)
    if vim.bo[b].buflisted and vim.bo[b].buftype == "" and vim.fs.relpath(p.cwd, path) then
      table.insert(p.files, path)
    end
  end
end

function M.save(p)
  if not p.layout and #p.chats == 0 then return end
  local state = { root = p.cwd, layout = p.layout, files = p.files, tree = p.tree,
    width = p.width, visible = p.visible, chats = {}, saved = os.time() }
  local info = M.info(p.chats)
  for i, c in ipairs(p.chats) do
    local id = (info[i] or {}).session
    table.insert(state.chats, { name = c.name, title = c.title, session = id, cwd = c.cwd,
      branch = c.branch, base = c.base, id = c.id })
    if c == p.active then state.active = i end
  end
  vim.fn.mkdir(dir, "p", 448)
  local tmp = file(p.cwd) .. "." .. vim.fn.getpid()
  if vim.fn.writefile({ vim.json.encode(state) }, tmp) == 0 then
    vim.uv.fs_chmod(tmp, 384)
    assert(vim.uv.fs_rename(tmp, file(p.cwd)))
  end
end

function M.load(cwd)
  if vim.fn.filereadable(file(cwd)) ~= 1 then return end
  local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(file(cwd))))
  if ok and type(data) == "table" and data.root == cwd and type(data.chats) == "table" then return data end
end

function M.recent()
  local roots = {}
  for _, f in ipairs(vim.fn.glob(dir .. "/*.json", false, true)) do
    local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(f)))
    if ok and type(data) == "table" and data.root and vim.fn.isdirectory(data.root) == 1 then table.insert(roots, data.root) end
  end
  return roots
end

-- Rebuild file splits from data only. Never source generated Vimscript or term:// commands.
function M.restore_files(state)
  local tree = package.loaded["nvim-tree.api"]
  if tree and tree.tree.is_visible() then tree.tree.close() end
  local selected
  local function open(node, win)
    api.nvim_set_current_win(win)
    if node.path then
      if vim.fn.filereadable(node.path) ~= 1 then return end
      api.nvim_win_set_buf(win, vim.fn.bufadd(node.path))
      pcall(api.nvim_win_set_cursor, win, node.cursor)
      if node.active or not selected then selected = win end
      return
    end
    local wins = { win }
    for i = 2, #node.children do
      vim.cmd(node.direction == "row" and "rightbelow vsplit" or "rightbelow split")
      wins[i] = api.nvim_get_current_win()
    end
    for i, child in ipairs(node.children) do open(child, wins[i]) end
    for i, child in ipairs(node.children) do
      if node.direction == "row" and child.width then pcall(api.nvim_win_set_width, wins[i], child.width)
      elseif child.height then pcall(api.nvim_win_set_height, wins[i], child.height) end
    end
  end
  for _, path in ipairs(state.files or {}) do
    if vim.fn.filereadable(path) == 1 then vim.bo[vim.fn.bufadd(path)].buflisted = true end
  end
  if state.layout then open(state.layout, api.nvim_get_current_win()) end
  if tree and state.tree then tree.tree.open({ path = state.root, find_file = true }) end
  if selected then api.nvim_set_current_win(selected) end
end

return M
