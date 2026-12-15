-- Runs in the Rex CLI's Lua environment, not in Neovim.
---@diagnostic disable: undefined-global
local function run()
  local args, block = rex.args, rex.block_id
  local view = rex.session.view({})
  if not view then
    return false
  end

  local window
  for _, candidate in ipairs(view.windows or {}) do
    if candidate.window_id == view.active_window_id then
      window = candidate
      break
    end
  end
  if args.op == 'focused' then
    return window and window.focused_block_id
  end
  -- Directional focus is relative to the session's current focus, not -b.
  if not window or window.focused_block_id ~= block then
    return false
  end
  if args.op == 'zoomed' then
    return window.zoomed_block_id == block
  end

  local direction = args.direction
  local toward_start = direction == 'left' or direction == 'up'
  local horizontal = direction == 'left' or direction == 'right'
  local axis = horizontal and 'horizontal' or 'vertical'

  if args.op == 'move' then
    local moved = rex.session.focus_direction({ direction = direction, wrap = false })
    if not moved then
      return false
    end
    if moved.revision ~= view.revision then
      return true
    end
  end
  if args.op == 'split' or (args.op == 'move' and args.cwd) then
    return rex.session.new_split({
      anchor_id = block,
      direction = axis,
      side = toward_start and 'before' or 'after',
      focus = true,
      layout = rex.layout.block({ flavor = 'com.superlogical.terminal.shell', options = { cwd = args.cwd } }),
    }) ~= nil
  end
  if args.op ~= 'resize' or window.zoomed_block_id == block or args.amount <= 0 then
    return false
  end

  -- Look for the nearest divider in the requested direction, falling back to
  -- the opposite divider when the pane is already at the edge of the layout.
  local function find_divider(node)
    if node.block_id == block then
      return node
    end
    local split = node.split
    if not split then
      return nil
    end
    local leaf, preferred, fallback = find_divider(split.before)
    local in_before = leaf ~= nil
    if not in_before then
      leaf, preferred, fallback = find_divider(split.after)
    end
    if leaf and split.direction == axis then
      if in_before ~= toward_start then
        preferred = preferred or node
      else
        fallback = fallback or node
      end
    end
    return leaf, preferred, fallback
  end

  local function first_block(node)
    while node.split do
      node = node.split.before
    end
    return node.block_id
  end

  for _, layer in ipairs(window.layers) do
    if layer.layout then
      local leaf, preferred, fallback = find_divider(layer.layout)
      if leaf then
        local divider = preferred or fallback
        if not divider then
          return false
        end
        local split = divider.split
        -- Rect extents are fractions of the window. Convert Neovim cells to a
        -- fraction of its pane, then scale that to the divider's parent split.
        local dimension = horizontal and 3 or 4
        local step = args.amount / args.cells * leaf.rect[dimension] / divider.rect[dimension]
        local signed_step = toward_start and -step or step
        local ratio = math.max(0.01, math.min(0.99, split.ratio + signed_step))
        if ratio == split.ratio then
          return false
        end
        local resized = rex.session.resize_pane({
          direction = axis,
          before_block_id = first_block(split.before),
          after_block_id = first_block(split.after),
          ratio = ratio,
        })
        return resized ~= nil and resized.revision ~= view.revision
      end
    end
  end
  return false
end

-- `rex do` prints nothing for a bare true, even when the action succeeded.
return { value = run() }
