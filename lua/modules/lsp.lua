local SERVERS = { "clangd", "pyright", "bashls", "jsonls", "lua_ls" }

local local_bin = vim.fn.expand "~/.local/bin"
if not vim.env.PATH:find(local_bin, 1, true) then
  vim.env.PATH = local_bin .. ":" .. vim.env.PATH
end

local mason_bin = vim.fn.stdpath("data") .. "/mason/bin"
if not vim.env.PATH:find(mason_bin, 1, true) then
  vim.env.PATH = vim.env.PATH .. ":" .. mason_bin
end

local function project_bin(name, bufname)
  local dir = (bufname and bufname ~= "") and vim.fs.dirname(bufname) or vim.fn.getcwd()
  if vim.env.VIRTUAL_ENV then
    local py_bin = vim.env.VIRTUAL_ENV .. "/bin/" .. name
    if vim.fn.executable(py_bin) == 1 then
      return py_bin
    end
  end
  local venv = vim.fs.find(".venv", { upward = true, path = dir, type = "directory" })[1]
  if venv then
    local py_bin = venv .. "/bin/" .. name
    if vim.fn.executable(py_bin) == 1 then
      return py_bin
    end
  end
  local sys = vim.fn.exepath(name)
  return sys ~= "" and sys or nil
end

local function ruff_root(bufname)
  local dir = (bufname and bufname ~= "") and vim.fs.dirname(bufname) or vim.fn.getcwd()
  local cfg = vim.fs.find({ "ruff.toml", ".ruff.toml" }, { upward = true, path = dir })[1]
  if cfg then
    return vim.fs.dirname(cfg)
  end
  for _, pyproj in ipairs(vim.fs.find("pyproject.toml", { upward = true, path = dir, limit = math.huge })) do
    local ok, lines = pcall(vim.fn.readfile, pyproj)
    if ok then
      for _, line in ipairs(lines) do
        if line:match "^%[tool%.ruff" then
          return vim.fs.dirname(pyproj)
        end
      end
    end
  end
  return nil
