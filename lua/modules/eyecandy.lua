return {
  {
    "echasnovski/mini.indentscope",
    version = false,
    event = { "BufReadPre", "BufNewFile" },
    opts = function()
      return {
        symbol = "│",
        draw = {
          delay = 80,
          animation = require("mini.indentscope").gen_animation.cubic({ duration = 60, unit = "total" }),
        },
        options = { try_as_border = true },
      }
    end,
    init = function()
      vim.api.nvim_create_autocmd("FileType", {
        pattern = {
          "alpha", "oil", "Telescope", "TelescopePrompt", "TelescopeResults",
          "lazy", "mason", "help", "checkhealth", "neo-tree",
          "noice", "notify", "dashboard", "DiffviewFiles",
        },
        callback = function()
          vim.b.miniindentscope_disable = true
        end,
      })
    end,
  },

  {
    "RRethy/vim-illuminate",
    event = { "BufReadPost", "BufNewFile" },
    config = function()
      require("illuminate").configure({
        providers = { "lsp", "regex" },
        delay = 120,
        filetypes_denylist = {
          "alpha", "NvimTree", "oil", "lazy", "mason",
          "TelescopePrompt", "TelescopeResults",
          "help", "qf", "checkhealth", "DiffviewFiles",
        },
        under_cursor = true,
        large_file_cutoff = 2000,
        large_file_overrides = { providers = { "lsp" } },
      })
    end,
  },

  {
    "karb94/neoscroll.nvim",
    keys = { "<C-u>", "<C-d>", "<C-b>", "<C-f>", "<C-y>", "<C-e>", "zt", "zz", "zb" },
    opts = {
      mappings = { "<C-u>", "<C-d>", "<C-b>", "<C-f>", "<C-y>", "<C-e>", "zt", "zz", "zb" },
      hide_cursor = true,
      stop_eof = true,
      respect_scrolloff = false,
      cursor_scrolls_alone = true,
      duration_multiplier = 0.35,
      performance_mode = true,
      easing = "sine",
    },
  },

  {
    "sphamba/smear-cursor.nvim",
    event = "VeryLazy",
    cond = function()
      return vim.env.KITTY_WINDOW_ID == nil
    end,
    opts = {
      stiffness = 0.8,
      trailing_stiffness = 0.6,
      distance_stop_animating = 0.4,
      time_interval = 12,
      smear_insert_mode = false,
      smear_between_buffers = false,
      smear_between_neighbor_lines = false,
      min_horizontal_distance_smear = 5,
      min_vertical_distance_smear = 3,
      legacy_computing_symbols_support = true,
      cursor_color = "none",
    },
  },

  {
    "folke/zen-mode.nvim",
    cmd = "ZenMode",
    keys = {
      { "<leader>z", "<cmd>ZenMode<cr>", desc = "Zen Mode" },
    },
    opts = {
      window = {
        backdrop = 0.95,
        width = 92,
        height = 1,
        options = {
          number = false,
          relativenumber = false,
          cursorline = false,
          signcolumn = "no",
        },
      },
      plugins = {
        gitsigns = { enabled = false },
        tmux = { enabled = false },
        twilight = { enabled = true },
        kitty = { enabled = false, font = "+2" },
      },
    },
  },

  {
    "folke/twilight.nvim",
    cmd = { "Twilight", "TwilightEnable", "TwilightDisable" },
    opts = {
      dimming = { alpha = 0.30, inactive = false },
      context = 12,
      treesitter = true,
      expand = { "function", "method", "table", "if_statement" },
    },
  },

  {
    "dstein64/vim-startuptime",
    cmd = "StartupTime",
    init = function()
      vim.g.startuptime_tries = 10
    end,
  },
}
