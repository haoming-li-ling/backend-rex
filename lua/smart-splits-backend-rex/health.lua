local config = require('smart-splits-backend-rex.config')
local rex = require('smart-splits-backend-rex.rex')

local M = {}

function M.report()
  if not config.enable then
    vim.health.warn('Backend is disabled by configuration')
  end
  if vim.fn.has('nvim-0.11') == 1 then
    vim.health.ok('Neovim >= 0.11')
  else
    vim.health.error('Neovim >= 0.11 is required')
  end
  if rex.in_terminal() then
    vim.health.ok('Running in Rex (REX_BLOCK is set)')
  else
    vim.health.warn('Not running in a Rex pane (REX_BLOCK is unset or empty)')
  end
  if vim.fn.executable('rex') == 1 then
    vim.health.ok('rex is available on PATH')
  else
    vim.health.error('rex is unavailable on PATH')
  end
  if vim.env.TMUX or vim.env.ZELLIJ then
    vim.health.warn('Nested terminal multiplexers are not supported')
  end
  if pcall(require, 'smart-splits') then
    vim.health.ok('smart-splits.nvim is available')
  else
    vim.health.error('Install smart-splits-nvim/smart-splits.nvim')
  end
end

function M.check()
  vim.health.start('backend-rex')
  M.report()
end

return M
