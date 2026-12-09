return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    lazy = false,
    build = ":TSUpdate",
    config = function()
      local parsers = {
        "bash", "cmake", "c", "cpp", "diff",
        "gitignore", "git_rebase", "gitcommit",
        "lua", "luadoc", "make", "html", "json",
        "python", "rust", "markdown", "markdown_inline",
        "ocaml", "ocaml_interface", "ocamllex", "menhir",
        "typst", "vim", "vimdoc",
      }

      -- Only install missing parsers instead of re-invoking install on every launch.
      local missing = {}
      for _, lang in ipairs(parsers) do
        if not pcall(vim.treesitter.language.inspect, lang) then
          table.insert(missing, lang)
        end
      end
      if #missing > 0 then
        require("nvim-treesitter").install(missing)
      end

      -- Neovim uses the ocaml filetype for these extensions too.
      local ocaml_parsers = { mli = "ocaml_interface", mll = "ocamllex", mly = "menhir" }
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(ev)
          local ft = vim.bo[ev.buf].filetype
          local lang = vim.treesitter.language.get_lang(ft)
          if ft == "ocaml" then
            local ext = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(ev.buf), ":e")
            lang = ocaml_parsers[ext] or lang
          end
          if not lang then return end
          local ok, added = pcall(vim.treesitter.language.add, lang)
          if not (ok and added) then return end
          pcall(vim.treesitter.start, ev.buf, lang)
          vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
        end,
      })
    end,
  },
}
