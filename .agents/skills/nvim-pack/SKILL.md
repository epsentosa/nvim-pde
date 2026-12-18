---
name: nvim-pack
description: Use when working on this Neovim config (~/.config/nvim) - adding, removing, updating, configuring or debugging plugins, keymaps, startup behaviour or the native vim.pack setup. Covers where plugins are declared, when they load, build hooks, and how to verify nothing changed.
---

<!--
Adapted from the nvim-pack skill in https://github.com/plutowang/nvim.pack
(Apache-2.0). Rewritten for this configuration.
-->

# Neovim config on native `vim.pack`

This config uses Neovim 0.13's built-in plugin manager `vim.pack`. There is
**no lazy.nvim, packer or paq** - never suggest them, never add plugin specs in
lazy.nvim's `{ "user/repo", opts = ..., event = ... }` shape.

The overriding rule: **existing behaviour must not change** (plugins loaded,
keymaps, commands, autocmds, startup flow such as harpoon/Oil/dashboard) unless
the user explicitly asks for a behaviour change.

## 1. Layout

```text
init.lua                     require("eps")
lua/eps/
  init.lua                   loader, ui2, leader, then: eps.pack -> plugins ->
                             keymaps, settings, colors, lsp, event, command, startup
  pack.lua                   ALL vim.pack declarations + build hooks + deferred loader
  keymaps.lua                global keymaps (also harpoon/hop/lsp keymap helpers)
  settings.lua colors.lua lsp.lua event.lua startup.lua
  command/                   user commands (playgrounds, formatting, dev)
  custom_plugins/            bigger configs (cmp.lua, incline.lua)
lua/plugins/
  init.lua                   configures startup plugins, in a fixed order
  <name>.lua                 plain setup code for one plugin (no spec tables)
after/ftplugin/java.lua      jdtls start
nvim-pack-lock.json          vim.pack lockfile (gitignored, like lazy-lock.json was)
```

Plugins live in `~/.local/share/nvim/site/pack/core/opt/<name>`.

## 2. How loading works (`lua/eps/pack.lua`)

The file has three sections, in this order:

1. **Build hooks** - `builds` table, plugin name -> shell command (run in the
   plugin dir) or `":ex command"`. A `PackChanged` autocmd runs it on
   `install`/`update`. It is registered *before* the first `vim.pack.add()` so
   fresh installs (incl. from the lockfile) trigger it.
2. **Startup plugins** - one `vim.pack.add({...}, { confirm = false })`. During
   init.lua this is `:packadd!` (on 'runtimepath', `plugin/` sourced later by
   Neovim). They are configured by `lua/plugins/init.lua`.
