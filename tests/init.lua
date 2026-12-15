vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.opt.runtimepath:append(vim.env.SMART_SPLITS_DIR or 'deps/smart-splits.nvim')
vim.opt.shadafile = 'NONE'
-- Protocol tests call real backend operations. Never target the caller's pane.
vim.env.REX_BLOCK = nil
vim.env.TMUX = nil
vim.env.ZELLIJ = nil
