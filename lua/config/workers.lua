-- Jobs belong to a checkout. Every editor and provider uses the same queue.
local M = {}
local api = vim.api
local repo = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))))
local command = { repo .. "/bin/nvim-agent", "--request" }

function M.environment(root)
  return {
    NVIM_AGENT_ROOT = root,
    -- Inherit the editor ink. Some CLIs otherwise cache a dark prompt fill.
    NO_COLOR = "1",
    PATH = repo .. "/bin:" .. vim.env.PATH,
  }
end

local function request(root, args, callback)
  local opts = { env = { NVIM_AGENT_ROOT = root }, text = true, stdin = vim.json.encode(args) }
  local function decode(res)
    local ok, reply = pcall(vim.json.decode, res.stdout or "")
    if not ok or type(reply) ~= "table" then
      return { error = "Queue unavailable. Check :AgentTasks before resubmitting." }
    end
    return reply
  end
  if callback then
    vim.system(command, opts, vim.schedule_wrap(function(res) callback(decode(res)) end))
  else
    return decode(vim.system(command, opts):wait(100000))
  end
end

function M.list(root)
  local result = request(root, { action = "list" })
  if result.error then vim.notify(result.error, vim.log.levels.WARN) end
  return result.workers or {}
end

function M.worktree(root, title)
  local result = request(root, { action = "worktree", title = title })
  if result.error then error(result.error) end
  return result
end

local function report(path, id)
  local panel = require("config.report").open("Tasks")
  local args = id and { action = "read", id = id } or { action = "report" }
  local previous, mtime, active
  local db = vim.fs.dirname(vim.fn.stdpath("state")) .. "/nvim/agent-jobs/jobs.sqlite3"
  local function refresh()
    if not api.nvim_buf_is_valid(panel.buf) then return end
    local stat = vim.uv.fs_stat(db)
    if stat and not active and vim.deep_equal(mtime, stat.mtime) then
      vim.defer_fn(refresh, 1000)
      return
    end
    mtime = stat and stat.mtime
    request(path, args, function(result)
      if not api.nvim_buf_is_valid(panel.buf) then return end
      local lines = { "  " .. vim.fn.fnamemodify(path, ":~"), "" }
      local tasks = result.workers or (result.id and { result }) or {}
      if #tasks == 0 then table.insert(lines, "  " .. (result.error or "No tasks yet")) end
      active = false
      for _, w in ipairs(tasks) do
        if w.status == "queued" or w.status == "running" or w.status == "stopping" then active = true end
        local deps = #w.after > 0 and ("  after #" .. table.concat(w.after, ", #")) or ""
        local n = w.queued - (w.status == "queued" and 1 or 0)
        local pending = n > 0 and ("  +" .. n .. " queued") or ""
        table.insert(lines, ("  #%d   %-9s  %-10s%s%s"):format(w.id, w.provider, w.status, deps, pending))
        if w.cwd ~= path then table.insert(lines, "       " .. w.cwd) end
        local answer = w.error or w.result
        if answer then
          local text = vim.split(answer, "\n", { plain = true })
          for i, line in ipairs(text) do
            if not id and (i > 5 or #line > 500) then
              table.insert(lines, "       Full result in :AgentTasks " .. w.id)
              break
            end
            table.insert(lines, "       " .. line)
          end
        end
        table.insert(lines, "")
      end
      if not vim.deep_equal(previous, lines) then
        panel.update(lines)
        previous = lines
      end
      -- Refresh only the open report. A different editor may submit more work.
      vim.defer_fn(refresh, 1000)
    end)
  end
  refresh()
end

function M.setup(project)
  local function root()
    local p = project()
    return p.active and p.active.cwd or p.cwd
  end
  local function submit(action, args)
    args.action = action
    local result = request(root(), args)
    if result.error then return vim.notify(result.error, vim.log.levels.WARN) end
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
  api.nvim_create_user_command("AgentTasks", function(opts)
    if opts.args ~= "" and not tonumber(opts.args) then return vim.notify("Expected a task number") end
    report(root(), tonumber(opts.args))
  end, { nargs = "?" })
  vim.keymap.set("n", "<leader>at", "<cmd>AgentTasks<cr>", { desc = "Task queue" })
end

return M
