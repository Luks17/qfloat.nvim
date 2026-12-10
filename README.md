# qfloat.nvim

`qfloat.nvim` is a lightweight Neovim plugin that shows the quickfix or
location-list entry under the cursor in an automatic floating preview window.
It pairs well with [quicker.nvim](https://github.com/stevearc/quicker.nvim),
including Quicker's expanded context view.

<!-- screenshot/GIF placeholder -->

## Requirements

- Neovim 0.12.x or 0.13.x. Support follows a rolling latest-two-minors
  policy: when a new minor becomes latest, the oldest supported minor is
  dropped.
- Horizontal quickfix/location-list windows. Vertical list windows are not
  supported yet and simply no-op.

## Usage

It lazy-loads automatically: no setup call is required. With Quicker, just
keep your existing Quicker setup and keymaps:

```lua
-- e.g. in your config, with any plugin manager
vim.pack.add({
  { src = 'https://github.com/stevearc/quicker.nvim' }, -- example only
  -- plus qfloat.nvim itself, however you normally add plugins
})
```

Move through quickfix entries with `grr` (or `:copen` / `:lopen`); the entry
under the cursor is previewed in a floating window above (or below, for a
top list) the list. The preview shows the actual source buffer, so native
Tree-sitter, semantic-token and diagnostic highlighting behave exactly as in
the source window.

Lazy-loading: `plugin/qfloat.lua` only defines command stubs, and
`ftplugin/qf.lua` loads the real module the first time a quickfix or
location-list buffer appears. Nothing heavy loads at startup.

## Configuration

Either set `vim.g.qfloat` before any quickfix window opens:

```lua
vim.g.qfloat = {
  height = 20,
}
```

or call `setup()` (before or after the first quickfix buffer appears; it
deep-merges with `vim.g.qfloat`):

```lua
require('qfloat').setup({
  enabled = true,          -- master enable flag
  auto = true,             -- automatic preview on cursor movement
  height = 15,             -- number or 'fill'
  width = 'list',          -- 'list' or a fixed number of columns
  border = nil,            -- nil = vim.o.winborder, else e.g. 'rounded'
  position = 'auto',       -- 'auto' | 'above' | 'below'
  winblend = 0,
  show_title = true,
  title_pos = 'left',
  debounce_ms = 25,
  preview_context = true,  -- preview Quicker valid=0 context entries
  highlight = true,
  keys = {
    scroll_down = '<C-f>',
    scroll_up = '<C-b>',
    toggle = 'zp',
    close = false,
  },
  should_preview = nil,    -- fun(bufnr, item, winid): boolean
  win_options = {},
})
```

Every key can be disabled with `false`. `should_preview` is the escape hatch
for large files or unwanted buffers.

Commands: `:QfloatToggle`, `:QfloatShow`, `:QfloatClose`.

## Non-goals

qfloat intentionally replaces only the floating-preview part of `nvim-bqf`.
It does not provide filtering, FZF integration, signs, mouse handling, or
quickfix history. See `:help qfloat` for full documentation.

## License

MIT. See [LICENSE](LICENSE).
