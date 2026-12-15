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

Resize moves the divider by the requested number of Neovim cells and leaves zoomed panes unchanged. Leave the Alt bindings unbound in Rex so they reach Neovim. On macOS, set the Option key you use to send Alt in Rex's keyboard settings.

## Rex bindings

Add these bindings to Rex's `init.lua`, remove conflicting shortcuts in the app, and run `rex config reload`. They pass the original key through when Neovim is in the foreground and move pane focus directly in Rex otherwise.

```lua
local function smart_split(ctx, direction)
  if ctx.block_id then
    local process = rex.block.call('com.superlogical.terminal', 'process', {})
    local name = process and process.foreground and process.foreground.name
    if name == 'nvim' or name == 'nvim.exe' then
      return false -- Pass the original key through to Neovim.
    end
  end

  rex.session.focus_direction({ direction = direction })
  return true
end

for key, direction in pairs({ h = 'left', j = 'down', k = 'up', l = 'right' }) do
  rex.bind('ctrl+' .. key, function(ctx)
    return smart_split(ctx, direction)
  end)
end
```

Run `:checkhealth smart-splits-backend-rex` inside a Rex pane to check prerequisites. With another pane to the right, press `<C-l>` at Neovim's right edge, then `<C-h>` to return.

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
