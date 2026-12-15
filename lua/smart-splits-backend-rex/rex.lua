local config = require('smart-splits-backend-rex.config')
local script = vim.fn.fnamemodify(debug.getinfo(1, 'S').source:sub(2), ':p:h:h:h') .. '/scripts/rex.lua'

local M = {}

function M.in_terminal()
  local block = vim.env.REX_BLOCK
  return block ~= nil and block ~= ''
end

function M.detect()
  return config.enable and M.in_terminal() and not vim.env.TMUX and not vim.env.ZELLIJ and vim.fn.executable('rex') == 1
end

local function run(args)
  if not M.detect() then
    return nil
  end
  local block = vim.env.REX_BLOCK
  local ok, process = pcall(vim.system, {
    'rex',
    '--autostart=false',
    '--timeout=1s',
    'do',
    '-s',
    block,
    '-b',
    block,
    script,
    '--args',
    vim.json.encode(args),
  }, { text = true, timeout = 2000 })
  if not ok then
    return nil
  end
  local result = process:wait()
  if result.code == 0 and result.stdout and result.stdout ~= '' then
    local decoded, response = pcall(vim.json.decode, result.stdout)
    if decoded and type(response) == 'table' then
      return response.value
    end
  end
end

function M.focused_block_id()
  return run({ op = 'focused' })
end

function M.is_zoomed()
  return run({ op = 'zoomed' }) == true
end

function M.move(direction, split_at_edge)
  return run({
    op = 'move',
    direction = direction,
    cwd = split_at_edge and vim.fn.getcwd() or nil,
  }) == true
end

function M.split(direction)
  return run({ op = 'split', direction = direction, cwd = vim.fn.getcwd() }) == true
end

function M.resize(direction, amount)
  local horizontal = direction == 'left' or direction == 'right'
  return run({
    op = 'resize',
    direction = direction,
    amount = amount or 3,
    cells = horizontal and vim.o.columns or vim.o.lines,
  }) == true
end

return M
