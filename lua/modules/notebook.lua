return {
  {
    "goerz/jupytext.nvim",
    ft = { "ipynb" },
    event = { "BufReadCmd *.ipynb", "BufNewFile *.ipynb" },
    opts = {
      jupytext = vim.fn.executable("jupytext") == 1 and "jupytext" or (vim.fn.stdpath("data") .. "/venv/bin/jupytext"),
      format = "py:percent",
      async_write = false,
      filetype = function(path, format, metadata)
        if format:match("^py") then
          return "python"
        end
        return require("jupytext").get_filetype(path, format, metadata)
      end,
    },
    config = function(_, opts)
      require("jupytext").setup(opts)
      local nb = require("ext.notebook")
      local grp = vim.api.nvim_create_augroup("NotebookMolten", { clear = true })
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufEnter" }, {
        group = grp,
        pattern = "*.ipynb",
        callback = function(e)
          nb.init_notebook(e.buf, vim.api.nvim_buf_get_name(e.buf))
        end,
      })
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
    lazy = true,
    build = false,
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
      window_overlap_clear_enabled = true,
      window_overlap_clear_ft_ignore = { "cmp_menu", "cmp_docs", "noice", "notify", "" },
      tmux_show_only_in_active_window = true,
      hijack_file_patterns = {},
    },
  },

  {
    "benlubas/molten-nvim",
    version = "^1.0.0",
    ft = { "python" },
    build = ":UpdateRemotePlugins",
    init = function()
      vim.g.molten_auto_open_output = false
      vim.g.molten_virt_text_output = true
      vim.g.molten_virt_text_max_lines = 30
      vim.g.molten_output_win_max_height = 30
      vim.g.molten_wrap_output = true
      vim.g.molten_use_border_highlights = true
      vim.g.molten_tick_rate = 200
    end,
    config = function()
      require("ext.notebook").setup_molten()
    end,
  },
}
