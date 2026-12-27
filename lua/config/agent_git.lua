local M = {}
local api = vim.api
local function git(cwd, args, input)
  local cmd = vim.list_extend({ "git", "-C", cwd }, args)
  local result = vim.system(cmd, { stdin = input }):wait(30000)
  if result.code ~= 0 then error(vim.trim(result.stderr or "") ~= "" and vim.trim(result.stderr) or "Git failed") end
  return result.stdout
end

function M.diff(cwd, base)
  return git(cwd, { "diff", "--no-ext-diff", "--no-textconv", base or "HEAD", "--" })
end

local function apply(p)
  local chat = p.active
  assert(chat and chat.base and chat.cwd ~= p.cwd, "Select an isolated chat first")
  assert(not chat.provider or chat.status == "done", "Wait for a successful task before applying it")
  assert(vim.trim(git(chat.cwd, { "branch", "--show-current" })) == chat.branch, "The worktree branch changed")
  local args = { "diff", "--cached", "--no-ext-diff", "--no-textconv", "--binary", chat.base, "--" }
  local patch = git(chat.cwd, args)
  assert(patch ~= "", "Stage the reviewed hunks in the worktree first")
  local paths = git(chat.cwd, { "diff", "--cached", "--no-renames", "--name-only", "-z", chat.base, "--" })
  local count = 0
  for path in paths:gmatch("[^%z]+") do
    count = count + 1
    local buf = vim.fn.bufnr(p.cwd .. "/" .. path)
    assert(buf < 0 or not vim.bo[buf].modified, "Unsaved destination: " .. path)
    local status = git(p.cwd, { "--literal-pathspecs", "status", "--porcelain", "--", path })
    assert(status == "", "Destination already has changes: " .. path)
  end
  git(p.cwd, { "apply", "--check", "-" }, patch)
  if vim.fn.confirm(("Apply %d reviewed file(s) from %s to %s?"):format(count, chat.branch, p.cwd),
    "&Apply\n&Cancel", 2) ~= 1 then return end
  git(p.cwd, { "apply", "-" }, patch)
  vim.cmd("silent checktime")
  vim.notify("Applied reviewed changes to " .. p.cwd .. " (unstaged)")
end

-- Worker worktrees have the same review path as interactive chats.
local function target(p, arg)
  if arg == "" then return p end
  local cwd = p.active and p.active.cwd or p.cwd
  for _, w in ipairs(require("config.workers").list(cwd)) do
    if w.id == tonumber(arg) then
      if vim.fn.isdirectory(w.cwd) == 0 then
        vim.notify("Task checkout is not available yet", vim.log.levels.WARN)
        return
      end
      return { cwd = cwd, active = w }
    end
  end
  vim.notify("No task #" .. arg .. " in this checkout", vim.log.levels.WARN)
end

function M.setup(project, launch)
  api.nvim_create_user_command("AgentWorktree", function(opts)
    local p = project()
    local name = p.active and p.active.name or "claude"
    if vim.fn.executable(name) == 0 then return vim.notify("Missing " .. name, vim.log.levels.ERROR) end
    local title = opts.args ~= "" and opts.args or "worktree"
    local ok, tree = pcall(require("config.workers").worktree, p.cwd, title)
    if not ok then return vim.notify(tree, vim.log.levels.ERROR) end
    vim.notify("Created " .. tree.branch .. " at " .. tree.cwd)
    launch(p, name, opts.args ~= "" and title or vim.fs.basename(tree.cwd), tree)
  end, { nargs = "*" })
  api.nvim_create_user_command("AgentReview", function(opts)
    local p = target(project(), opts.args)
    if not p then return end
    local chat = p.active
    local args = { "-C" .. (chat and chat.cwd or p.cwd), "--untracked-files=all" }
    if chat and chat.base then table.insert(args, chat.base) end
    require("diffview").open(args)
  end, { nargs = "?" })
  api.nvim_create_user_command("AgentBrowse", function(opts)
    local p = target(project(), opts.args)
    if not p then return end
    require("oil").open(p.active and p.active.cwd or p.cwd)
  end, { nargs = "?" })
  api.nvim_create_user_command("AgentApply", function(opts)
    local p = target(project(), opts.args)
    if not p then return end
    local ok, err = pcall(apply, p)
    if not ok then vim.notify(err, vim.log.levels.WARN) end
  end, { nargs = "?" })
  vim.keymap.set("n", "<leader>ar", "<cmd>AgentReview<cr>", { desc = "Review chat changes" })
  vim.keymap.set("n", "<leader>hs", function() require("gitsigns").stage_hunk() end, { desc = "Stage hunk" })
  vim.keymap.set("n", "<leader>hr", function()
    if vim.fn.confirm("Discard the working hunk here?", "&Discard\n&Cancel", 2) == 1 then
      require("gitsigns").reset_hunk()
    end
  end, { desc = "Reject hunk" })
end
return M
