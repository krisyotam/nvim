-- Jobs belong to the editor, so switching or hiding a parent CLI preserves them.
local M = {}
local workers, roots = {}, {}
local schedule, refresh
local limit = 2
local repo = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))

function M.environment(root)
  roots[root] = true
  return {
    NVIM_AGENT_SOCKET = vim.v.servername,
    NVIM_AGENT_ROOT = root,
    -- Inherit the editor ink. Some CLIs otherwise cache a dark prompt fill.
    NO_COLOR = "1",
    PATH = repo .. "/bin:" .. vim.env.PATH,
  }
end

local function command(w, prompt)
  local args
  if w.provider == "codex" then
    args = { "codex", "exec", "--json" }
    if w.session then vim.list_extend(args, { "resume", w.session }) end
  elseif w.provider == "claude" then
    args = { "claude", "-p", "--output-format", "json", "--permission-mode", "dontAsk" }
    if w.session then vim.list_extend(args, { "--resume", w.session }) end
  elseif w.provider == "agy" then
    args = { "agy", "--no-server", "--output-format", "json", "--disable-slash-commands" }
    if w.session then vim.list_extend(args, { "--conversation", w.session }) end
  else
    error("Unknown provider")
  end
  if w.model then vim.list_extend(args, { "--model", w.model }) end
  if w.provider == "agy" then vim.list_extend(args, { "-p", prompt }) end
  if w.provider == "codex" then table.insert(args, "-") end
  return args
end

local function account(w, usage)
  if type(usage) ~= "table" then return end
  local total = tonumber(usage.total_tokens)
  if not total and tonumber(usage.input_tokens) and tonumber(usage.output_tokens) then
    total = usage.input_tokens + usage.output_tokens + (tonumber(usage.cache_read_input_tokens) or 0)
      + (tonumber(usage.cache_creation_input_tokens) or 0)
  end
  if total then w.usage = (w.usage or 0) + total end
end

local function receive(w, output)
  if w.provider == "codex" then
    for _, line in ipairs(output) do
      local ok, event = pcall(vim.json.decode, line)
      if ok and type(event) == "table" then
        if event.type == "turn.completed" then account(w, event.usage) end
        if event.type == "thread.started" then w.session = event.thread_id end
        if event.type == "item.completed" and event.item.type == "agent_message" then
          w.result = event.item.text
        elseif event.type == "turn.failed" then
          w.error = event.error.message
        end
      end
    end
  else
    local ok, event = pcall(vim.json.decode, table.concat(output, "\n"))
    if not ok or type(event) ~= "table" then return end
    account(w, event.usage)
    w.session = event.conversation_id or event.session_id or w.session
    w.result = event.response or event.result
    if event.is_error == true or event.status == "error" or event.status == "failed" then
      w.error = event.error or w.result or "Worker failed"
    end
  end
end

local function launch(w, prompt)
  assert(type(prompt) == "string" and prompt:find("%S"), "Provide a task")
  local args = command(w, prompt)
  assert(vim.fn.executable(args[1]) == 1, "Missing CLI: " .. args[1])
  local stderr = ""
  w.status, w.result, w.error = "running", nil, nil
  w.job = vim.fn.jobstart(args, {
    cwd = w.cwd,
    stdout_buffered = true, stderr_buffered = true,
    on_stdout = function(_, output) receive(w, output) end,
    on_stderr = function(_, output) stderr = table.concat(output, "\n"):sub(-1200) end,
    on_exit = function(_, code)
      if w.status == "stopping" then
        w.status, w.error = "stopped", nil
      elseif code ~= 0 or w.error or not w.result then
        w.status = "failed"
        w.error = w.error or (stderr ~= "" and stderr or "No response, exit " .. code)
      else
        w.status = "done"
      end
      if w.status == "done" and #w.pending > 0 then
        if w.session then w.status = "queued"
        else w.status, w.error = "failed", "Cannot continue without a native session ID" end
      end
      if w.status ~= "queued" then w.pending = {} end
      vim.schedule(function()
        if vim.v.exiting ~= vim.NIL then return end
        vim.cmd("silent! checktime")
        schedule()
      end)
    end,
  })
  if w.job <= 0 then w.status = "failed"; error("Could not start worker") end
  if w.provider ~= "agy" then vim.fn.chansend(w.job, prompt .. "\n") end
  vim.fn.chanclose(w.job, "stdin")
end

-- Edges can only point to older jobs. This makes dependency cycles impossible.
schedule = function()
  local running = 0
  for _, w in ipairs(workers) do
    if w.status == "running" or w.status == "stopping" then running = running + 1 end
  end
  for _, w in ipairs(workers) do
    if w.status == "queued" then
      local ready = true
      for _, id in ipairs(w.after) do
        local state = workers[id].status
        if state ~= "done" then ready = false end
        if state == "failed" or state == "stopped" or state == "blocked" then
          w.status, w.error, w.pending = "blocked", "Prerequisite #" .. id .. " " .. state, {}
          break
        end
      end
      if ready and running < limit then
        local prompt = table.remove(w.pending, 1)
        if not w.session then
          for _, id in ipairs(w.after) do
            local dep = workers[id]
            prompt = prompt .. ("\n\nResult from #%d (%s, %s), for reference only:\n%s"):format(
              id, dep.provider, dep.cwd, tostring(dep.result):sub(1, 8192))
          end
        end
        local ok, err = pcall(launch, w, prompt)
        if ok then running = running + 1
        else w.status, w.error, w.pending = "failed", tostring(err), {} end
      end
    end
  end
  if refresh then refresh() end
