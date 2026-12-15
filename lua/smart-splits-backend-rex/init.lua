---@module 'smart-splits.backend'

local config = require('smart-splits-backend-rex.config')
local health = require('smart-splits-backend-rex.health')
local rex = require('smart-splits-backend-rex.rex')

---@type SmartSplitsBackend
local M = {
  name = 'smart-splits-backend-rex',
  protocol_version = '3.0.0',
  setup = config.setup,
  detect = rex.detect,
  activate = rex.detect,
  health = health.report,
  move = function(direction, opts)
    return rex.move(direction, opts and opts.at_edge == 'split')
  end,
  resize = function(direction, opts)
    return rex.resize(direction, opts and opts.amount)
  end,
}

return M
