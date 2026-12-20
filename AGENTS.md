# AGENTS.md

Personal Neovim config (Neovim 0.13, managed with `bob`). Plugins use the native
`vim.pack` manager - **no lazy.nvim**.

Load the `nvim-pack` skill (`.agents/skills/nvim-pack/SKILL.md`) before changing
plugins, keymaps or startup behaviour.

## Rules

- **Keep behaviour identical** (loaded plugins, keymaps, commands, autocmds,
  startup flow: `nvim` -> dashboard, `nvim --` -> harpoon item 1 / Oil,
  `nvim .` -> netrw) unless the user asks for a change. Verify with the snapshot
  diff described in the skill.
- Plugins are declared only in `lua/eps/pack.lua`; config lives in
  `lua/plugins/<name>.lua` as plain code; startup config order is
  `lua/plugins/init.lua`.
- Commit only the changes you made in the current task. Stage files (or
  hunks) explicitly; never use `git add -A`, `git add .` or `git commit -a`.
  Leave any other modified or untracked files alone.
- `nvim-pack-lock.json` and `lazy-lock.json` are gitignored.
- Branches: work on `main`; `lazy_plugins` is the old lazy.nvim-era branch. Do
  not push or change GitHub settings unless asked.

## opencode.nvim: config or fork?

The plugin is my fork `epsentosa/opencode.nvim`, developed in
`~/Documents/ekoputra/opencode.nvim` (remotes: origin = fork, upstream =
sudo-tee). Before fixing anything opencode-related, decide where the fix belongs:

| Fix belongs in **this config** (`lua/plugins/opencode.lua`) | Fix belongs in **the fork repo** |
|---|---|
| Personal preferences: keys I map or disable, width, default mode, picker, context on/off, render-markdown look | Behaviour bugs, crashes, wrong rendering/state |
| Choosing or setting existing options (`setup({...})`) | Anything in `lua/opencode/tui/*` (keys, palette, sidebar, summary, model, drop, picker, fixes) |
| Something only I would want | New options/features a user of the recipe could reuse |

Rules of thumb:

- If the fix needs more than setting/choosing options (monkey-patching, autocmds
  reaching into plugin internals, copying plugin code), it belongs in the fork,
  not here. Don't move TUI code back into `lua/eps/`.
- If unsure, say which side you'd pick and why before editing.
- Bugs that come from upstream code (not `tui/`) still get fixed in the fork.
  Mention in your summary whether it's worth sending upstream.

Working in the fork:

- Follow `~/Documents/ekoputra/opencode.nvim/AGENTS.md` (stylua, `make check`).
- Neovim loads the **installed clone** in
  `~/.local/share/nvim/site/pack/core/opt/opencode.nvim`, not the dev repo.
  To test uncommitted fork changes:
  `nvim --cmd "set rtp^=~/Documents/ekoputra/opencode.nvim"`.
  They only reach normal use after a commit + push + `:packupdate`.
- Commit in the fork repo the same way (explicit staging, own changes only).
  Don't push unless asked; tell me a push + `:packupdate` is needed.
- If a fork change needs a config change too (new option, renamed key), make
  both and say so.
