local keymap = vim.keymap.set
local opts = { silent = true }

keymap({ "n", "v" }, "<Space>", "<Nop>", opts)

keymap("n", "<C-Up>", ":resize -2<CR>", opts)
keymap("n", "<C-Down>", ":resize +2<CR>", opts)
keymap("n", "<C-Left>", ":vertical resize -2<CR>", opts)
keymap("n", "<C-Right>", ":vertical resize +2<CR>", opts)

keymap("n", "<S-l>", ":bnext<CR>", opts)
keymap("n", "<S-h>", ":bprevious<CR>", opts)

keymap("n", "<leader>h", "<cmd>nohlsearch<CR>", opts)

local function delete_buffer()
  local current = vim.api.nvim_get_current_buf()
  local alt = vim.fn.bufnr("#")
  if vim.api.nvim_buf_is_valid(alt) and vim.api.nvim_buf_is_loaded(alt) then
    vim.cmd("buffer " .. alt)
  else
    vim.cmd("bnext")
  end
  vim.cmd("bdelete " .. current)
end
keymap("n", "<S-q>", delete_buffer, opts)

keymap("v", "p", '"_dP', opts)
keymap("v", "<", "<gv", opts)
keymap("v", ">", ">gv", opts)

keymap("n", "<leader>/", "gcc", { remap = true, silent = true, desc = "Toggle comment (line)" })
keymap("x", "<leader>/", "gc", { remap = true, silent = true, desc = "Toggle comment (selection)" })
