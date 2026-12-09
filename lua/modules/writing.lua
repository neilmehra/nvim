local is_mac = vim.fn.has "mac" == 1
local tex_grp = vim.api.nvim_create_augroup("LaTeXCompile", { clear = true })

vim.api.nvim_create_autocmd("BufWritePost", {
  group = tex_grp,
  pattern = "*.tex",
  callback = function()
    local file = vim.fn.expand "%:p"
    local dir = vim.fn.fnamemodify(file, ":h")
    local filename = vim.fn.fnamemodify(file, ":t")
    local cmd
    if vim.fn.executable "tectonic" == 1 and (is_mac or vim.fn.executable "pdflatex" == 0) then
      cmd = { "tectonic", "--chatter", "minimal", filename }
    elseif vim.fn.executable "pdflatex" == 1 then
      cmd = { "pdflatex", "-interaction=nonstopmode", filename }
    else
      vim.notify("LaTeX: no tectonic or pdflatex on PATH", vim.log.levels.WARN)
      return
    end
    vim.fn.jobstart(cmd, {
      cwd = dir,
      on_exit = function(_, exit_code)
        vim.schedule(function()
          if exit_code == 0 then
            vim.notify("LaTeX: Compilation succeeded!", vim.log.levels.INFO)
          else
            vim.notify("LaTeX: Compilation failed!", vim.log.levels.ERROR)
          end
        end)
      end,
    })
  end,
})

return {
  {
    "OXY2DEV/markview.nvim",
    ft = { "markdown", "typst", "vimwiki" },
    dependencies = {
      "nvim-tree/nvim-web-devicons",
    },
    opts = {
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
      if vim.bo.filetype == "markdown" then
        require("typst_symbols").attach(0)
      end
    end,
  },

  {
    "selimacerbas/markdown-preview.nvim",
    cmd = { "MarkdownPreview", "MarkdownPreviewRefresh", "MarkdownPreviewStop" },
    dependencies = { "selimacerbas/live-server.nvim" },
    config = function()
      require("markdown_preview").setup {
        port = 8421,
        open_browser = true,
        debounce_ms = 300,
      }
    end,
  },

  {
    "HakonHarnes/img-clip.nvim",
    cmd = "PasteImage",
    keys = {
      { "<leader>p", "<cmd>PasteImage<cr>", desc = "Paste clipboard image" },
    },
    opts = {
      default = {
        dir_path = "assets",
        relative_to_current_file = true,
        file_name = "%Y%m%d-%H%M%S",
        prompt_for_file_name = false,
      },
    },
  },
}
