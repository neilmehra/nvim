return {
  modules = {
    core = true,
    lsp = true,
    git = true,
    ui = true,
    eyecandy = true,
    writing = true,
    notebook = true,
    kb = vim.fn.isdirectory(vim.fn.expand("~/kb")) == 1,
    cp = true,
  },
  projects = {
    dgcore = {
      trusted = true,
      enable = { "review", "lsp", "telescope", "alpha" },
      opts = {
        review = {
          reviewer = "neil",
        },
      },
    },
  },
}
