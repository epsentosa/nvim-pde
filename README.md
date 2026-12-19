# NVIM-PDE

My Personal Development Environment built on Neovim.

- **Neovim 0.13**, installed and managed with [bob](https://github.com/MordechaiHadad/bob)
- **Native plugin manager** [`vim.pack`](https://neovim.io/doc/user/pack.html#vim.pack); no lazy.nvim
- **Built-in LSP** (`vim.lsp.config` / `vim.lsp.enable`), mainly for Go and Python
- **AI**: [opencode](https://opencode.ai) inside Neovim, styled like the opencode TUI, plus Copilot

> The old lazy.nvim setup lives on the `lazy_plugins` branch.

## Requirements

- Neovim 0.13 (`bob use 0.13.0`)
- `git`, a C compiler and the `tree-sitter` CLI (for treesitter parsers)
- A [Nerd Font](https://www.nerdfonts.com/)
- [opencode](https://opencode.ai) CLI, for the opencode panel
- Language servers in `$PATH`: `lua-language-server`, `gopls`, `pyright`, `ruff`,
  `intelephense`, `typescript-language-server`, `protols`

## Install

```sh
git clone <this repo> ~/.config/nvim
nvim   # vim.pack installs every plugin on first start
```

Update plugins with `:lua vim.pack.update()`. Pinned versions live in
`nvim-pack-lock.json`, which is gitignored.

## Layout

```
init.lua                 -> require("eps")
lua/eps/
  init.lua               options, keymaps, plugins, startup (in order)
  pack.lua               every plugin: build hooks, startup list, deferred list
  settings.lua           editor options
  keymaps.lua            global keymaps (<leader> = Space)
  lsp.lua                vim.lsp config + enabled servers
  startup.lua            VimEnter flow (see below)
  opencode_summary.lua   TUI-style step summaries for opencode.nvim
lua/plugins/
  init.lua               plugin setup order
  <name>.lua             plain setup code per plugin
```

Plugins are declared **only** in `lua/eps/pack.lua`. Most load at startup. A few,
such as extra colorschemes and command-only plugins, are deferred and load on
first use (`cmd`, `colorscheme` or `event` stubs).

## Startup

| Command  | Opens                                                      |
| -------- | ---------------------------------------------------------- |
| `nvim`   | Dashboard (alpha-nvim)                                     |
| `nvim --` | Harpoon item 1, or Oil when the harpoon list is empty     |
| `nvim .` | netrw                                                      |

## Plugins

| Area        | Plugins                                                                                   |
| ----------- | ----------------------------------------------------------------------------------------- |
| UI / theme  | tokyonight (default, moon), gruvbox, sonokai, cyberdream, monokai-nightasty, lualine, incline, indent-blankline, nvim-transparent, nvim-notify, fidget, alpha-nvim |
| Navigation  | telescope (+ zf-native), harpoon, oil, hop, marks, numb, navic                            |
| Editing     | nvim-cmp (+ LuaSnip, lspkind), autopairs, nvim-surround, local-highlight, treesitter (main), close-buffers |
| LSP / tools | nvim-lspconfig, none-ls, lazydev, go.nvim                                                  |
| Git         | gitsigns, fugitive, vim-flog, lazygit, worktrees                                           |
| AI          | opencode.nvim (+ render-markdown), copilot.lua (on `:Copilot`), copilot-lsp                |
| Notes       | neorg                                                                                      |

## opencode in Neovim

[sudo-tee/opencode.nvim](https://github.com/sudo-tee/opencode.nvim) is tuned to
look and behave like the opencode TUI:

- **The panel** takes 70% of the width. Toggle it with `<C-\>` to hide it
  completely while coding.
- **Tool calls and thoughts** are hidden. Each reply starts with a summary line,
  for example `+ 1 edit, 2 thoughts, 1 read`. Press `<CR>` or `za` on that line
  to expand or collapse its steps.
- **Full step-by-step view:** `<leader>ott` (tool output) and `<leader>otr`
  (reasoning) show every step again.
- **Markdown is rendered:** bold, green inline `code`, and plain purple `-` list
  markers.
- **`<leader>om`** cycles the agent (plan / build). Inside the panel,
  `<S-Tab>` does the same, like the TUI.
- **Input window, like the TUI:** `<CR>` sends the prompt (it picks the item
  when a completion menu is open); `<S-CR>` / `<M-CR>` add a new line.
- **Stale-line guard:** works around a plugin bug where the panel's line
  records drift past the end of the buffer during a stream (error
  `contextual_actions.lua: Invalid 'line': out of range`). Such hints are
  skipped and the panel re-renders once to resync.
- **`<C-t>`** (inside the panel, like the TUI) cycles the model variant, i.e. the
  thinking effort (medium → high → max …).
- **Session tabs** (inside the panel): `<C-[>` previous, `<C-]>` next. The
  `<leader>o<`, `<leader>o>`, `<leader>o?` and `<leader>o1`–`o9` keys are removed.
  `<C-[>` needs a terminal that tells it apart from `<Esc>` (Rex does).
- **`<C-p>` keymap palette** (inside the panel, like the TUI's Ctrl+P): a
  floating, searchable list of every opencode keymap. Pick one to run it.
- **Sessions** (`<leader>os`): no preview pane, and `<C-d>` asks before
  deleting. A deleted session's tab is closed too.
- **No Alt keys** in the panel. The plugin's `<M-*>` defaults are disabled.
- **Model names** show with their version, e.g. `claude-agent · Claude Opus 5.5`.
- **No automatic context:** the open file and its diagnostics are **not**
  attached to prompts. Only `@` mentions and selections are sent.

See `:help opencode.nvim` for all `<leader>o*` keymaps.

## Notes

- Inlay hints are off by default. Toggle them with `<leader>ih`.
- Behaviour checks and the plugin workflow for this config are documented in
  `AGENTS.md` and `.agents/skills/nvim-pack/SKILL.md`.
