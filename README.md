# backend-rex

Navigate and resize [Rex](https://www.superlogical.com/rex) panes from [smart-splits.nvim](https://github.com/smart-splits-nvim/smart-splits.nvim). Neovim handles its own windows first. At an editor edge the backend runs `rex do` against the pane identified by `REX_BLOCK`.

Use Neovim 0.11+ inside a Rex terminal pane with `rex` on `PATH`. Use Rex 1.0.1 or newer for non-wrapping focus. Nested tmux and Zellij sessions are not supported.

## Install

With lazy.nvim and smart-splits v3:

```lua
{
  'smart-splits-nvim/smart-splits.nvim',
  version = '^3.0.0',
  lazy = false,
  dependencies = { 'haoming-li-ling/backend-rex' },
  opts = {
    mux = { backend = 'smart-splits-backend-rex' },
    move = { at_edge = 'stop' },
  },
}
```

With `vim.pack` (Neovim 0.12+):

```lua
vim.pack.add({
  {
    src = 'https://github.com/smart-splits-nvim/smart-splits.nvim',
    version = vim.version.range('3'),
  },
  'https://github.com/haoming-li-ling/backend-rex',
})
require('smart-splits').setup({
  mux = { backend = 'smart-splits-backend-rex' },
  move = { at_edge = 'stop' },
})
```

If migrating from the combined backend, keep your mappings and Rex bindings. Replace the dependency and `mux.backend` as above. If you use both terminals, install both plugins and set `mux.backend = { 'smart-splits-backend-rex', 'smart-splits-backend-ghostty' }`. The `key_table` and `transport` options belong only to Ghostty.

The Rex backend needs no setup. To disable it, call `require('smart-splits-backend-rex').setup({ enable = false })` before smart-splits setup.

## Neovim mappings

Add these after plugin setup:

```lua
local splits = require('smart-splits')

vim.keymap.set('n', '<C-h>', splits.move_cursor_left)
vim.keymap.set('n', '<C-j>', splits.move_cursor_down)
vim.keymap.set('n', '<C-k>', splits.move_cursor_up)
vim.keymap.set('n', '<C-l>', splits.move_cursor_right)

vim.keymap.set('n', '<M-h>', splits.resize_left)
vim.keymap.set('n', '<M-j>', splits.resize_down)
vim.keymap.set('n', '<M-k>', splits.resize_up)
vim.keymap.set('n', '<M-l>', splits.resize_right)
```

All v3 `move.at_edge` modes try a neighboring Rex pane first. At the outer edge, `'stop'` stays put, `'wrap'` wraps within Neovim only, and `'split'` opens a shell pane in Neovim's current working directory. If Rex cannot split, smart-splits falls back to a Neovim split.

When smart-splits delegates a resize to Rex, the backend moves the divider by the requested number of Neovim cells and leaves zoomed panes unchanged. On macOS, set the Option key you use to send Alt in Rex's keyboard settings.

## Rex bindings

Use Ctrl+h/j/k/l to move and Alt+h/j/k/l to resize. Hold Alt and a direction key to keep resizing. When Neovim is in the foreground, Rex forwards both sets of keys to the editor. Otherwise, Rex moves focus or resizes the pane directly.

Replace the corresponding bindings in Rex's `init.lua` with the following, remove conflicting shortcuts in the app, and run `rex config reload`.

```lua
local function in_neovim(ctx)
  if not ctx.block_id then
    return false
  end
  local process = rex.block.call('com.superlogical.terminal', 'process', {})
  local name = process and process.foreground and process.foreground.name
  return name == 'nvim' or name == 'nvim.exe'
end

local directions = { h = 'left', j = 'down', k = 'up', l = 'right' }

rex.action({
  name = 'smart_resize',
  title = 'Smart Resize Pane',
  args = {
    type = 'object',
    properties = { key = { enum = { 'h', 'j', 'k', 'l' } } },
    required = { 'key' },
  },
  repeats = true,
  run = function(ctx, args)
    if in_neovim(ctx) then
      rex.client.queue('pane.send_key', { key = 'alt+' .. args.key })
    else
      rex.client.queue('pane.resize', { direction = directions[args.key] })
    end
  end,
})

for key, direction in pairs(directions) do
  rex.bind('ctrl+' .. key, function(ctx)
    if in_neovim(ctx) then
      return false -- Pass the original key through to Neovim.
    end
    rex.session.focus_direction({ direction = direction })
    return true
  end)
  rex.bind('alt+' .. key, 'smart_resize', { key = key })
end
```

Run `:checkhealth smart-splits-backend-rex` in Neovim. With a shell pane to the right, press Ctrl+l at Neovim's right edge, hold Alt+h in the shell to move the divider left, then press Ctrl+h to return. In Neovim's Normal mode, hold Alt+l to move the divider back.

## smart-splits v2

Pin smart-splits to `v2.1.1-final`, install `backend-rex` alongside it, and use the v2 adapter instead of `mux.backend`:

```lua
require('smart-splits').setup({}) -- Your existing v2 options.
require('smart-splits-backend-rex.v2').setup()
```

The adapter registers `smart-splits.mux.rex`, selects `multiplexer_integration = 'rex'` and sets `at_edge = 'stop'`. It returns `false` without changing smart-splits settings when disabled or unavailable.

## Tests

With Neovim, Busted and nlua on `PATH`, run `SMART_SPLITS_DIR=/path/to/smart-splits.nvim busted` against a v3 checkout. The tests run the Rex Lua script against an isolated session double, not your live panes.

[MIT](LICENSE)
