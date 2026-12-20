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

[epsentosa/opencode.nvim](https://github.com/epsentosa/opencode.nvim), a fork of
[sudo-tee/opencode.nvim](https://github.com/sudo-tee/opencode.nvim). Its
`opencode.tui` recipe makes the panel look and work like the opencode TUI (see
the fork's `docs/tui.md`): `<C-x>` leader keys, a `<C-p>` command palette, a
sidebar, `+ 1 edit, 2 thoughts` step summaries, model display names, image drop,
and a self-heal for output drawn on the wrong lines (`<C-x>R` redraws by hand).

Personal choices on top of it, in `lua/plugins/opencode.lua`:

- **The panel** takes 70% of the width. Toggle it with `<C-\>`.
- **No `<leader>o*` keys** and **no Alt keys** (`<M-*>` defaults are off).
- **Plan agent** for new tabs and a freshly opened panel.
- **Tool calls and thoughts hidden**, one header per agent turn.
- **No automatic context:** the open file and its diagnostics are **not**
  attached to prompts. Only `@` mentions and selections are sent.
- **Markdown** rendered by render-markdown, in opencode output buffers only.

## Notes

- Inlay hints are off by default. Toggle them with `<leader>ih`.
- Behaviour checks and the plugin workflow for this config are documented in
  `AGENTS.md` and `.agents/skills/nvim-pack/SKILL.md`.
