-- lua/typst_symbols.lua
-- Conceal official Typst `sym` symbols inside Markdown math ($...$ / $$...$$),
-- explicitly excluding Typst shorthands (->, |->, !=, <=, >=, ..., --, ---).
local M = {}

local ns = vim.api.nvim_create_namespace("typst_md_symbols")
local sym_map = nil

-- Invisible control tokens from markview's table we don't want turning into visible text.
local SKIP = {
  wj = true,
  zwj = true,
  zwnj = true,
  zws = true,
  lrm = true,
}

-- Top-level Typst 0.15 `sym.*` symbols (double-struck letters + common operators)
-- merged on top of markview.symbols.typst_entries so coverage matches typst.app/docs/reference/symbols/sym/.
local EXTRA_SYMS = {
  AA = "𝔸", BB = "𝔹", CC = "ℂ", DD = "𝔻", EE = "𝔼", FF = "𝔽", GG = "𝔾",
  HH = "ℍ", II = "𝕀", JJ = "𝕁", KK = "𝕂", LL = "𝕃", MM = "𝕄", NN = "ℕ",
  OO = "𝕆", PP = "ℙ", QQ = "ℚ", RR = "ℝ", SS = "𝕊", TT = "𝕋", UU = "𝕌",
  VV = "𝕍", WW = "𝕎", XX = "𝕏", YY = "𝕐", ZZ = "ℤ",
  compose = "∘",
  times = "×",
  ["in"] = "∈",
  subset = "⊂",
  supset = "⊃",
  union = "∪",
  sect = "∩",
  infinity = "∞",
  nabla = "∇",
  partial = "∂",
  forall = "∀",
  exists = "∃",
  equiv = "≡",
  approx = "≈",
  prop = "∝",
  perp = "⊥",
  parallel = "∥",
  emptyset = "∅",
  dots = "…",
  arrow = "→",
  star = "⋆",
  plus = "+",
  minus = "−",
  tilde = "~",
  hat = "^",
}

local function get_sym_map()
  if sym_map then return sym_map end
  sym_map = {}

  local ok, mv_syms = pcall(require, "markview.symbols")
  if ok and type(mv_syms.typst_entries) == "table" then
    for name, glyph in pairs(mv_syms.typst_entries) do
      if type(glyph) == "string" and glyph ~= "" and not SKIP[name] and #name >= 2 then
        sym_map[name] = glyph
      end
    end
  end

  for name, glyph in pairs(EXTRA_SYMS) do
    if not sym_map[name] then
      sym_map[name] = glyph
    end
  end

  return sym_map
end

---Conceal Typst `sym` identifiers inside a single line segment [col_start, col_end] (1-indexed inclusive).
local function conceal_segment(buf, row0, line, col_start, col_end, syms)
  local i = col_start
  while i <= col_end do
    local s, e, tok = line:find("([%a][%a%d_]*[%.%a%d_]*)", i)
    if not s or s > col_end then break end
    if e > col_end then e = col_end; tok = line:sub(s, e) end

    -- Trim trailing dot (e.g. end of sentence)
    while tok:sub(-1) == "." do
      tok = tok:sub(1, -2)
      e = e - 1
    end

    if #tok >= 2 then
      local lookup = tok:gsub("^sym%.", "")
      local glyph = syms[lookup]
      if glyph then
        pcall(vim.api.nvim_buf_set_extmark, buf, ns, row0, s - 1, {
          end_col = e,
          conceal = glyph,
          hl_group = "Special",
          priority = 200,
        })
      end
    end

    i = e + 1
  end
end

function M.refresh(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  if vim.bo[buf].filetype ~= "markdown" then return end

  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local syms = get_sym_map()
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

  local in_fence = false
  local fence_char = nil
  local in_display_math = false

  for idx, line in ipairs(lines) do
    local row0 = idx - 1

    -- Track fenced code blocks (``` / ~~~) and skip them completely.
    local f = line:match("^%s*([`~][`~][`~]+)")
    if f and not in_display_math then
      local ch = f:sub(1, 1)
      if not in_fence then
        in_fence = true
        fence_char = ch
      elseif ch == fence_char then
        in_fence = false
        fence_char = nil
      end
      goto continue
    end
    if in_fence then goto continue end

    -- Track multi-line $$ ... $$ blocks.
    if in_display_math then
      local close_pos = line:find("$$", 1, true)
      if close_pos then
        if close_pos > 1 then
          conceal_segment(buf, row0, line, 1, close_pos - 1, syms)
        end
        in_display_math = false
      else
        conceal_segment(buf, row0, line, 1, #line, syms)
      end
      goto continue
    end

    if line:match("^%s*%$%$%s*$") then
      in_display_math = true
      goto continue
    end

    -- Scan inline $...$ and single-line $$...$$ while skipping inline `code` spans.
    local pos = 1
    local len = #line
    while pos <= len do
      local ch = line:sub(pos, pos)
      if ch == "\\" then
        pos = pos + 2
      elseif ch == "`" then
        local ticks = line:match("^(`+)", pos)
        local close = line:find(ticks, pos + #ticks, true)
        if close then
          pos = close + #ticks
        else
          pos = pos + #ticks
        end
      elseif ch == "$" then
        local is_double = line:sub(pos + 1, pos + 1) == "$"
        local delim = is_double and "$$" or "$"
        local dlen = #delim
        local close = line:find(delim, pos + dlen, true)
        if close then
          local inner_start = pos + dlen
          local inner_end = close - 1
          if inner_end >= inner_start then
            conceal_segment(buf, row0, line, inner_start, inner_end, syms)
          end
          pos = close + dlen
        elseif is_double and line:sub(1, pos - 1):match("^%s*$") then
          -- Opening $$ with content on same line
          conceal_segment(buf, row0, line, pos + 2, len, syms)
          in_display_math = true
          break
        else
          pos = pos + dlen
        end
      else
        pos = pos + 1
      end
    end

    ::continue::
  end
end

function M.attach(buf)
  vim.wo.conceallevel = 2
  vim.wo.concealcursor = "nc"
  M.refresh(buf)
end

function M.setup()
  local grp = vim.api.nvim_create_augroup("TypstMarkdownSymbols", { clear = true })
  vim.api.nvim_create_autocmd({ "FileType", "BufEnter", "InsertLeave", "TextChanged" }, {
    group = grp,
    pattern = { "*.md", "markdown" },
    callback = function(ev)
      if vim.bo[ev.buf].filetype == "markdown" then
        M.attach(ev.buf)
      end
    end,
  })
end

return M
