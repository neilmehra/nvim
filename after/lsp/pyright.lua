return {
  before_init = function(_, config)
    local candidates = {}
    if vim.env.VIRTUAL_ENV then
      table.insert(candidates, vim.env.VIRTUAL_ENV .. "/bin/python")
    end
    local root = config.root_dir or vim.fn.getcwd()
    local found = vim.fs.find(".venv", { upward = true, path = root, type = "directory" })[1]
    if found then
      table.insert(candidates, found .. "/bin/python")
    end
    -- Compute-node fallback analysis venv (only used when present on disk)
    table.insert(candidates, "/home/user/neil/venvs/analysis/bin/python")
    for _, py in ipairs(candidates) do
      if vim.fn.executable(py) == 1 then
        config.settings = config.settings or {}
        config.settings.python = config.settings.python or {}
        config.settings.python.pythonPath = py
        break
      end
    end
  end,
  settings = {
    python = {
      analysis = {
        autoSearchPaths = true,
        useLibraryCodeForTypes = true,
        diagnosticMode = "openFilesOnly",
      },
    },
  },
}
