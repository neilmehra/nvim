-- Jupyter notebooks inside nvim.
--   jupytext.nvim : opens .ipynb as a "# %%" python script, writes back to .ipynb on save
--   molten-nvim   : runs cells on a Jupyter kernel and shows outputs under each cell
--   image.nvim    : draws plots via the kitty graphics protocol (works over SSH + tmux >= 3.3)
--
-- Keys (python buffers): <S-CR> run cell + next, <C-CR> run cell, <leader>j… everything else.

local MARKER = "^# %%%%" -- jupytext percent-format cell marker: "# %%"

-- Find the code lines of the cell containing `lnum`. Returns start, end (1-based, inclusive),
-- whether it's a markdown/raw cell, and whether a "# %%" marker opens it. Trailing blanks dropped.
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

-- Returns false when the cursor isn't inside a "# %%" cell (then it just runs the line).
local function run_cell()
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

local function goto_cell(dir)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local cur = vim.fn.line(".")
  local ms = markers(lines)
  local target
  if dir > 0 then
    for _, m in ipairs(ms) do
      if m > cur then target = m break end
    end
  else
    local here = cell_bounds(lines, cur) - 1 -- marker of the current cell
    for i = #ms, 1, -1 do
      if ms[i] < here then target = ms[i] break end
    end
  end
  if target then
    vim.api.nvim_win_set_cursor(0, { math.min(target + 1, #lines), 0 })
  end
end

local function run_cell_and_next()
  if run_cell() then
    goto_cell(1)
  else
    vim.cmd("normal! j")
  end
end

-- Run every code cell from the top; with `upto`, stop after the cell containing that line.
local function run_cells(upto)
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  for _, m in ipairs(markers(lines)) do
    if upto and m > upto then break end
    local first, last, markdown = cell_bounds(lines, m)
    if not markdown then
      eval(first, last)
    end
  end
end

-- Pick a kernel for a notebook: the kernel whose python lives in the active venv or the
-- nearest .venv above the notebook, else the kernel named in the notebook's metadata.
local function pick_kernel(path)
  local available = vim.fn.MoltenAvailableKernels()
  local venv = vim.env.VIRTUAL_ENV
  if not venv then
    local found = vim.fs.find(".venv", { upward = true, path = vim.fs.dirname(path), type = "directory" })[1]
    venv = found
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

-- Marimo helpers (active background server tracked per nvim session)
local marimo_job = nil
local marimo_port = 2718

local function stop_marimo()
  if marimo_job then
    pcall(vim.fn.jobstop, marimo_job)
    marimo_job = nil
    vim.notify("Marimo: stopped server", vim.log.levels.INFO)
  end
end

local function start_marimo(mode)
  if vim.fn.executable("marimo") == 0 then
    vim.notify("Marimo: `marimo` not found on PATH", vim.log.levels.ERROR)
    return
  end
  local file = vim.fn.expand("%:p")
  if file == "" then return end
  stop_marimo()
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
  vim.notify(string.format("Marimo (%s --watch): http://localhost:%s  [file: %s]", mode, port, vim.fn.fnamemodify(file, ":t")), vim.log.levels.INFO)
end

local function check_marimo()
  local file = vim.fn.expand("%:p")
  if file == "" then return end
  local out = vim.fn.system({ "marimo", "check", file })
  local lvl = vim.v.shell_error == 0 and vim.log.levels.INFO or vim.log.levels.WARN
  vim.notify(out ~= "" and out or "Marimo check passed", lvl)
end

local function export_marimo_html()
  local file = vim.fn.expand("%:p")
  if file == "" then return end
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

local function insert_marimo_cell()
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
    vim.api.nvim_win_set_cursor(0, { start + 8, 4 })
    vim.cmd("startinsert!")
    return
  end
  local row = vim.fn.line(".")
  local snippet = { "", "", "@app.cell", "def _():", "    ", "    return" }
  vim.api.nvim_buf_set_lines(0, row, row, false, snippet)
  vim.api.nvim_win_set_cursor(0, { row + 5, 4 })
  vim.cmd("startinsert!")
end

local function convert_ipynb_to_marimo()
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

local function insert_cell(markdown)
  local row = vim.fn.line(".")
  local header = markdown and "# %% [markdown]" or "# %%"
  local lines = markdown and { "", header, "# ", "" } or { "", header, "" }
  vim.api.nvim_buf_set_lines(0, row, row, false, lines)
  vim.api.nvim_win_set_cursor(0, { row + 3, markdown and 2 or 0 })
  vim.cmd("startinsert!")
end

-- Subtle horizontal cell dividers for "# %%" (jupytext) and "@app.cell" (marimo)
local cell_ns = vim.api.nvim_create_namespace("NotebookCellDividers")
local function decorate_cells(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].filetype ~= "python" then return end
  vim.api.nvim_buf_clear_namespace(buf, cell_ns, 0, -1)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local width = math.min(math.max(vim.api.nvim_win_get_width(0) - 8, 40), 96)
  for i, line in ipairs(lines) do
    local label
    if line:match(MARKER) then
      label = (line:match("%[markdown%]") and " Markdown ") or (line:match("%[raw%]") and " Raw ") or " Code "
    elseif line:match("^@app%.cell") then
      label = " Marimo Cell "
    end
    if label then
      local rule = "───" .. label .. string.rep("─", math.max(width - #label - 3, 8))
      vim.api.nvim_buf_set_extmark(buf, cell_ns, i - 1, 0, {
        virt_lines_above = true,
        virt_lines = { { { rule, "FloatBorder" } } },
        hl_mode = "combine",
      })
    end
  end
end

local function notebook_has_outputs(path)
  local ok, nb = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(path), "\n"))
  end)
  if not ok or type(nb) ~= "table" or type(nb.cells) ~= "table" then return false end
  for _, cell in ipairs(nb.cells) do
    if cell.cell_type == "code" and type(cell.outputs) == "table" and #cell.outputs > 0 then
      return true
    end
  end
  return false
end

-- On opening a .ipynb: start its kernel and show the outputs already saved in the file.
local function init_notebook(buf, path)
  if vim.b[buf].molten_nb_init then return end
  vim.b[buf].molten_nb_init = true
  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_get_current_buf() ~= buf then
      vim.b[buf].molten_nb_init = nil -- retry when the buffer is entered
      return
    end
    require("lazy").load({ plugins = { "molten-nvim" } })
    vim.fn.mkdir(vim.fn.expand("~/.local/share/jupyter/runtime"), "p")
    local kernel = pick_kernel(path)
    if not kernel then return end -- first run will prompt for a kernel
    vim.cmd("MoltenInit " .. kernel)
    if notebook_has_outputs(path) then
      pcall(vim.cmd, "MoltenImportOutput")
    end
    decorate_cells(buf)
  end)
end

local function set_keymaps(buf)
  local function map(mode, lhs, rhs, desc)
    vim.keymap.set(mode, lhs, rhs, { buffer = buf, silent = true, desc = desc })
  end
  map("n", "<S-CR>", run_cell_and_next, "Run cell, go to next")
  map("n", "<C-CR>", run_cell, "Run cell")
  map("n", "<leader>jj", run_cell_and_next, "Run cell, go to next")
  map("n", "<leader>jr", run_cell, "Run cell")
  map("n", "<leader>ja", function() run_cells() end, "Run all cells")
  map("n", "<leader>jA", function() run_cells(vim.fn.line(".")) end, "Run cells above + current")
  map("n", "<leader>jl", "<cmd>MoltenEvaluateLine<cr>", "Run line")
  map("x", "<leader>jr", ":<C-u>MoltenEvaluateVisual<cr>gv<esc>", "Run selection")
  map("n", "<leader>ji", "<cmd>MoltenInit<cr>", "Start kernel")
  map("n", "<leader>jo", "<cmd>noautocmd MoltenEnterOutput<cr>", "Open/enter output")
  map("n", "<leader>jh", "<cmd>MoltenHideOutput<cr>", "Hide output window")
  map("n", "<leader>jd", "<cmd>MoltenDelete<cr>", "Clear cell output")
  map("n", "<leader>jx", "<cmd>MoltenInterrupt<cr>", "Interrupt kernel")
  map("n", "<leader>jR", "<cmd>MoltenRestart!<cr>", "Restart kernel")
  map("n", "<leader>jb", "<cmd>MoltenOpenInBrowser<cr>", "Open HTML output in browser")
  map("n", "<leader>jc", function() insert_cell(false) end, "Insert code cell below")
  map("n", "<leader>jm", function() insert_cell(true) end, "Insert markdown cell below")
  map("n", "]j", function() goto_cell(1) end, "Next cell")
  map("n", "[j", function() goto_cell(-1) end, "Prev cell")
  -- Marimo reactive notebooks (plain .py files)
  map("n", "<leader>me", function() start_marimo("edit") end, "Marimo: edit --watch (live sync)")
  map("n", "<leader>mr", function() start_marimo("run") end, "Marimo: run --watch (app view)")
  map("n", "<leader>ma", insert_marimo_cell, "Marimo: insert @app.cell")
  map("n", "<leader>mC", convert_ipynb_to_marimo, "Marimo: convert .ipynb -> .py")
  map("n", "<leader>mc", check_marimo, "Marimo: check reactive DAG")
  map("n", "<leader>mE", export_marimo_html, "Marimo: export standalone HTML")
  map("n", "<leader>mx", stop_marimo, "Marimo: stop server")
end

return {
  {
    "goerz/jupytext.nvim",
    lazy = false, -- must hook BufReadCmd before any .ipynb is opened
    opts = {
      jupytext = vim.fn.executable("jupytext") == 1 and "jupytext" or (vim.fn.stdpath("data") .. "/venv/bin/jupytext"),
      format = "py:percent",
      -- write synchronously so molten's output export (BufWritePost) lands after jupytext's write
      async_write = false,
      -- default reads metadata.kernelspec.language, which is missing in some notebooks
      filetype = function(path, format, metadata)
        if format:match("^py") then return "python" end
        return require("jupytext").get_filetype(path, format, metadata)
      end,
    },
    config = function(_, opts)
      require("jupytext").setup(opts)
      local grp = vim.api.nvim_create_augroup("NotebookMolten", { clear = true })
      -- jupytext fires BufReadPost/BufWritePost for .ipynb after converting
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufEnter" }, {
        group = grp,
        pattern = "*.ipynb",
        callback = function(e) init_notebook(e.buf, vim.api.nvim_buf_get_name(e.buf)) end,
      })
      -- save outputs of cells run in nvim back into the .ipynb
      vim.api.nvim_create_autocmd("BufWritePost", {
        group = grp,
        pattern = "*.ipynb",
        callback = function()
          local ok, kernels = pcall(vim.fn.MoltenRunningKernels, true)
          if ok and #kernels > 0 then
            pcall(vim.cmd, "MoltenExportOutput!")
          end
        end,
      })
    end,
  },

  {
    "3rd/image.nvim",
    build = false, -- skip the luarocks build; magick_cli just uses ImageMagick's CLI
    opts = {
      backend = "kitty",
      processor = "magick_cli",
      integrations = {
        markdown = { enabled = false },
        asciidoc = { enabled = false },
        neorg = { enabled = false },
        rst = { enabled = false },
        typst = { enabled = false },
      },
      max_width = 100,
      max_height = 25,
      max_width_window_percentage = math.huge,
      max_height_window_percentage = math.huge,
      window_overlap_clear_enabled = true, -- hide plots under telescope/cmp floats
      window_overlap_clear_ft_ignore = { "cmp_menu", "cmp_docs", "noice", "notify", "" },
      tmux_show_only_in_active_window = true, -- don't bleed plots into other tmux windows
      hijack_file_patterns = {},
    },
  },

  {
    "benlubas/molten-nvim",
    version = "^1.0.0",
    ft = { "python" },
    cond = function()
      return vim.fn.executable(vim.fn.stdpath("data") .. "/venv/bin/python") == 1
        or vim.fn.executable("jupyter") == 1
    end,
    dependencies = { "3rd/image.nvim" },
    build = ":UpdateRemotePlugins",
    init = function()
      vim.g.molten_auto_open_output = false -- outputs live under the cell as virtual text
      vim.g.molten_virt_text_output = true
      vim.g.molten_virt_text_max_lines = 30
      vim.g.molten_output_win_max_height = 30
      vim.g.molten_wrap_output = true
      vim.g.molten_use_border_highlights = true
      vim.g.molten_tick_rate = 200
    end,
    config = function()
      -- Inside tmux, plots need a server with allow-passthrough (tmux >= 3.3) plus ImageMagick CLI.
      local has_magick = vim.fn.executable("magick") == 1 or vim.fn.executable("convert") == 1
      local images = has_magick
      if images and vim.env.TMUX then
        local out = vim.fn.system({ "tmux", "show", "-Apv", "allow-passthrough" })
        images = vim.v.shell_error == 0 and (out:match("on%s*$") or out:match("all%s*$")) ~= nil
        if not images then
          vim.api.nvim_create_autocmd("User", {
            pattern = "MoltenInitPost",
            once = true,
            callback = function()
              vim.notify("Molten: plots disabled, this tmux server lacks allow-passthrough. Restart tmux (>= 3.3) to enable.", vim.log.levels.WARN)
            end,
          })
        end
      end
      vim.g.molten_image_provider = images and "image.nvim" or "none"

      local grp = vim.api.nvim_create_augroup("NotebookKeys", { clear = true })
      vim.api.nvim_create_autocmd("FileType", {
        group = grp,
        pattern = "python",
        callback = function(e)
          set_keymaps(e.buf)
          decorate_cells(e.buf)
        end,
      })
      vim.api.nvim_create_autocmd({ "BufEnter", "TextChanged", "InsertLeave" }, {
        group = grp,
        callback = function(e)
          if vim.bo[e.buf].filetype == "python" then
            decorate_cells(e.buf)
          end
        end,
      })
      for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == "python" then
          set_keymaps(buf)
          decorate_cells(buf)
        end
      end
      local ok, wk = pcall(require, "which-key")
      if ok then
        wk.add({
          { "<leader>j", group = "jupyter" },
          { "<leader>m", group = "marimo" },
        })
      end
      vim.api.nvim_create_autocmd("VimLeavePre", { callback = stop_marimo })
    end,
  },
}
