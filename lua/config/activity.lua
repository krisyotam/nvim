local M = {}
local api = vim.api
local marks = { running = "* ", waiting = "? ", done = "+ ", failed = "! " }
function M.mark(chat) return marks[chat.status] or "" end

-- Only use explicit CLI cues. Terminal repaints by themselves are not progress.
local function inspect(c)
  if not api.nvim_buf_is_valid(c.buf) then return end
  local title = (vim.b[c.buf].term_title or ""):lower()
  local count = api.nvim_buf_line_count(c.buf)
  local text = table.concat(api.nvim_buf_get_lines(c.buf, math.max(count - 55, 0), count, false), "\n"):lower()
  if title:find("action required", 1, true) or title:find("waiting_for") or text:find("trust and continue", 1, true)
    or text:find("yes, i trust", 1, true) or text:find("would you like to run the following command", 1, true)
    or text:find("do you want to proceed?", 1, true) then return "waiting" end
  if text:find("esc to interrupt", 1, true) or text:find("esc to cancel", 1, true)
    or title:match("^agy %S+ running") or title:match("^agy %S+ generating") then return "running" end
  if title:match("^agy %S+ error") or text:find("exceeded your current quota", 1, true)
    or text:find("failed to authenticate", 1, true) then return "failed" end
  if c.status == "running" or c.status == "done" then return "done" end
end

function M.watch(projects, refresh)
  local function poll()
    if vim.v.exiting ~= vim.NIL then return end
    local changed = false
    for _, p in pairs(projects) do
      for _, c in ipairs(p.chats) do
        local status = inspect(c)
        if c.status ~= status then
          c.status = status
          changed = true
        end
      end
    end
    if changed then refresh() end
    vim.defer_fn(poll, 1000)
  end
  vim.defer_fn(poll, 1000)
end
return M