end

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "saghen/blink.cmp",
    },
    opts = {
      servers = SERVERS,
    },
    config = function(_, opts)
      local capabilities = require("blink.cmp").get_lsp_capabilities()

      vim.lsp.config("*", {
        capabilities = capabilities,
      })

      vim.diagnostic.config {
        severity_sort = true,
        underline = { severity = { min = vim.diagnostic.severity.WARN } },
        virtual_text = false,
        virtual_lines = { current_line = true },
        float = {
          border = "rounded",
          source = true,
          header = "",
          prefix = "",
        },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "●",
            [vim.diagnostic.severity.WARN] = "●",
            [vim.diagnostic.severity.INFO] = "●",
            [vim.diagnostic.severity.HINT] = "●",
          },
        },
      }

      local grp = vim.api.nvim_create_augroup("NeilLspKeymaps", { clear = true })
      vim.api.nvim_create_autocmd("LspAttach", {
        group = grp,
        callback = function(args)
          require("lsp.keymaps").attach(args.buf)
        end,
      })

      local rust = vim.g.rustaceanvim
      if type(rust) ~= "table" then
        rust = {}
      end
      rust.server = rust.server or {}
      rust.server.capabilities = capabilities
      vim.g.rustaceanvim = rust

      vim.lsp.config("clangd", {
        on_attach = function(client, _bufnr)
          client.server_capabilities.documentFormattingProvider = false
          client.server_capabilities.documentRangeFormattingProvider = false
        end,
      })

      if type(opts.server_configs) == "table" then
        for name, cfg in pairs(opts.server_configs) do
          vim.lsp.config(name, cfg)
        end
      end

      vim.lsp.enable(opts.servers or SERVERS)
      if vim.fn.executable("ocamllsp") == 1 then
        vim.lsp.enable("ocamllsp")
      end
    end,
  },

  {
    "williamboman/mason.nvim",
    cmd = { "Mason", "MasonInstall", "MasonUpdate", "MasonUninstall", "MasonUninstallAll", "MasonLog" },
    opts = {
      PATH = "append",
      ui = {
        icons = {
          package_installed = "",
          package_pending = "",
          package_uninstalled = "",
        },
      },
    },
    config = function(_, opts)
      require("mason").setup(opts)
      pcall(require, "mason-lspconfig")
    end,
  },

  {
    "williamboman/mason-lspconfig.nvim",
    cmd = { "LspInstall", "LspUninstall" },
    dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      ensure_installed = SERVERS,
      automatic_enable = { exclude = { "ocamllsp" } },
    },
    config = function(_, opts)
      require("mason-lspconfig").setup(opts)
    end,
  },

  {
    "stevearc/conform.nvim",
    cmd = { "ConformInfo" },
    keys = {
      {
        "<leader>lf",
        function()
          require("conform").format({ async = true, lsp_format = "fallback" })
        end,
        mode = { "n", "v" },
        desc = "Format: buffer",
      },
    },
    opts = function()
      return {
        default_format_opts = {
          lsp_format = "fallback",
        },
        formatters_by_ft = {
          lua = { "stylua" },
          python = function(bufnr)
            local bufname = vim.api.nvim_buf_get_name(bufnr)
            if ruff_root(bufname) ~= nil and project_bin("ruff", bufname) ~= nil then
              return { "ruff_format" }
            end
            return { "black" }
          end,
          c = { "clang-format" },
          cpp = { "clang-format" },
          cuda = { "clang-format" },
          objc = { "clang-format" },
          objcpp = { "clang-format" },
          rust = { "rustfmt", lsp_format = "fallback" },
        },
        formatters = {
          ruff_format = {
            command = function(_, ctx)
              return project_bin("ruff", ctx.filename) or "ruff"
            end,
            cwd = function(_, ctx)
              return ruff_root(ctx.filename) or ctx.dirname
            end,
          },
          black = {
            command = function(_, ctx)
              return project_bin("black", ctx.filename) or "black"
            end,
          },
          ["clang-format"] = {
            command = function(_, ctx)
              return project_bin("clang-format", ctx.filename) or "clang-format"
            end,
          },
        },
      }
    end,
  },

  {
    "mrcjkb/rustaceanvim",
    version = "^5",
    ft = { "rust" },
  },

  {
    "tarides/ocaml.nvim",
    ft = { "ocaml", "ocamlinterface" },
    opts = {
      keymaps = {
        type_enclosing = "<leader>ot",
        type_enclosing_grow = "<Up>",
        type_enclosing_shrink = "<Down>",
        switch_ml_mli = "<leader>os",
        infer = "<leader>oi",
        jump_next_hole = "<leader>on",
        jump_prev_hole = "<leader>op",
        construct = "<leader>oc",
      },
    },
  },

  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    opts_extend = { "sources.default" },
    opts = {
      enabled = function()
        if vim.bo.buftype == "prompt" then
          return false
        end
        local ok, node = pcall(vim.treesitter.get_node)
        if ok and node and vim.tbl_contains({ "comment", "line_comment", "block_comment" }, node:type()) then
          return false
        end
        return true
      end,
      snippets = { preset = "luasnip" },
      fuzzy = { implementation = "prefer_rust_with_warning" },
      keymap = {
        preset = "none",
        ["<C-k>"] = { "select_prev", "fallback" },
        ["<C-j>"] = { "select_next", "fallback" },
        ["<C-n>"] = { "select_next", "fallback_to_mappings" },
        ["<C-p>"] = { "select_prev", "fallback_to_mappings" },
        ["<Down>"] = { "select_next", "fallback" },
        ["<Up>"] = { "select_prev", "fallback" },
        ["<C-b>"] = { "scroll_documentation_up", "fallback" },
        ["<C-f>"] = { "scroll_documentation_down", "fallback" },
        ["<C-Space>"] = { "show", "show_documentation", "hide_documentation" },
        ["<C-e>"] = { "hide", "fallback" },
        ["<CR>"] = { "select_and_accept", "fallback" },
        ["<Tab>"] = {
          "select_next",
          "snippet_forward",
          function(cmp)
            if vim.api.nvim_get_mode().mode ~= "i" then
              return
            end
            local line, col = unpack(vim.api.nvim_win_get_cursor(0))
            if col > 0 then
              local text = vim.api.nvim_buf_get_lines(0, line - 1, line, true)[1]
              if text and text:sub(col, col):match("%s") == nil then
                return cmp.show()
              end
            end
          end,
          "fallback",
        },
        ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      },
      cmdline = {
        enabled = true,
        sources = function()
          local t = vim.fn.getcmdtype()
          if t == "/" or t == "?" then
            return { "buffer" }
          end
          if t == ":" or t == "@" then
            return { "cmdline", "path" }
          end
          return {}
        end,
        keymap = {
          preset = "cmdline",
          ["<C-j>"] = { "select_next", "fallback" },
          ["<C-k>"] = { "select_prev", "fallback" },
          ["<C-e>"] = { "hide", "fallback" },
        },
        completion = {
          list = {
            selection = {
              preselect = false,
              auto_insert = true,
            },
          },
          menu = {
            auto_show = function()
              local t = vim.fn.getcmdtype()
              if t == ":" then
                return vim.fn.getcmdline() ~= ""
              end
              if t == "/" or t == "?" then
                return vim.bo.filetype ~= "alpha" and vim.fn.getcmdline() ~= ""
              end
              return false
            end,
          },
          ghost_text = { enabled = false },
        },
      },
      completion = {
        accept = { auto_brackets = { enabled = true } },
        list = {
          selection = {
            preselect = false,
            auto_insert = false,
          },
        },
        ghost_text = { enabled = true },
        menu = {
          border = "none",
          scrollbar = true,
          cmdline_position = function()
            if vim.g.ui_cmdline_pos ~= nil then
              local pos = vim.g.ui_cmdline_pos
              return { pos[1] - 1, math.max(pos[2] - 1, 0) }
            end
            local height = (vim.o.cmdheight == 0) and 1 or vim.o.cmdheight
            return { vim.o.lines - height, 0 }
          end,
          winhighlight = "Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None",
          draw = {
            align_to = "none",
            padding = 1,
            gap = 1,
            columns = {
              { "kind_icon" },
              { "label" },
              { "source_name" },
            },
            components = {
              kind_icon = {
                text = function(ctx)
                  if ctx.source_name == "Cmdline" then
                    return " "
                  end
                  return ctx.kind_icon .. " "
                end,
              },
              label = {
                width = { min = 18, max = 60 },
              },
              source_name = {
                text = function(ctx)
                  local map = {
                    LSP = "LSP",
                    Path = "Path",
                    Snippets = "Snip",
                    Buffer = "Buf",
                    Cmdline = "Cmd",
                  }
                  return map[ctx.source_name] or ctx.source_name
                end,
              },
            },
          },
        },
        documentation = {
          auto_show = true,
          auto_show_delay_ms = 200,
          window = {
            border = "none",
            scrollbar = false,
            winhighlight = "Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder,Search:None",
          },
        },
      },
      appearance = {
        nerd_font_variant = "mono",
        kind_icons = {
          Array = "",
          Boolean = "",
          Class = "",
          Color = "",
          Constant = "",
          Constructor = "",
          Enum = "",
          EnumMember = "",
          Event = "",
          Field = "",
          File = "",
          Folder = "",
          Function = "",
          Interface = "",
          Key = "",
          Keyword = "",
          Method = "",
          Module = "",
          Namespace = "",
          Null = "",
          Number = "",
          Object = "",
          Operator = "",
          Package = "",
          Property = "",
          Reference = "",
          Snippet = "",
          String = "",
          Struct = "",
          Text = "",
          TypeParameter = "",
          Unit = "",
          Value = "",
          Variable = "",
        },
      },
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
      },
    },
  },

  {
    "L3MON4D3/LuaSnip",
    event = "InsertEnter",
    dependencies = { "rafamadriz/friendly-snippets" },
    opts = function()
      local types = require "luasnip.util.types"
      return {
        history = true,
        update_events = "TextChanged,TextChangedI",
        delete_check_events = "TextChanged",
        ext_opts = {
          [types.choiceNode] = {
            active = { virt_text = { { "choice", "Comment" } } },
          },
        },
        enable_autosnippets = true,
        store_selection_keys = "<Tab>",
        ft_func = function()
          return vim.split(vim.bo.filetype, ".", true)
        end,
      }
    end,
    config = function(_, opts)
      local ls = require "luasnip"
      ls.config.set_config(opts)
      require("luasnip.loaders.from_vscode").lazy_load()

      local manifest = vim.g.nvim_manifest
      if manifest and manifest.modules and manifest.modules.kb then
        local ok, kb = pcall(require, "kb")
        if ok and kb.enabled then
          require "kb.snippets.turtle"
          require "kb.snippets.markdown"
        end
      end

      vim.keymap.set({ "i", "s" }, "<C-l>", function()
        if ls.choice_active() then
          ls.change_choice(1)
        end
      end, { silent = true, desc = "LuaSnip next choice" })
      vim.keymap.set({ "i", "s" }, "<C-h>", function()
        if ls.choice_active() then
          ls.change_choice(-1)
        end
      end, { silent = true, desc = "LuaSnip prev choice" })

      ls.filetype_extend("turtle", { "ttl" })
    end,
  },
}
