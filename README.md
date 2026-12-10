# qfloat.nvim

`qfloat.nvim` is a lightweight Neovim plugin that shows the quickfix or
location-list entry under the cursor in an automatic floating preview window.
It pairs well with [quicker.nvim](https://github.com/stevearc/quicker.nvim),
including Quicker's expanded context view.

<img width="1651" height="1034" alt="qfloat" src="https://github.com/user-attachments/assets/7c1a6016-7676-41cc-b143-ee86f5300e4c" />

## Requirements

- Neovim 0.12.x or 0.13.x. Support follows a rolling latest-two-minors
  policy: when a new minor becomes latest, the oldest supported minor is
  dropped.
- Horizontal quickfix/location-list windows. Vertical list windows are not
  supported yet and simply no-op.

## Installation

With Neovim's built-in `vim.pack`:

```lua
vim.pack.add({
  'https://github.com/Luks17/qfloat.nvim',
})
```

No lazy-loading or setup call is needed, the plugin loads itself on
demand.

## Usage

Move through quickfix entries with `grr` (or `:copen` / `:lopen`); the entry
under the cursor is previewed in a floating window above (or below, for a
top list) the list. The preview shows the actual source buffer, so native
Tree-sitter, semantic-token and diagnostic highlighting behave exactly as in
the source window.

## Configuration

Either set `vim.g.qfloat` before any quickfix window opens:

```lua
vim.g.qfloat = {
  height = 20,
}
```

or call `setup()` (before or after the first quickfix buffer appears; it
deep-merges with `vim.g.qfloat`).

Every key can be disabled with `false`. `should_preview` is the escape hatch
for large files or unwanted buffers.

Commands: `:QfloatToggle`, `:QfloatShow`, `:QfloatClose`. See
`:help qfloat` for full documentation.

### Default settings

```lua
{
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
  mouse_support = true,    -- mouse wheel over preview scrolls it
  keys = {
    scroll_down = '<C-f>',
    scroll_up = '<C-b>',
    toggle = 'zp',
    close = false,
  },
  should_preview = nil,    -- fun(bufnr, item, winid): boolean
  win_options = {},        -- merged over built-in window options
}
```

The built-in preview window options are `number = true`,
`cursorline = true`, `wrap = false`, `foldenable = false`, and
`scrolloff = 5`; `win_options` overrides individual entries.

## Comparison with other plugins

- [nvim-bqf](https://github.com/kevinhwang91/nvim-bqf): bqf is a full
  quickfix overhaul (filtering, FZF mode, signs, history); qfloat
  keeps only the automatic floating preview. If you need any of those
  features, use bqf instead.

- [qfpreview.nvim](https://github.com/r0nsha/qfpreview.nvim): unlike
  qfpreview, qfloat never touches the source buffer. qfpreview sets
  `buftype = "nowrite"` on it, can detach LSP clients or toggle
  diagnostics on it, and only reads the global quickfix list. qfloat
  displays the actual buffer as-is, so highlighting behaves normally,
  and it supports location lists too.

- [qfpeek.nvim](https://github.com/brianhuster/qfpeek.nvim): qfloat
  preserves nvim-bqf's workflow: the preview follows the cursor
  automatically as you move through entries. In qfpeek, by contrast,
  the preview must be opened manually with `K` or `:QfPeek`, and it
  closes as soon as you move the cursor.

## License

MIT. See [LICENSE](LICENSE).
