local backend = require('smart-splits-backend-rex')
local rex = require('smart-splits-backend-rex.rex')

local M = {}

-- v2 requires smart-splits.mux.<multiplexer_integration> instead of a v3 backend.
---@param opts? { enable?: boolean }
---@return boolean
function M.setup(opts)
  backend.setup(opts)
  if not backend.detect() then
    return false
  end
  package.preload['smart-splits.mux.rex'] = function()
    return {
      type = 'rex',
      is_in_session = rex.detect,
      current_pane_id = rex.focused_block_id,
      current_pane_is_zoomed = rex.is_zoomed,
      current_pane_at_edge = function()
        -- Let the non-wrapping focus operation determine whether a neighbor exists.
        return false
      end,
      next_pane = rex.move,
      resize_pane = rex.resize,
      split_pane = rex.split,
    }
  end
  require('smart-splits').setup({ multiplexer_integration = 'rex', at_edge = 'stop' })
  return true
end

return M
