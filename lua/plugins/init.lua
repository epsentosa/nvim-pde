-- Configure startup plugins (installed and put on 'runtimepath' by eps.pack).
-- Each lua/plugins/<name>.lua is plain setup code. Order matters and matches
-- the previous lazy.nvim behaviour: plain plugins first, then the ones lazy.nvim
-- loaded on event/ft/keys. Deferred plugins are configured from eps.pack.

local function setup(mod)
  local ok, err = pcall(require, "plugins." .. mod)
  if not ok then
    vim.notify(("plugins.%s: %s"):format(mod, err), vim.log.levels.ERROR)
  end
end

-- Globals some plugins read before/at load
vim.g.copilot_nes_debounce = 500 -- copilot-lsp (deferred, but read on load)
vim.opt_local.foldlevelstart = 2 -- neorg

-- Local-only plugins (gitignored / uncommitted), if present
local customs = vim.fn.stdpath("config") .. "/lua/plugins/customs.lua"
local has_customs = vim.uv.fs_stat(customs) ~= nil

for _, mod in ipairs({
  "blankline",
  "copilot-chat",
  has_customs and "customs" or false,
  "incline",
  "local-highlight",
  "lualine",
  "marks",
  "treesitter",
  "neorg",
  "notify",
  "telescope",
  "transparent",
  "worktrees",
  -- lazy.nvim used to load these on event/ft/keys
  "autopairs",
  "fidget",
  "gitsign",
  "go",
  "harpoon",
  "hop",
  "lazydev",
  "navic",
  "null-ls",
  "numb",
  "nvim-cmp",
  "surround",
}) do
  if mod then
    setup(mod)
  end
end
