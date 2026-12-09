local M = {}

local MARKER = "^# %%%%"
local cell_ns = vim.api.nvim_create_namespace("NotebookCellDividers")
local marimo_job = nil
local marimo_port = 2718
local decorate_timers = {}
local DECORATE_DEBOUNCE_MS = 150

local function cell_bounds(lines, lnum)
  local s = lnum
  while s > 1 and not lines[s]:match(MARKER) do
    s = s - 1
  end
  local has_marker = lines[s]:match(MARKER) ~= nil
  local markdown = has_marker and (lines[s]:match("%[markdown%]") or lines[s]:match("%[raw%]")) ~= nil
  local first = has_marker and s + 1 or s
  local last = first
  while last <= #lines and not lines[last]:match(MARKER) do
    last = last + 1
  end
  last = last - 1
  while last >= first and lines[last]:match("^%s*$") do
    last = last - 1
  end
  return first, last, markdown, has_marker
end

local function markers(lines)
  local out = {}
  for i, l in ipairs(lines) do
    if l:match(MARKER) then
      table.insert(out, i)
    end
  end
  return out
end

local function eval(first, last)
  if last >= first then
    vim.fn.MoltenEvaluateRange(first, last)
  end
end

function M.run_cell()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local first, last, markdown, has_marker = cell_bounds(lines, vim.fn.line("."))
  if not has_marker then
    vim.cmd("MoltenEvaluateLine")
    return false
  end
  if not markdown then
    eval(first, last)
  end
  return true
end

