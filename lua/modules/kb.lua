local kb_root = vim.fn.expand("~/kb")
local kb_plugin_dir = vim.fn.stdpath("config") .. "/lua/kb"

if vim.fn.isdirectory(kb_root) ~= 1 or not vim.uv.fs_stat(kb_plugin_dir) then
  return {}
end

vim.filetype.add { extension = { ttl = "turtle" } }

return {
  {
    dir = kb_plugin_dir,
    name = "kb",
    event = "VeryLazy",
    config = function()
      require("kb.setup")
    end,
  },
  {
    "goolord/alpha-nvim",
    optional = true,
    opts = function(_, opts)
      opts.buttons = opts.buttons or {}
      local pos = math.max(1, #opts.buttons)
      table.insert(opts.buttons, pos, {
        sc = "k",
        txt = ">kb",
        cmd = "<cmd>cd ~/kb | edit ~/kb/inbox.md<cr>",
      })
      return opts
    end,
  },
}