3. **Deferred plugins** - the `deferred` list, installed with
   `load = function() end` (not on 'runtimepath'). Each entry:

   ```lua
   { "user/repo",
     cmd = "Cmd" | { "A", "B" },        -- stub command: load, then re-run it
     colorscheme = true,                -- load on :colorscheme <any colors/ file>
     event = { "BufNew", "*.pattern" }, -- one-shot autocmd
     deps = { "other-deferred-name" },  -- loaded first
     setup = "plugins.<file>" }         -- required after :packadd
   ```

   `load(name)`: deletes its stub commands, loads deps, `:packadd`, sources
   `after/plugin/`, then requires `setup` (errors are `vim.notify`'d).

### Configuration order (`lua/plugins/init.lua`)

Order matches the old lazy.nvim behaviour: plain startup plugins first, then the
ones lazy.nvim used to load on `event`/`ft`/`keys`. Keep new entries in the
group they belong to. Each module is required through `setup()` which `pcall`s
and notifies on error. Globals that plugins read at load time
(`vim.g.copilot_nes_debounce`, neorg's `foldlevelstart`) are set at the top.

`lua/plugins/customs.lua` is a **local-only, uncommitted** file (adds
`~/Documents/ekoputra` to 'runtimepath'); `init.lua` only requires it if it
exists. Never commit it.

## 3. Common tasks

### Add a plugin that loads at startup
1. Add `gh("user/repo")` (or `{ src = gh("user/repo"), version = ... }`) to the
   startup list in `lua/eps/pack.lua`, in the matching group.
2. If it needs config, create `lua/plugins/<name>.lua` with plain code
   (`require("x").setup({...})`) and add `"<name>"` to the list in
   `lua/plugins/init.lua`.
3. If it needs a build step, add it to `builds`.

### Add a plugin that loads on a command / colorscheme / event
Add an entry to `deferred` in `lua/eps/pack.lua`; put config in
`lua/plugins/<name>.lua` and reference it with `setup = "plugins.<name>"`.
Do **not** add it to `lua/plugins/init.lua`.

### Versions
- Branch/tag/commit: `version = "harpoon2"`.
- Semver: `version = vim.version.range("2.*")`.
- Default branch: omit `version`.

### Update / remove
- Update: `:packupdate` (review buffer, `:w` to apply, `:q` to cancel).
- Remove: delete it from the lists (and its `lua/plugins/<name>.lua` + entry
  in `plugins/init.lua`), restart, then `:packdel <name>`.

## 4. Pitfalls

1. **Opening files during init.lua.** Filetype detection is enabled *after*
   init.lua (lazy.nvim used to load `filetype.lua` early; vim.pack does not).
   Anything that opens a buffer at startup must run on `VimEnter` - see
   `lua/eps/startup.lua` (`nvim --` opens harpoon item 1, else Oil). Otherwise the
   buffer gets no filetype -> no highlighting (looks like "colorscheme not
   applied").
2. **`v:argv` is fragile.** `startup.lua` checks `vim.v.argv[3] == "--"`, and the
   dashboard autocmd in `event.lua` checks `#vim.v.argv == 2`. Extra startup
   flags change both - test with plain `nvim`, `nvim --`, `nvim .`, `nvim file`.
3. **Loading a deferred plugin at startup changes behaviour.** E.g. copilot.lua
   would start suggesting and take `<Tab>`; alpha's own VimEnter would open the
   dashboard twice; oil would hijack `nvim .` (netrw today); monokai's config sets
   `background=light`; Vim-Jinja2-Syntax's ftdetect retypes `.html` / `.j2` files.
4. **Stub commands and deps.** A dependency (e.g. `vim-fugitive` for `vim-flog`)
   must itself be a `deferred` entry so its stub (`:Git`) is removed before the
   real command is defined.
5. **`after/plugin/`** of deferred plugins is sourced by `load()`; startup
   plugins get it from Neovim automatically.
6. **Lockfile auto-repair.** If a plugin dir still exists in
   `site/pack/core/opt/`, vim.pack re-adds it to the lockfile. Remove plugins with
   `:packdel`, not by editing the lockfile.
7. **Known pre-existing issue:** `<leader>ct` / `<leader>ce` call
   `TSContextToggle`/`TSContextEnable`, which the pinned nvim-treesitter-context
   no longer defines (it has `:TSContext toggle|enable`). Same as under lazy.nvim;
   only fix if asked.

## 5. Verify every change

1. Syntax: `nvim --clean -l` a script that `loadfile()`s every `lua/**/*.lua`.
2. Headless start is clean: `nvim --headless +qa` (no `pack:` / `plugins.` errors).
3. `:checkhealth vim.pack` - all OK.
4. Behaviour snapshot, before vs after, in a real terminal (use `script -q
   /dev/null nvim ...` and query over `--server`; do not add flags that change
   `v:argv`) for: `nvim file`, `nvim` (dashboard), `nvim --` (harpoon), `nvim .`
   (netrw). Compare: pack dirs on 'runtimepath', `colors_name`, current
   filetype + treesitter active, all keymaps (global + buffer, all modes),
   user commands, autocmds (event/group/pattern/desc), `:messages`.
   The diff must be empty unless a change was requested.
5. Deferred triggers: `:Oil`, `:Flog` (loads fugitive), `:Copilot`,
   `:colorscheme gruvbox`, open `*.sql.jinja2`; plus norg parser, LuaSnip
   jsregexp, telescope zf-native.
