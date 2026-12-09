local SERVERS = { "clangd", "pyright", "bashls", "jsonls", "lua_ls" }
local TOOLS = { "stylua", "black", "clang-format" }

local local_bin = vim.fn.expand "~/.local/bin"
if not vim.env.PATH:find(local_bin, 1, true) then
  vim.env.PATH = local_bin .. ":" .. vim.env.PATH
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
      "hrsh7th/cmp-nvim-lsp",
      "williamboman/mason.nvim",
    },
    opts = {
      servers = SERVERS,
    },
    config = function(_, opts)
      local capabilities = require("cmp_nvim_lsp").default_capabilities()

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
    end,
  },

  {
    "williamboman/mason.nvim",
    cmd = "Mason",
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
    end,
  },

  {
    "williamboman/mason-lspconfig.nvim",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "williamboman/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      ensure_installed = SERVERS,
      automatic_enable = false,
    },
    config = function(_, opts)
      require("mason-lspconfig").setup(opts)
    end,
  },

  {
    "nvimtools/none-ls.nvim",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = { "nvim-lua/plenary.nvim", "williamboman/mason.nvim" },
    config = function()
      local nls = require "null-ls"
      local h = require "null-ls.helpers"
      local methods = require "null-ls.methods"

      local ruff_format = h.make_builtin {
        name = "ruff_format",
        method = methods.internal.FORMATTING,
        filetypes = { "python" },
        generator_opts = {
          command = "ruff",
          args = { "format", "--stdin-filename", "$FILENAME", "-" },
          to_stdin = true,
          runtime_condition = function(params)
            return ruff_root(params.bufname) ~= nil and project_bin("ruff", params.bufname) ~= nil
          end,
          dynamic_command = function(params, done)
            done(project_bin("ruff", params.bufname))
          end,
          cwd = function(params)
            return ruff_root(params.bufname) or params.root
          end,
        },
        factory = h.formatter_factory,
      }

      nls.setup {
        debug = false,
        sources = {
          nls.builtins.formatting.stylua,
          ruff_format,
          nls.builtins.formatting.black.with {
            runtime_condition = function(params)
              return not (ruff_root(params.bufname) ~= nil and project_bin("ruff", params.bufname) ~= nil)
            end,
          },
          nls.builtins.formatting.clang_format.with {
            dynamic_command = function(params, done)
              done(project_bin("clang-format", params.bufname))
            end,
          },
        },
      }
    end,
  },

  {
    "jay-babu/mason-null-ls.nvim",
    event = "VeryLazy",
    dependencies = { "williamboman/mason.nvim", "nvimtools/none-ls.nvim" },
    opts = {
      ensure_installed = TOOLS,
      automatic_installation = true,
    },
    config = function(_, opts)
      require("mason-null-ls").setup(opts)
    end,
  },

  {
    "mrcjkb/rustaceanvim",
    version = "^5",
    ft = { "rust" },
  },

  {
    "hrsh7th/nvim-cmp",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
      "hrsh7th/cmp-cmdline",
      "hrsh7th/cmp-nvim-lua",
      "saadparwaiz1/cmp_luasnip",
      "L3MON4D3/LuaSnip",
    },
    config = function()
      local cmp = require("cmp")
      local luasnip = require("luasnip")

      local kind_icons = {
        Array = " ", Boolean = " ", Class = " ", Color = " ", Constant = " ",
        Constructor = " ", Enum = " ", EnumMember = " ", Event = " ", Field = " ",
        File = " ", Folder = " ", Function = " ", Interface = " ", Key = " ",
        Keyword = " ", Method = " ", Module = " ", Namespace = " ", Null = " ",
        Number = " ", Object = " ", Operator = " ", Package = " ", Property = " ",
        Reference = " ", Snippet = " ", String = " ", Struct = " ", Text = " ",
        TypeParameter = " ", Unit = " ", Value = " ", Variable = " ",
      }

      local function has_words_before()
        local line, col = unpack(vim.api.nvim_win_get_cursor(0))
        if col == 0 then
          return false
        end
        local text = vim.api.nvim_buf_get_lines(0, line - 1, line, true)[1]
        return text:sub(col, col):match("%s") == nil
      end

      cmp.setup({
        snippet = {
          expand = function(args)
            luasnip.lsp_expand(args.body)
          end,
        },
        mapping = cmp.mapping.preset.insert({
          ["<C-k>"] = cmp.mapping.select_prev_item(),
          ["<C-j>"] = cmp.mapping.select_next_item(),
          ["<C-b>"] = cmp.mapping.scroll_docs(-1),
          ["<C-f>"] = cmp.mapping.scroll_docs(1),
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<C-e>"] = cmp.mapping.abort(),
          ["<CR>"] = cmp.mapping.confirm({ select = true }),
          ["<Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_next_item()
            elseif luasnip.expand_or_jumpable() then
              luasnip.expand_or_jump()
            elseif has_words_before() then
              cmp.complete()
            else
              fallback()
            end
          end, { "i", "s" }),
          ["<S-Tab>"] = cmp.mapping(function(fallback)
            if cmp.visible() then
              cmp.select_prev_item()
            elseif luasnip.jumpable(-1) then
              luasnip.jump(-1)
            else
              fallback()
            end
          end, { "i", "s" }),
        }),
        formatting = {
          fields = { "kind", "abbr", "menu" },
          format = function(entry, item)
            item.kind = kind_icons[item.kind] or item.kind
            item.menu = ({
              nvim_lsp = "LSP",
              nvim_lua = "Lua",
              luasnip = "Snip",
              buffer = "Buf",
              path = "Path",
              cmdline = "Cmd",
            })[entry.source.name]
            return item
          end,
        },
        sources = {
          { name = "nvim_lsp" },
          { name = "nvim_lua" },
          { name = "luasnip" },
          { name = "buffer" },
          { name = "path" },
        },
        window = {
          completion = cmp.config.window.bordered(),
          documentation = cmp.config.window.bordered(),
        },
        experimental = { ghost_text = true },
        enabled = function()
          if vim.bo.buftype == "prompt" then
            return false
          end
          local ok, context = pcall(require, "cmp.config.context")
          if not ok then
            return true
          end
          if vim.api.nvim_get_mode().mode == "c" then
            return true
          end
          return not context.in_treesitter_capture("comment")
            and not context.in_syntax_group("Comment")
        end,
      })

      cmp.setup.cmdline("/", {
        mapping = cmp.mapping.preset.cmdline(),
        sources = { { name = "buffer" } },
      })

      cmp.setup.cmdline(":", {
        mapping = cmp.mapping.preset.cmdline(),
        sources = cmp.config.sources(
          { { name = "path" } },
          { { name = "cmdline", option = { ignore_cmds = { "Man", "!" } } } }
        ),
      })
    end,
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
