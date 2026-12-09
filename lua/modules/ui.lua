return {
  {
    "uZer/pywal16.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("pywal16")

      local p = {}
      for i = 0, 15 do
        p[i] = vim.g["color" .. i] or vim.g["terminal_color_" .. i] or "NONE"
      end
      p.bg = vim.g.background or p[0]
      p.fg = vim.g.foreground or p[7]
      local C = {
        bg = p.bg,
        fg = p.fg,
        dim = p[8],
        mute = p[5],
        accent = p[6],
        rose = p[4],
        deep = p[3],
        magenta = p[2],
        cream = p[7],
      }

      local hl = function(g, o)
        vim.api.nvim_set_hl(0, g, o)
      end

      hl("Normal", { fg = C.fg, bg = "NONE" })
      hl("NormalNC", { fg = C.fg, bg = "NONE" })
      hl("NormalFloat", { fg = C.fg, bg = "NONE" })
      hl("FloatBorder", { fg = C.mute, bg = "NONE" })
      hl("WinSeparator", { fg = C.mute, bg = "NONE" })
      hl("LineNr", { fg = C.mute })
      hl("CursorLine", { bg = "#0a0510" })
      hl("CursorLineNr", { fg = C.accent, bold = true })
      hl("Visual", { bg = "#4a1f3d" })
      hl("Search", { fg = C.bg, bg = C.accent })
      hl("CurSearch", { fg = C.bg, bg = C.rose, bold = true })
      hl("MatchParen", { fg = C.accent, bold = true, underline = true })

      hl("Comment", { fg = C.mute, italic = true })
      hl("String", { fg = C.cream })
      hl("Character", { fg = C.cream })
      hl("Number", { fg = C.rose })
      hl("Float", { fg = C.rose })
      hl("Boolean", { fg = C.deep, bold = true })
      hl("Constant", { fg = C.deep })
      hl("Identifier", { fg = C.fg })
      hl("Function", { fg = C.rose })
      hl("Keyword", { fg = C.accent, bold = true })
      hl("Statement", { fg = C.accent, bold = true })
      hl("Conditional", { fg = C.accent, bold = true })
      hl("Repeat", { fg = C.accent, bold = true })
      hl("Label", { fg = C.accent })
      hl("Operator", { fg = C.magenta })
      hl("Exception", { fg = C.accent, bold = true })
      hl("PreProc", { fg = C.deep })
      hl("Include", { fg = C.accent })
      hl("Define", { fg = C.accent })
      hl("Macro", { fg = C.deep })
      hl("Type", { fg = C.deep })
      hl("StorageClass", { fg = C.deep })
      hl("Structure", { fg = C.deep })
      hl("Typedef", { fg = C.deep })
      hl("Special", { fg = C.accent })
      hl("Delimiter", { fg = C.dim })
      hl("Todo", { fg = C.bg, bg = C.accent, bold = true })

      hl("@variable", { fg = C.fg })
      hl("@variable.parameter", { fg = C.cream })
      hl("@variable.member", { fg = C.rose })
      hl("@variable.builtin", { fg = C.deep })
      hl("@property", { fg = C.rose })
      hl("@function", { fg = C.rose })
      hl("@function.call", { fg = C.rose })
      hl("@function.method", { fg = C.rose })
      hl("@function.builtin", { fg = C.accent })
      hl("@function.macro", { fg = C.accent })
      hl("@constructor", { fg = C.deep })
      hl("@type", { fg = C.deep })
      hl("@type.builtin", { fg = C.deep })
      hl("@type.definition", { fg = C.deep, bold = true })
      hl("@keyword", { fg = C.accent, bold = true })
      hl("@keyword.return", { fg = C.accent, bold = true })
      hl("@keyword.function", { fg = C.accent, bold = true })
      hl("@keyword.operator", { fg = C.accent })
      hl("@keyword.import", { fg = C.accent })
      hl("@string", { fg = C.cream })
      hl("@string.escape", { fg = C.accent, bold = true })
      hl("@string.special", { fg = C.accent })
      hl("@number", { fg = C.rose })
      hl("@boolean", { fg = C.deep, bold = true })
      hl("@constant", { fg = C.deep })
      hl("@constant.builtin", { fg = C.deep, bold = true })
      hl("@operator", { fg = C.magenta })
      hl("@punctuation", { fg = C.dim })
      hl("@punctuation.bracket", { fg = C.dim })
      hl("@punctuation.delimiter", { fg = C.dim })
      hl("@comment", { fg = C.mute, italic = true })
      hl("@tag", { fg = C.accent })
      hl("@tag.attribute", { fg = C.rose })
      hl("@label", { fg = C.accent })

      hl("DiagnosticError", { fg = "#ff6b9d" })
      hl("DiagnosticWarn", { fg = C.accent })
      hl("DiagnosticInfo", { fg = C.rose })
      hl("DiagnosticHint", { fg = C.mute })
      hl("DiagnosticUnderlineError", { sp = "#ff6b9d", undercurl = true })
      hl("DiagnosticUnderlineWarn", { sp = C.accent, undercurl = true })

      hl("TelescopeBorder", { fg = C.mute, bg = "NONE" })
      hl("TelescopeNormal", { bg = "NONE" })
      hl("TelescopePromptBorder", { fg = C.accent, bg = "NONE" })
      hl("TelescopePromptNormal", { bg = "NONE" })
      hl("TelescopePromptPrefix", { fg = C.accent })
      hl("TelescopeSelection", { fg = C.fg, bg = "#1a0d20", bold = true })
      hl("TelescopeMatching", { fg = C.accent, bold = true })
      hl("TelescopeTitle", { fg = C.accent, bold = true })

      hl("GitSignsAdd", { fg = C.rose })
      hl("GitSignsChange", { fg = C.accent })
      hl("GitSignsDelete", { fg = "#ff6b9d" })

      hl("MiniIndentscopeSymbol", {})
      hl("MiniIndentscopeSymbolOff", {})
      hl("LspCodeLens", { link = "NonText" })
      hl("LspInlayHint", { link = "NonText" })
      for _, name in ipairs({
        "MiniIconsAzure",
        "MiniIconsBlue",
        "MiniIconsCyan",
        "MiniIconsGreen",
        "MiniIconsGrey",
        "MiniIconsOrange",
        "MiniIconsPurple",
        "MiniIconsRed",
        "MiniIconsYellow",
      }) do
        hl(name, {})
      end

      hl("BlinkCmpMenu", { fg = C.fg, bg = "NONE" })
      hl("BlinkCmpMenuBorder", { fg = C.mute, bg = "NONE" })
      hl("BlinkCmpMenuSelection", { fg = C.fg, bg = "#4a1f3d" })
      hl("BlinkCmpDoc", { fg = C.fg, bg = "NONE" })
      hl("BlinkCmpDocBorder", { fg = C.mute, bg = "NONE" })
      hl("BlinkCmpDocSeparator", { fg = C.mute, bg = "NONE" })
      hl("BlinkCmpSignatureHelp", { fg = C.fg, bg = "NONE" })
      hl("BlinkCmpSignatureHelpBorder", { fg = C.mute, bg = "NONE" })
      hl("BlinkCmpLabel", { fg = C.fg })
      hl("BlinkCmpLabelDeprecated", { fg = C.mute, strikethrough = true })
      hl("BlinkCmpLabelMatch", { fg = C.fg })
      hl("BlinkCmpKind", { fg = C.rose })
      hl("BlinkCmpSource", { fg = C.mute })
      hl("BlinkCmpGhostText", { fg = C.mute, italic = true })
      hl("BlinkCmpScrollBarThumb", { bg = C.deep })
      hl("BlinkCmpScrollBarGutter", { bg = "NONE" })
    end,
  },

  {
    "goolord/alpha-nvim",
    event = "VimEnter",
    opts = function(_, opts)
      opts.buttons = opts.buttons or {
        { sc = "f", txt = ">find file", cmd = "<cmd>Telescope find_files<cr>" },
        { sc = "r", txt = ">recent files", cmd = ":Telescope oldfiles <CR>" },
        { sc = "s", txt = ">scratchpad", cmd = "<cmd>e ~/neil/scratchpad<cr>" },
        { sc = "t", txt = ">live grep", cmd = "<cmd>Telescope live_grep<cr>" },
        { sc = "c", txt = ">config", cmd = "<cmd>e ~/.config/nvim/init.lua<cr>" },
        { sc = "q", txt = ">quit", cmd = "<cmd>qa<cr>" },
      }
      return opts
    end,
    config = function(_, opts)
      local alpha = require("alpha")
      local uv = vim.uv or vim.loop
      math.randomseed(uv.hrtime())
      local date = os.date("%m/%d/%y(%a)%X")

      local header = {
        type = "text",
        val = {},
        opts = { position = "center", hl = "AlphaAscii" },
      }

      local heading = {
        type = "text",
        val = ("  neilm %s "):format(date),
        opts = { position = "center", hl = "AlphaButtons" },
      }

      local function make_button(sc, txt, keybind)
        local sc_ = sc:gsub("%s", ""):gsub("SPC", "<leader>")
        local btn_opts = {
          position = "center",
          text = txt,
          shortcut = sc,
          cursor = 0,
          width = 44,
          align_shortcut = "right",
          hl_shortcut = "AlphaShortcuts",
          hl = "AlphaHeader",
        }
        if keybind then
          btn_opts.keymap = { "n", sc_, keybind, { noremap = true, silent = true, nowait = true } }
        end
        return {
          type = "button",
          val = txt,
          on_press = function()
            local key = vim.api.nvim_replace_termcodes(sc_, true, false, true)
            vim.api.nvim_feedkeys(key, "normal", false)
          end,
          opts = btn_opts,
        }
      end

      local items = {}
      for _, b in ipairs(opts.buttons or {}) do
        table.insert(items, make_button(b.sc, b.txt, b.cmd))
      end

      alpha.setup({
        layout = {
          { type = "padding", val = 1 },
          header,
          { type = "padding", val = 1 },
          heading,
          { type = "padding", val = 1 },
          { type = "group", val = items, opts = { spacing = 0 } },
        },
        opts = { margin = 44 },
      })
    end,
  },

  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    opts = function()
      local diff = {
        "diff",
        colored = false,
        symbols = { added = " ", modified = " ", removed = " " },
        cond = function()
          return vim.fn.winwidth(0) > 80
        end,
      }

      return {
        options = {
          theme = "pywal16-nvim",
          globalstatus = true,
          disabled_filetypes = { "alpha", "dashboard", "noice" },
          component_separators = "",
          section_separators = "",
          refresh = {
            statusline = 250,
            tabline = 1000,
            winbar = 1000,
            refresh_time = 64,
            events = {
              "WinEnter",
              "BufEnter",
              "BufWritePost",
              "SessionLoadPost",
              "FileChangedShellPost",
              "VimResized",
              "Filetype",
              "ModeChanged",
              "DiagnosticChanged",
            },
          },
        },
        sections = {
          lualine_a = {},
          lualine_b = { { "branch", icon = "" }, "diagnostics" },
          lualine_c = {},
          lualine_x = { diff },
          lualine_y = {},
          lualine_z = { { "%3l:%-2v", padding = { left = 1, right = 1 } } },
        },
        inactive_sections = {},
      }
    end,
  },

  {
    "b0o/incline.nvim",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    config = function()
      local devicons = require("nvim-web-devicons")
      local meta_cache = {}
      vim.api.nvim_create_autocmd({ "BufFilePost", "BufDelete", "BufWipeout" }, {
        callback = function(ev)
          meta_cache[ev.buf] = nil
        end,
      })

      require("incline").setup({
        window = {
          margin = { vertical = 0, horizontal = 1 },
          padding = 1,
          placement = { vertical = "top", horizontal = "right" },
          zindex = 30,
        },
        hide = { cursorline = true, focused_win = false },
        render = function(props)
          local bufname = vim.api.nvim_buf_get_name(props.buf)
          if bufname == "" then
            return { { "[No Name]", group = "Comment" } }
          end
          local cached = meta_cache[props.buf]
          if not cached or cached.bufname ~= bufname then
            local filename = vim.fn.fnamemodify(bufname, ":t")
            local parent = vim.fn.fnamemodify(bufname, ":h:t")
            local icon, icon_color = devicons.get_icon_color(filename, nil, { default = true })
            cached = {
              bufname = bufname,
              filename = filename,
              parent = parent,
              icon = icon,
              icon_color = icon_color,
            }
            meta_cache[props.buf] = cached
          end
          local modified = vim.bo[props.buf].modified
          local mod_indicator = modified and { "● ", group = "DiagnosticWarn" } or { "" }
          return {
            mod_indicator,
            { cached.icon .. " ", guifg = cached.icon_color },
            { cached.parent .. "/", group = "Comment" },
            { cached.filename, gui = modified and "bold,italic" or "bold" },
          }
        end,
      })
    end,
  },

  {
    "folke/noice.nvim",
    event = "VeryLazy",
    dependencies = {
      "MunifTanjim/nui.nvim",
      "rcarriga/nvim-notify",
    },
    opts = {
      lsp = {
        override = {
          ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
          ["vim.lsp.util.stylize_markdown"] = true,
        },
        progress = { enabled = true },
        hover = { enabled = true, silent = true },
        signature = { enabled = true },
      },
      cmdline = {
        view = "cmdline_popup",
        format = {
          cmdline = { icon = "" },
          search_down = { icon = " " },
          search_up = { icon = " " },
          filter = { icon = " " },
          lua = { icon = " " },
          help = { icon = "󰋖 " },
        },
      },
      messages = {
        view = "notify",
        view_error = "notify",
        view_warn = "notify",
      },
      popupmenu = { backend = "nui" },
      presets = {
        bottom_search = false,
        command_palette = true,
        long_message_to_split = true,
        lsp_doc_border = true,
        inc_rename = false,
      },
      routes = {
        { filter = { event = "msg_show", kind = "", find = "written" }, opts = { skip = true } },
        { filter = { event = "msg_show", kind = "search_count" }, opts = { skip = true } },
      },
    },
  },

  {
    "rcarriga/nvim-notify",
    opts = {
      timeout = 2500,
      max_height = function()
        return math.floor(vim.o.lines * 0.5)
      end,
      max_width = function()
        return math.floor(vim.o.columns * 0.4)
      end,
      stages = "static",
      render = "compact",
      background_colour = "#080510",
      fps = 30,
      top_down = false,
    },
  },

  {
    "stevearc/dressing.nvim",
    init = function()
      vim.ui.select = function(...)
        require("lazy").load({ plugins = { "dressing.nvim" } })
        return vim.ui.select(...)
      end
      vim.ui.input = function(...)
        require("lazy").load({ plugins = { "dressing.nvim" } })
        return vim.ui.input(...)
      end
    end,
    opts = {
      input = {
        enabled = true,
        default_prompt = "› ",
        border = "rounded",
        relative = "editor",
        prefer_width = 60,
        win_options = { winblend = 0, winhighlight = "Normal:Normal,FloatBorder:FloatBorder" },
      },
      select = {
        enabled = true,
        backend = { "telescope", "builtin" },
        builtin = {
          border = "rounded",
          relative = "editor",
          win_options = { winblend = 0 },
        },
      },
    },
  },

  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
  },
}
