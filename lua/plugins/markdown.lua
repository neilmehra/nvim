return {
  {
    "OXY2DEV/markview.nvim",
    ft = { "markdown", "typst", "vimwiki" },
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    opts = {
      -- Disable LaTeX formatting in Markdown completely; Typst `sym` symbols are
      -- rendered by lua/typst_symbols.lua (without shorthands).
      latex = { enable = false },
      typst = {
        enable = true,
        symbols = { enable = true },
      },
      preview = {
        filetypes = { "markdown", "md", "typst", "vimwiki" },
        ignore_buftypes = { "nofile", "terminal" },
        modes = { "n", "no", "c" },
        hybrid_modes = { "i" },
        callbacks = {
          on_enable = function(_, win)
            vim.wo[win].conceallevel = 2
            vim.wo[win].concealcursor = "nc"
          end,
        },
      },
    },
    config = function(_, opts)
      require("markview").setup(opts)
      require("typst_symbols").setup()
      -- Refresh immediately if already in a markdown buffer
      if vim.bo.filetype == "markdown" then
        require("typst_symbols").attach(0)
      end
    end,
  },

  {
    "selimacerbas/markdown-preview.nvim",
    cmd = { "MarkdownPreview", "MarkdownPreviewStop" },
    dependencies = { "selimacerbas/live-server.nvim" },
    config = function()
      require("markdown_preview").setup {
        port = 8421,
        open_browser = true,
        debounce_ms = 300,
      }
    end,
  },
}