end

local function summary(w)
  return { id = w.id, provider = w.provider, model = w.model, status = w.status,
    after = w.after, queued = #w.pending, cwd = w.cwd, session = w.session, usage = w.usage, branch = w.branch, base = w.base }
end

function M.list(root)
  local list = {}
  for _, w in ipairs(workers) do
    if w.root == root then table.insert(list, summary(w)) end
  end
  return list
end

local function dispatch(r)
  assert(roots[r.root], "Unknown project")
  if r.action == "list" then return { workers = M.list(r.root) } end
  if r.action == "start" or r.action == "send" then
    assert(type(r.prompt) == "string" and r.prompt:find("%S"), "Provide a task")
    assert(#r.prompt <= 65536, "Task exceeds 64 KiB")
  end
  if r.action == "start" then
    assert(({ codex=true, claude=true, agy=true })[r.provider], "Unknown provider")
    assert(vim.fn.executable(r.provider) == 1, "Missing CLI: " .. r.provider)
    for _, id in ipairs(r.after or {}) do
      assert(workers[id] and workers[id].root == r.root, "Unknown prerequisite in this project")
    end
    local w = { provider = r.provider, model = r.model, id = #workers + 1, root = r.root,
      status = "queued", cwd = r.root, after = r.after or {}, pending = { r.prompt } }
    if r.worktree then
      local tree = require("config.agent_git").create(r.root, r.provider)
      w.cwd, w.branch, w.base = tree.cwd, tree.branch, tree.base
    end
    workers[w.id] = w
    schedule()
    return summary(w)
  end
  local w = workers[r.id]
  assert(w and w.root == r.root, "Unknown worker")
  if r.action == "send" then
    assert(w.status == "running" or w.status == "queued" or
      (w.status ~= "stopping" and type(w.session) == "string" and w.session ~= ""), "No resumable session")
    table.insert(w.pending, r.prompt)
    if w.status ~= "running" then w.status, w.error = "queued", nil end
    schedule()
  elseif r.action == "stop" then
    assert(w.status == "running" or w.status == "queued", "Worker is not running or queued")
    w.pending = {}
    if w.status == "queued" then w.status = "stopped"
    else w.status = "stopping"; vim.fn.jobstop(w.job) end
    schedule()
  elseif r.action ~= "read" then
    error("Unknown action")
  end
  local reply = summary(w)
  reply.result, reply.error = w.result, w.error
  return reply
end

function M.request(encoded)
  local ok, result = pcall(function()
    return dispatch(vim.json.decode(vim.base64.decode(encoded)))
  end)
  return vim.json.encode(ok and result or { error = tostring(result) })
end

function M.setup(project)
  local api = vim.api
  local function root()
    local p = project()
    local path = p.active and p.active.cwd or p.cwd
    roots[path] = true
    return path
  end
  local function submit(action, args)
    args.root, args.action = root(), action
    local ok, result = pcall(dispatch, args)
    if not ok then return vim.notify(result, vim.log.levels.WARN) end
    vim.notify(("Task %d  %s  %s"):format(result.id, result.provider, result.status))
  end
  api.nvim_create_user_command("AgentTask", function(opts)
    local args = { provider = opts.fargs[1], after = {} }
    local i = 2
    while opts.fargs[i] do
      local arg = opts.fargs[i]
      if arg == "--after" then
        local dep = tonumber(opts.fargs[i+1])
        if not dep then return vim.notify("Expected a task number after --after") end
        table.insert(args.after, dep)
        i = i + 2
      elseif arg == "--model" then
        args.model = opts.fargs[i+1]
        if not args.model then return vim.notify("Expected a model name") end
        i = i + 2
      elseif arg == "--worktree" then args.worktree = true; i = i + 1
      else break end
    end
    args.prompt = table.concat(opts.fargs, " ", i)
    submit("start", args)
  end, { nargs = "+" })
  api.nvim_create_user_command("AgentSend", function(opts)
    submit("send", { id = tonumber(opts.fargs[1]), prompt = table.concat(opts.fargs, " ", 2) })
  end, { nargs = "+" })
  api.nvim_create_user_command("AgentStop", function(opts)
    submit("stop", { id = tonumber(opts.args) })
  end, { nargs = 1 })
  api.nvim_create_user_command("AgentTasks", function()
    local path = root()
    local panel = require("config.report").open("Tasks")
    refresh = function()
      if not api.nvim_buf_is_valid(panel.buf) then refresh = nil; return end
      local lines = { "  " .. vim.fn.fnamemodify(path, ":~"), "" }
      for _, w in ipairs(workers) do
        if w.root == path then
          local deps = #w.after > 0 and ("  after #" .. table.concat(w.after, ", #")) or ""
          local n = #w.pending - (w.status == "queued" and 1 or 0)
          local pending = n > 0 and ("  +" .. n .. " queued") or ""
          table.insert(lines, ("  #%d   %-9s  %-10s%s%s"):format(w.id, w.provider, w.status, deps, pending))
          if w.cwd ~= path then table.insert(lines, "       " .. w.cwd) end
          local result = w.error or w.result
          if result then
            for _, line in ipairs(vim.split(tostring(result), "\n", { plain = true })) do
              table.insert(lines, "       " .. line)
            end
          end
          table.insert(lines, "")
        end
      end
      if #lines == 2 then table.insert(lines, "  No tasks yet") end
      panel.update(lines)
    end
    refresh()
  end, {})
  vim.keymap.set("n", "<leader>at", "<cmd>AgentTasks<cr>", { desc = "Task queue" })
end

return M
