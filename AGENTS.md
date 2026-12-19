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
