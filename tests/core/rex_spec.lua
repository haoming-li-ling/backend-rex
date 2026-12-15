local backend = require('smart-splits-backend-rex')

local undo = {}
local function patch(tbl, key, value)
  local original = tbl[key]
  table.insert(undo, function()
    tbl[key] = original
  end)
  tbl[key] = value
end

local function rex_session()
  local state = { available = true, revision = 1, neighbors = {} }
  local editor = 'block:editor'
  patch(vim.env, 'REX_BLOCK', editor)
  local executable = vim.fn.executable
  patch(vim.fn, 'executable', function(name)
    if name == 'rex' then
      return state.available and 1 or 0
    end
    return executable(name)
  end)
  local layer = { layout = { block_id = editor, rect = { 0, 0, 1, 1 } } }
  local window = { window_id = 'tab', focused_block_id = editor, layers = { layer } }
  state.window = window
  patch(vim, 'system', function(argv)
    assert.are.equal('rex', argv[1])
    assert.are.equal(editor, argv[6])
    assert.are.equal(editor, argv[8])
    local lua = assert(loadfile(argv[9]))
    setfenv(lua, {
      ipairs = ipairs,
      math = math,
      rex = {
        block_id = editor,
        args = vim.json.decode(argv[11]),
        layout = {
          block = function(opts)
            return opts
          end,
        },
        session = {
          view = function()
            return { revision = state.revision, active_window_id = 'tab', windows = { window } }
          end,
          focus_direction = function(opts)
            if state.focus_error then
              return nil, 'transport error'
            end
            local target = state.neighbors[opts.direction] or (opts.wrap and 'block:wrapped')
            if target then
              window.focused_block_id = target
              state.revision = state.revision + 1
            end
            return { revision = state.revision }
          end,
          new_split = function(opts)
            state.split = opts
            if state.split_error then
              return nil, 'pane limit'
            end
            window.focused_block_id = 'block:split'
            return { revision = state.revision + 1 }
          end,
          resize_pane = function(opts)
            state.resize = opts
            return { revision = state.revision + 1 }
          end,
        },
      },
    })
    local result = lua()
    -- A bare true is a successful Rex action with no printed result.
    local stdout = result ~= true and result ~= nil and vim.json.encode(result) or ''
    return {
      wait = function()
        return { code = 0, stdout = stdout }
      end,
    }
  end)
  return state, layer, editor
end

describe('smart-splits v3 protocol', function()
  for _, test in ipairs(require('smart-splits.protocol_tests').tests(backend)) do
    it(test.name, function()
      assert.is_true(test.fn())
    end)
  end
end)

describe('Rex integration', function()
  after_each(function()
    for i = #undo, 1, -1 do
      undo[i]()
    end
    undo = {}
    require('smart-splits-backend-rex.config').reset()
  end)

  it('requires a Rex block and CLI even with TERM_PROGRAM=ghostty', function()
    patch(vim.env, 'TERM_PROGRAM', 'ghostty')
    local state = rex_session()
    assert.is_true(backend.detect())
    assert.is_true(backend.activate())
    state.available = false
    assert.is_false(backend.detect())
    state.available = true
    vim.env.REX_BLOCK = ''
    assert.is_false(backend.detect())
    vim.env.REX_BLOCK = nil
    assert.is_false(backend.detect())
  end)

  for _, key in ipairs({ 'TMUX', 'ZELLIJ' }) do
    it('does not split the outer Rex pane under ' .. key, function()
      local state = rex_session()
      patch(vim.env, key, 'nested')
      assert.is_false(backend.detect())
      assert.is_false(backend.move('left', { at_edge = 'split' }))
      assert.is_nil(state.split)
    end)
  end

  it('remains disabled across empty and rejected configuration changes', function()
    local state = rex_session()
    backend.setup({ enable = false })
    backend.setup({})
    assert.has_error(function()
      backend.setup({ enable = true, transport = 'persistent' })
    end)
    assert.is_false(backend.detect())
    assert.is_false(backend.move('left', { at_edge = 'split' }))
    assert.is_nil(state.split)
  end)

  it('lets v2 query focus and zoom and create a pane separately from navigation', function()
    local state, _, editor = rex_session()
    local v2 = require('smart-splits-backend-rex.v2')
    patch(package.loaded, 'smart-splits.mux.rex', nil)
    patch(package.preload, 'smart-splits.mux.rex', nil)
    local opts
    patch(package.loaded, 'smart-splits', {
      setup = function(config)
        opts = config
      end,
    })
    assert.is_false(v2.setup({ enable = false }))
    assert.is_nil(opts)
    assert.is_true(v2.setup({ enable = true }))
    local mux = require('smart-splits.mux.' .. opts.multiplexer_integration)
    assert.are.equal(editor, mux.current_pane_id())
    state.window.zoomed_block_id = editor
    assert.is_true(mux.current_pane_is_zoomed())
    state.window.zoomed_block_id = nil
    assert.is_false(mux.next_pane('down'))
    assert.is_nil(state.split)
    assert.is_true(mux.split_pane('down'))
    assert.are.equal('after', state.split.side)
    assert.are.equal('block:split', mux.current_pane_id())
  end)

  it('prefers an existing pane without wrapping or acting from a different pane', function()
    local state, _, editor = rex_session()
    assert.is_false(backend.move('right', { at_edge = 'wrap' }))
    assert.are.equal(editor, state.window.focused_block_id)
    state.neighbors.right = 'block:neighbor'
    assert.is_true(backend.move('right', { at_edge = 'split' }))
    assert.are.equal('block:neighbor', state.window.focused_block_id)
    assert.is_false(backend.move('down', { at_edge = 'split' }))
    assert.is_nil(state.split)
  end)

  it('splits in the requested direction at an edge, not when focus errors', function()
    local state, _, editor = rex_session()
    state.focus_error = true
    assert.is_false(backend.move('up', { at_edge = 'split' }))
    assert.is_nil(state.split)
    state.focus_error, state.split_error = false, true
    assert.is_false(backend.move('up', { at_edge = 'split' }))
    state.split_error = false
    assert.is_true(backend.move('up', { at_edge = 'split' }))
    assert.are.same({
      anchor_id = editor,
      direction = 'vertical',
      side = 'before',
      focus = true,
      layout = { flavor = 'com.superlogical.terminal.shell', options = { cwd = vim.fn.getcwd() } },
    }, state.split)
  end)

  it('resizes the divider on the requested side, even with a nearer divider on the other side', function()
    local state, layer, editor = rex_session()
    layer.layout = {
      rect = { 0, 0, 1, 1 },
      split = {
        direction = 'horizontal',
        ratio = 0.5,
        before = {
          rect = { 0, 0, 0.5, 1 },
          split = {
            direction = 'horizontal',
            ratio = 0.5,
            before = { block_id = 'block:left', rect = { 0, 0, 0.25, 1 } },
            after = { block_id = editor, rect = { 0.25, 0, 0.25, 1 } },
          },
        },
        after = { block_id = 'block:right', rect = { 0.5, 0, 0.5, 1 } },
      },
    }
    state.window.zoomed_block_id = editor
    assert.is_false(backend.resize('right'))
    state.window.zoomed_block_id = nil
    assert.is_false(backend.resize('up')) -- No divider on this axis.
    assert.is_nil(state.resize)
    assert.is_true(backend.resize('right', { amount = vim.o.columns / 2 }))
    assert.are.same({
      before_block_id = 'block:left',
      after_block_id = 'block:right',
      direction = 'horizontal',
      ratio = 0.625,
    }, state.resize)
  end)
end)