function M.goto_cell(dir)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local cur = vim.fn.line(".")
  local ms = markers(lines)
  local target
  if dir > 0 then
    for _, m in ipairs(ms) do
      if m > cur then
        target = m
        break
      end
    end
  else
    local here = cell_bounds(lines, cur) - 1
    for i = #ms, 1, -1 do
      if ms[i] < here then
        target = ms[i]
        break
      end
    end
  end
  if target then
    vim.api.nvim_win_set_cursor(0, { math.min(target + 1, #lines), 0 })
  end
end

function M.run_cell_and_next()
  if M.run_cell() then
    M.goto_cell(1)
  else
    vim.cmd("normal! j")
  end
end

function M.run_cells(upto)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for _, m in ipairs(markers(lines)) do
    if upto and m > upto then
      break
    end
    local first, last, markdown = cell_bounds(lines, m)
    if not markdown then
      eval(first, last)
    end
  end
end

local function pick_kernel(path)
  local available = vim.fn.MoltenAvailableKernels()
  local venv = vim.env.VIRTUAL_ENV
  if not venv then
    venv = vim.fs.find(".venv", { upward = true, path = vim.fs.dirname(path), type = "directory" })[1]
  end
  if venv then
    local roots = { venv .. "/", (vim.uv.fs_realpath(venv) or venv) .. "/" }
    local specs = {}
    for _, dir in ipairs({ "~/.local/share/jupyter/kernels", "/usr/local/share/jupyter/kernels", "/usr/share/jupyter/kernels" }) do
      vim.list_extend(specs, vim.fn.glob(dir .. "/*/kernel.json", false, true))
    end
    for _, spec in ipairs(specs) do
      local ok, data = pcall(vim.json.decode, table.concat(vim.fn.readfile(spec), "\n"))
      local name = vim.fs.basename(vim.fs.dirname(spec))
      local py = ok and data.argv and data.argv[1] or ""
      if (vim.startswith(py, roots[1]) or vim.startswith(py, roots[2])) and vim.tbl_contains(available, name) then
        return name
      end
    end
  end
  local ok, name = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n")).metadata.kernelspec.name
  end)
  if ok and vim.tbl_contains(available, name) then
    return name
  end
  for _, fallback in ipairs({ "analysis", "data-venv", "python3" }) do
    if vim.tbl_contains(available, fallback) then
      return fallback
    end
  end
end

function M.stop_marimo()
  if marimo_job then
    pcall(vim.fn.jobstop, marimo_job)
    marimo_job = nil
    vim.notify("Marimo: stopped server", vim.log.levels.INFO)
  end
end

function M.start_marimo(mode)
  if vim.fn.executable("marimo") == 0 then
    vim.notify("Marimo: `marimo` not found on PATH", vim.log.levels.ERROR)
    return
  end
  local file = vim.fn.expand("%:p")
  if file == "" then
    return
  end
  M.stop_marimo()
  local port = tostring(marimo_port)
  local cmd = { "marimo", mode, "--watch", "--host", "0.0.0.0", "--port", port, "--headless", "--no-token", file }
  marimo_job = vim.fn.jobstart(cmd, {
    on_exit = function(_, code)
      marimo_job = nil
      if code ~= 0 and code ~= 143 then
        vim.schedule(function()
          vim.notify("Marimo exited (" .. code .. ")", vim.log.levels.WARN)
        end)
      end
    end,
  })
  vim.notify(
    string.format("Marimo (%s --watch): http://localhost:%s  [file: %s]", mode, port, vim.fn.fnamemodify(file, ":t")),
    vim.log.levels.INFO
  )
end

function M.check_marimo()
  local file = vim.fn.expand("%:p")
  if file == "" then
    return
  end
  local out = vim.fn.system({ "marimo", "check", file })
  local lvl = vim.v.shell_error == 0 and vim.log.levels.INFO or vim.log.levels.WARN
  vim.notify(out ~= "" and out or "Marimo check passed", lvl)
end

function M.export_marimo_html()
  local file = vim.fn.expand("%:p")
  if file == "" then
    return
  end
  local html = file:gsub("%.py$", "") .. ".html"
  vim.notify("Marimo: exporting " .. vim.fn.fnamemodify(html, ":t") .. " ...", vim.log.levels.INFO)
  vim.fn.jobstart({ "marimo", "export", "html", file, "-o", html }, {
    on_exit = function(_, code)
      vim.schedule(function()
        if code == 0 then
          vim.notify("Marimo: exported " .. html, vim.log.levels.INFO)
        else
          vim.notify("Marimo: HTML export failed (code " .. code .. ")", vim.log.levels.ERROR)
        end
      end)
    end,
  })
end

function M.insert_marimo_cell()
  local buf_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local has_app = false
  for _, l in ipairs(buf_lines) do
    if l:match("marimo%.App") then
      has_app = true
      break
    end
  end
  if not has_app then
    local template = {
      "import marimo",
      "",
      'app = marimo.App(width="medium")',
      "",
      "",
      "@app.cell",
      "def _():",
      "    ",
      "    return",
      "",
      "",
      'if __name__ == "__main__":',
      "    app.run()",
    }
    local start = (#buf_lines == 1 and buf_lines[1] == "") and 0 or #buf_lines
    vim.api.nvim_buf_set_lines(0, start, #buf_lines, false, template)
    vim.b[0].notebook_has_cells = true
    M.decorate_cells(0)
    vim.api.nvim_win_set_cursor(0, { start + 8, 4 })
    vim.cmd("startinsert!")
    return
  end
  local row = vim.fn.line(".")
  local snippet = { "", "", "@app.cell", "def _():", "    ", "    return" }
  vim.api.nvim_buf_set_lines(0, row, row, false, snippet)
  vim.b[0].notebook_has_cells = true
  M.decorate_cells(0)
  vim.api.nvim_win_set_cursor(0, { row + 5, 4 })
  vim.cmd("startinsert!")
end

function M.convert_ipynb_to_marimo()
  local file = vim.fn.expand("%:p")
  if not file:match("%.ipynb$") then
    vim.notify("Marimo convert: current buffer is not an .ipynb file", vim.log.levels.WARN)
    return
  end
  if vim.fn.executable("marimo") == 0 then
    vim.notify("Marimo: `marimo` not found on PATH", vim.log.levels.ERROR)
    return
  end
  local out_py = file:gsub("%.ipynb$", "_marimo.py")
  local res = vim.fn.system({ "marimo", "convert", file, "-o", out_py })
  if vim.v.shell_error ~= 0 then
    vim.notify("Marimo convert failed: " .. res, vim.log.levels.ERROR)
    return
  end
  vim.notify("Converted to " .. vim.fn.fnamemodify(out_py, ":t"), vim.log.levels.INFO)
  vim.cmd("edit " .. vim.fn.fnameescape(out_py))
end

function M.insert_cell(markdown)
  local row = vim.fn.line(".")
  local header = markdown and "# %% [markdown]" or "# %%"
  local lines = markdown and { "", header, "# ", "" } or { "", header, "" }
  vim.api.nvim_buf_set_lines(0, row, row, false, lines)
  vim.b[0].notebook_has_cells = true
  M.decorate_cells(0)
  vim.api.nvim_win_set_cursor(0, { row + 3, markdown and 2 or 0 })
  vim.cmd("startinsert!")
end

local function is_cell_line(line)
  return line:sub(1, 4) == "# %%" or line:sub(1, 9) == "@app.cell"
end

local function stop_decorate_timer(buf)
  local timer = decorate_timers[buf]
  if timer then
    decorate_timers[buf] = nil
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
  end
end

function M.decorate_cells(buf)
  buf = (buf and buf ~= 0) and buf or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "python" then
    return
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local found = {}
  for i = 1, #lines do
    local line = lines[i]
    if line:sub(1, 4) == "# %%" then
      local label = (line:find("[markdown]", 5, true) and " Markdown ")
        or (line:find("[raw]", 5, true) and " Raw ")
        or " Code "
      found[#found + 1] = { i - 1, label }
    elseif line:sub(1, 9) == "@app.cell" then
      found[#found + 1] = { i - 1, " Marimo Cell " }
    end
  end
  if #found == 0 then
    if vim.b[buf].notebook_has_cells then
      vim.api.nvim_buf_clear_namespace(buf, cell_ns, 0, -1)
    end
    vim.b[buf].notebook_has_cells = false
    vim.b[buf].notebook_last_width = nil
    return
  end
  vim.b[buf].notebook_has_cells = true
  local width = math.min(math.max(vim.api.nvim_win_get_width(0) - 8, 40), 96)
  vim.b[buf].notebook_last_width = width
  vim.api.nvim_buf_clear_namespace(buf, cell_ns, 0, -1)
  for _, item in ipairs(found) do
    local lnum, label = item[1], item[2]
    local rule = "───" .. label .. string.rep("─", math.max(width - #label - 3, 8))
    vim.api.nvim_buf_set_extmark(buf, cell_ns, lnum, 0, {
      virt_lines_above = true,
      virt_lines = { { { rule, "FloatBorder" } } },
      hl_mode = "combine",
    })
  end
end

local function schedule_decorate(buf)
  local timer = decorate_timers[buf]
  if not timer then
    timer = vim.uv.new_timer()
    decorate_timers[buf] = timer
  end
  timer:stop()
  timer:start(
    DECORATE_DEBOUNCE_MS,
    0,
    vim.schedule_wrap(function()
      if vim.api.nvim_buf_is_valid(buf) then
        M.decorate_cells(buf)
      else
        stop_decorate_timer(buf)
      end
    end)
  )
end

local function inserted_range_has_cell(buf)
  local s = vim.fn.line("'[")
  local e = vim.fn.line("']")
  if s < 1 or e < s then
    return false
  end
  local lines = vim.api.nvim_buf_get_lines(buf, s - 1, e, false)
  for i = 1, #lines do
    if is_cell_line(lines[i]) then
      return true
    end
  end
  return false
end

local function attach_python_buffer(buf, grp)
  if not vim.api.nvim_buf_is_valid(buf) or vim.b[buf].notebook_attached then
    return
  end
  vim.b[buf].notebook_attached = true
  M.set_keymaps(buf)
  M.decorate_cells(buf)
  vim.api.nvim_create_autocmd("TextChanged", {
    group = grp,
    buffer = buf,
    callback = function(e)
      if vim.b[e.buf].notebook_has_cells then
        schedule_decorate(e.buf)
      end
    end,
  })
  vim.api.nvim_create_autocmd("InsertLeave", {
    group = grp,
    buffer = buf,
    callback = function(e)
      if vim.b[e.buf].notebook_has_cells or inserted_range_has_cell(e.buf) then
        vim.b[e.buf].notebook_has_cells = true
        schedule_decorate(e.buf)
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufEnter", {
    group = grp,
    buffer = buf,
    callback = function(e)
      if vim.b[e.buf].notebook_has_cells then
        local width = math.min(math.max(vim.api.nvim_win_get_width(0) - 8, 40), 96)
        if vim.b[e.buf].notebook_last_width ~= width then
          M.decorate_cells(e.buf)
        end
      end
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = grp,
    buffer = buf,
    once = true,
    callback = function(e)
      stop_decorate_timer(e.buf)
    end,
  })
end

local function notebook_has_outputs(path)
  local ok, nb = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  end)
  if not ok or type(nb) ~= "table" or type(nb.cells) ~= "table" then
    return false
  end
  for _, cell in ipairs(nb.cells) do
    if cell.cell_type == "code" and type(cell.outputs) == "table" and #cell.outputs > 0 then
      return true
    end
  end
  return false
end

function M.init_notebook(buf, path)
  if vim.b[buf].molten_nb_init then
    return
  end
  vim.b[buf].molten_nb_init = true
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_get_current_buf() ~= buf then
      vim.b[buf].molten_nb_init = nil
      return
    end
    require("lazy").load({ plugins = { "molten-nvim" } })
    vim.fn.mkdir(vim.fn.expand("~/.local/share/jupyter/runtime"), "p")
    local kernel = pick_kernel(path)
    if not kernel then
      return
    end
    vim.cmd("MoltenInit " .. kernel)
    if notebook_has_outputs(path) then
      pcall(vim.cmd, "MoltenImportOutput")
    end
    M.decorate_cells(buf)
  end)
end

function M.set_keymaps(buf)
  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = desc })
  end
  map("n", "<S-CR>", M.run_cell_and_next, "Run cell, go to next")
  map("n", "<C-CR>", M.run_cell, "Run cell")
  map("n", "<leader>jj", M.run_cell_and_next, "Run cell, go to next")
  map("n", "<leader>jr", M.run_cell, "Run cell")
  map("n", "<leader>ja", function() M.run_cells() end, "Run all cells")
  map("n", "<leader>jA", function() M.run_cells(vim.fn.line(".")) end, "Run cells above + current")
  map("n", "<leader>jl", "<cmd>MoltenEvaluateLine<cr>", "Run line")
  map("x", "<leader>jr", ":<C-u>MoltenEvaluateVisual<cr>gv<esc>", "Run selection")
  map("n", "<leader>ji", "<cmd>MoltenInit<cr>", "Start kernel")
  map("n", "<leader>jo", "<cmd>noautocmd MoltenEnterOutput<cr>", "Open/enter output")
  map("n", "<leader>jh", "<cmd>MoltenHideOutput<cr>", "Hide output window")
  map("n", "<leader>jd", "<cmd>MoltenDelete<cr>", "Clear cell output")
  map("n", "<leader>jx", "<cmd>MoltenInterrupt<cr>", "Interrupt kernel")
  map("n", "<leader>jR", "<cmd>MoltenRestart!<cr>", "Restart kernel")
  map("n", "<leader>jb", "<cmd>MoltenOpenInBrowser<cr>", "Open HTML output in browser")
  map("n", "<leader>jc", function() M.insert_cell(false) end, "Insert code cell below")
  map("n", "<leader>jm", function() M.insert_cell(true) end, "Insert markdown cell below")
  map("n", "]j", function() M.goto_cell(1) end, "Next cell")
  map("n", "[j", function() M.goto_cell(-1) end, "Prev cell")
  map("n", "<leader>me", function() M.start_marimo("edit") end, "Marimo: edit --watch (live sync)")
  map("n", "<leader>mr", function() M.start_marimo("run") end, "Marimo: run --watch (app view)")
  map("n", "<leader>ma", M.insert_marimo_cell, "Marimo: insert @app.cell")
  map("n", "<leader>mC", M.convert_ipynb_to_marimo, "Marimo: convert .ipynb -> .py")
  map("n", "<leader>mc", M.check_marimo, "Marimo: check reactive DAG")
  map("n", "<leader>mE", M.export_marimo_html, "Marimo: export standalone HTML")
  map("n", "<leader>mx", M.stop_marimo, "Marimo: stop server")
end

function M.setup_molten()
  local has_magick = vim.fn.executable("magick") == 1 or vim.fn.executable("convert") == 1
  vim.g.molten_image_provider = has_magick and "image.nvim" or "none"
  if has_magick and vim.env.TMUX then
    vim.system({ "tmux", "show", "-Apv", "allow-passthrough" }, { text = true }, function(res)
      local ok_pass = res.code == 0 and res.stdout and (res.stdout:match("on%s*$") or res.stdout:match("all%s*$")) ~= nil
      if not ok_pass then
        vim.schedule(function()
          vim.g.molten_image_provider = "none"
          vim.api.nvim_create_autocmd("User", {
            pattern = "MoltenInitPost",
            once = true,
            callback = function()
              vim.notify(
                "Molten: plots disabled, this tmux server lacks allow-passthrough. Restart tmux (>= 3.3) to enable.",
                vim.log.levels.WARN
              )
            end,
          })
        end)
      end
    end)
  end

  local grp = vim.api.nvim_create_augroup("NotebookKeys", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = grp,
    pattern = "python",
    callback = function(e)
      attach_python_buffer(e.buf, grp)
    end,
  })
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "python" then
      attach_python_buffer(buf, grp)
    end
  end

  local function register_wk()
    local wk = package.loaded["which-key"]
    if wk then
      wk.add({
        { "<leader>j", group = "jupyter" },
        { "<leader>m", group = "marimo" },
      })
    end
  end
  if package.loaded["which-key"] then
    register_wk()
  else
    vim.api.nvim_create_autocmd("User", {
      group = grp,
      pattern = "VeryLazy",
      once = true,
      callback = register_wk,
    })
  end
  vim.api.nvim_create_autocmd("VimLeavePre", { group = grp, callback = M.stop_marimo })
end

return M
