local M = {}
local function percent(n)
  return type(n) == "number" and ("%.1f%%"):format(n) or "n/a"
end
local function tokens(n) return n and tostring(n) or "n/a" end

function M.setup(project)
  vim.api.nvim_create_user_command("AgentUsage", function()
    local p = project()
    local panel = require("config.report").open("Usage")
    local lines = { "  " .. vim.fn.fnamemodify(p.cwd, ":~"), "",
      "  CHAT                             TOKENS     CONTEXT     LIMITS REMAINING", "" }
    local info = require("config.sessions").info(p.chats, true)
    for i, chat in ipairs(p.chats) do
      local d = info[i] or {}
      local limits = {}
      for _, k in ipairs({ "primary", "secondary" }) do
        if d[k] then
          local mins, remaining = unpack(d[k])
          local window = mins >= 1440 and ("%gd"):format(mins/1440) or ("%gh"):format(mins/60)
          table.insert(limits, window .. " " .. percent(remaining))
        end
      end
      local title = chat.name .. " " .. (chat.title or chat.id)
      local context = d.context
      if chat.name == "agy" then
        context = tonumber((vim.b[chat.buf].term_title or ""):match(" (%d+%.?%d*)$"))
      end
      table.insert(lines, ("  %-29s %10s     %-9s   %s"):format(title, tokens(d.tokens),
        percent(context), #limits > 0 and table.concat(limits, "  ") or "n/a"))
    end
    local tasks = require("config.workers").list(p.active and p.active.cwd or p.cwd)
    if #tasks > 0 then
      vim.list_extend(lines, { "", "  TASKS IN CURRENT CHECKOUT", "" })
      for _, w in ipairs(tasks) do
        table.insert(lines, ("  #%-3d %-24s %10s     %s"):format(w.id, w.provider, tokens(w.usage), w.status))
      end
    end
    vim.list_extend(lines, { "", "  Last reported usage. Context uses the last turn where available.",
      "  n/a = no measurement. Claude subscription limits are in /usage." })
    panel.update(lines)
    if vim.fn.executable("agy") == 0 then return end
    vim.system({ "agy", "--no-server", "usage", "--json" }, { text = true, timeout = 10000 },
      vim.schedule_wrap(function(res)
        if not vim.api.nvim_buf_is_valid(panel.buf) then return end
        local ok, data = pcall(vim.json.decode, res.stdout or "")
        local groups = ok and vim.tbl_get(data, "command", "data", "groups")
        if type(groups) ~= "table" then
          table.insert(lines, "  Antigravity limits unavailable")
        else
          for _, group in ipairs(groups) do
            local limits = {}
            for _, bucket in ipairs(group.buckets or {}) do
              local n = tonumber(bucket.remaining_fraction)
              table.insert(limits, (bucket.window or bucket.name or "limit") .. " " .. percent(n and 100*n))
            end
            table.insert(lines, "  Antigravity | " .. group.name .. " remaining     " .. table.concat(limits, "    "))
          end
        end
        panel.update(lines)
      end))
  end, {})
  vim.keymap.set("n", "<leader>au", "<cmd>AgentUsage<cr>", { desc = "Agent usage" })
end
return M
