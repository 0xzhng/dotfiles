-- Options are automatically loaded before lazy.nvim startup
-- Add any additional options here
--
vim.g.root_spec = { "cwd" }
vim.g.python3_host_prog = vim.fn.expand("~/.local/share/nvim-venv/bin/python")
-- Keep notebook conversion and kernels on the same Python environment as Molten.
vim.env.PATH = vim.fn.fnamemodify(vim.g.python3_host_prog, ":h") .. ":" .. vim.env.PATH
