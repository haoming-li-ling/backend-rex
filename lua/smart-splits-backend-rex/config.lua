local M = { enable = true }

---@param opts? { enable?: boolean }
function M.setup(opts)
  if not opts then
    return
  end
  for key in pairs(opts) do
    assert(key == 'enable', ('unknown option `%s`'):format(key))
  end
  if opts.enable ~= nil then
    assert(type(opts.enable) == 'boolean', 'enable must be a boolean')
    M.enable = opts.enable
  end
end

function M.reset()
  M.enable = true
end

return M
