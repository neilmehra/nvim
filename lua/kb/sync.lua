-- lua/kb/sync.lua
-- Smooth, zero-subprocess live cursor/scroll + unsaved-buffer sync to kg-serve.
local M = {}

local uv = vim.uv or vim.loop
local HOST = "127.0.0.1"
local PORT = 7879

local cursor_timer = nil
local preview_timer = nil
local backoff_until = 0
local last_sent_cursor = nil

local function slug_for_buf(buf)
  local path = vim.api.nvim_buf_get_name(buf)
  return path:match("/entities/([^/]+)%.md$")
end

---Fire-and-forget JSON POST over a raw libuv TCP socket (<0.2ms, no curl fork).
local function post_json(endpoint, payload, force)
  local now = uv.now()
  if not force and now < backoff_until then
    return
  end

  local ok, body = pcall(vim.json.encode, payload)
  if not ok or not body then return end

  local req = table.concat({
    "POST " .. endpoint .. " HTTP/1.1",
    "Host: " .. HOST .. ":" .. PORT,
    "Content-Type: application/json",
    "Content-Length: " .. tostring(#body),
    "Connection: close",
    "",
    body,
  }, "\r\n")

  local client = uv.new_tcp()
  if not client then return end

  client:connect(HOST, PORT, function(err)
    if err then
      backoff_until = uv.now() + 1500
      if not client:is_closing() then client:close() end
      return
    end
    backoff_until = 0
    client:write(req, function()
      if not client:is_closing() then client:close() end
    end)
  end)
end

local function current_cursor_payload(buf)
  local slug = slug_for_buf(buf)
  if not slug then return nil end

  local win = vim.api.nvim_get_current_win()
  if vim.api.nvim_win_get_buf(win) ~= buf then return nil end

  local pos = vim.api.nvim_win_get_cursor(win)
  local total = vim.api.nvim_buf_line_count(buf)
  local top = vim.fn.line("w0")
  local bottom = vim.fn.line("w$")

  return {
    slug = slug,
    line = pos[1],
    totalLines = total,
    topLine = top,
    bottomLine = bottom,
  }
end

function M.reset_backoff()
  backoff_until = 0
  last_sent_cursor = nil
end

function M.send_cursor(buf, force)
  buf = buf or vim.api.nvim_get_current_buf()
  local payload = current_cursor_payload(buf)
  if not payload then return end

  local sig = string.format("%s:%d:%d:%d", payload.slug, payload.line, payload.topLine, payload.bottomLine)
  if not force and sig == last_sent_cursor then return end
  last_sent_cursor = sig

  post_json("/api/cursor", payload, force)
end

function M.send_preview(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local payload = current_cursor_payload(buf)
  if not payload then return end

  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  payload.content = table.concat(lines, "\n") .. "\n"
  post_json("/api/preview", payload, false)
end

function M.clear_preview(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  local slug = slug_for_buf(buf)
  if not slug then return end
  post_json("/api/preview/clear", { slug = slug }, false)
end

local function schedule_cursor(buf)
  if cursor_timer then
    cursor_timer:stop()
    cursor_timer:close()
    cursor_timer = nil
  end
  cursor_timer = uv.new_timer()
  cursor_timer:start(35, 0, vim.schedule_wrap(function()
    if cursor_timer then
      cursor_timer:stop()
      cursor_timer:close()
      cursor_timer = nil
    end
    if vim.api.nvim_buf_is_valid(buf) then
      M.send_cursor(buf, false)
    end
  end))
end

local function schedule_preview(buf)
  if preview_timer then
    preview_timer:stop()
    preview_timer:close()
    preview_timer = nil
  end
  preview_timer = uv.new_timer()
  preview_timer:start(180, 0, vim.schedule_wrap(function()
    if preview_timer then
      preview_timer:stop()
      preview_timer:close()
      preview_timer = nil
    end
    if vim.api.nvim_buf_is_valid(buf) then
      M.send_preview(buf)
    end
  end))
end

function M.setup()
  local group = vim.api.nvim_create_augroup("KBViewerSync", { clear = true })

  vim.api.nvim_create_autocmd("BufEnter", {
    group = group,
    pattern = "*/kb/entities/*.md",
    callback = function(args)
      M.reset_backoff()
      M.send_cursor(args.buf, true)
    end,
  })

  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "WinScrolled" }, {
    group = group,
    pattern = "*/kb/entities/*.md",
    callback = function(args)
      schedule_cursor(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
    group = group,
    pattern = "*/kb/entities/*.md",
    callback = function(args)
      schedule_preview(args.buf)
    end,
  })

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    pattern = "*/kb/entities/*.md",
    callback = function(args)
      M.clear_preview(args.buf)
    end,
  })
end

return M
