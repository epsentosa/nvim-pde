-- Plugins, managed by the native `vim.pack` (Neovim >= 0.12).
--
--   1. Build hooks      run after a plugin is installed/updated
--   2. Startup plugins  on 'runtimepath' now, configured by lua/plugins/init.lua
--   3. Deferred plugins installed now, loaded on first command / colorscheme / event
--
-- Update: `:packupdate`   Remove: drop from the lists, restart, `:packdel <name>`
-- Health: `:checkhealth vim.pack`

local function gh(repo)
  return "https://github.com/" .. repo
end

-- 1. Build hooks ---------------------------------------------------------------

-- Plugin name -> shell command (run in the plugin dir) or ":ex command"
local builds = {
  ["CopilotChat.nvim"] = "make tiktoken",
  ["LuaSnip"] = "make install_jsregexp",
  ["nvim-treesitter"] = ":TSUpdate",
  ["go.nvim"] = ':lua require("go.install").update_all_sync()',
}

-- Registered before the first vim.pack.add() so it also fires on fresh installs
vim.api.nvim_create_autocmd("PackChanged", {
  group = vim.api.nvim_create_augroup("eps-pack-build", { clear = true }),
  callback = function(ev)
    local name, kind = ev.data.spec.name, ev.data.kind
    local build = builds[name]
    if not build or (kind ~= "install" and kind ~= "update") then
      return
    end
    -- Scheduled: on install this fires before the plugin is loaded
    vim.schedule(function()
      if build:sub(1, 1) == ":" then
        vim.cmd(build:sub(2))
        return
      end
      vim.notify(("pack: building %s (%s)"):format(name, build))
      vim.system({ "sh", "-c", build }, { cwd = ev.data.path }, function(res)
        vim.schedule(function()
          local ok = res.code == 0
          vim.notify(
            ("pack: build %s %s"):format(name, ok and "done" or ("failed:\n" .. (res.stderr or ""))),
            ok and vim.log.levels.INFO or vim.log.levels.ERROR
          )
        end)
      end)
    end)
  end,
})

-- 2. Startup plugins -----------------------------------------------------------

vim.pack.add({
  -- libraries
  gh("nvim-lua/plenary.nvim"),
  gh("nvim-tree/nvim-web-devicons"),
  gh("folke/snacks.nvim"),
  gh("nvim-neorg/lua-utils.nvim"), -- neorg deps (were luarocks under lazy.nvim)
  gh("MunifTanjim/nui.nvim"),
  gh("nvim-neotest/nvim-nio"),
  gh("pysan3/pathlib.nvim"),

  -- ui
  gh("lukas-reineke/indent-blankline.nvim"),
  gh("b0o/incline.nvim"),
  gh("tzachar/local-highlight.nvim"),
  gh("nvim-lualine/lualine.nvim"),
  gh("AndreM222/copilot-lualine"),
  gh("chentoast/marks.nvim"),
  gh("rcarriga/nvim-notify"),
  gh("xiyaowong/nvim-transparent"),
  gh("j-hui/fidget.nvim"),

  -- editing / navigation
  gh("windwp/nvim-autopairs"),
  gh("kylechui/nvim-surround"),
  gh("smoka7/hop.nvim"),
  gh("nacro90/numb.nvim"),
  { src = gh("theprimeagen/harpoon"), version = "harpoon2" },
  gh("nvim-telescope/telescope.nvim"),
  gh("natecraddock/telescope-zf-native.nvim"),
  gh("Juksuu/worktrees.nvim"),
  gh("lewis6991/gitsigns.nvim"),

  -- treesitter / notes
  { src = gh("nvim-treesitter/nvim-treesitter"), version = "main" },
  { src = gh("nvim-neorg/neorg"), version = vim.version.range("*") },

  -- lsp / completion / formatting
  gh("neovim/nvim-lspconfig"),
  gh("SmiteshP/nvim-navic"),
  gh("folke/lazydev.nvim"),
  gh("nvimtools/none-ls.nvim"),
  gh("hrsh7th/nvim-cmp"),
  gh("hrsh7th/cmp-nvim-lsp"),
  gh("hrsh7th/cmp-buffer"),
  gh("hrsh7th/cmp-path"),
  gh("hrsh7th/cmp-nvim-lua"),
  gh("hrsh7th/cmp-nvim-lsp-signature-help"),
  { src = gh("L3MON4D3/LuaSnip"), version = vim.version.range("2.*") },
  gh("saadparwaiz1/cmp_luasnip"),
  gh("onsails/lspkind.nvim"),

  -- languages
  gh("ray-x/go.nvim"),
  gh("ray-x/guihua.lua"),
  gh("mfussenegger/nvim-jdtls"),

  -- ai
  gh("CopilotC-Nvim/CopilotChat.nvim"),
}, { confirm = false })

-- 3. Deferred plugins ----------------------------------------------------------
--   cmd         user command(s) that load the plugin on first use
--   colorscheme load on `:colorscheme <any scheme in the plugin's colors/>`
--   event       { event, pattern } autocmd that loads the plugin once
--   deps        deferred plugins to load first
--   setup       module to require after loading (lua/plugins/<name>.lua)

local deferred = {
  { "goolord/alpha-nvim", cmd = "Alpha", setup = "plugins.dashboard" },
  { "stevearc/oil.nvim", cmd = "Oil", setup = "plugins.oil" },
  { "zbirenbaum/copilot.lua", cmd = "Copilot", deps = { "copilot-lsp" }, setup = "plugins.copilot" },
  { "copilotlsp-nvim/copilot-lsp" },
  { "tpope/vim-fugitive", cmd = "Git" },
  { "rbong/vim-flog", cmd = "Flog", deps = { "vim-fugitive" } },
  { "kdheepak/lazygit.nvim", cmd = "LazyGit" },
  { "ellisonleao/glow.nvim", cmd = "Glow", setup = "plugins.glow" },
  { "Asheq/close-buffers.vim", cmd = "Bdelete" },
  { "norcalli/nvim-colorizer.lua", cmd = "ColorizerToggle" },
  {
    "nvim-treesitter/nvim-treesitter-context",
    cmd = { "TSContextToggle", "TSContextEnable" },
    setup = "plugins.treesitter-context",
  },
  { "Glench/Vim-Jinja2-Syntax", event = { "BufNew", "*.sql.jinja2" } },

  { "folke/tokyonight.nvim", colorscheme = true, setup = "plugins.tokyonight" },
  { "ellisonleao/gruvbox.nvim", colorscheme = true, setup = "plugins.gruvbox" },
  { "scottmckendry/cyberdream.nvim", colorscheme = true, setup = "plugins.cyberdream" },
  { "polirritmico/monokai-nightasty.nvim", colorscheme = true, setup = "plugins.monokai-nightasty" },
  { "sainnhe/sonokai", colorscheme = true, setup = "plugins.sonokai" },
}

local by_name = {} ---@type table<string, table>
for _, p in ipairs(deferred) do
  p.name = p[1]:match("[^/]+$")
  by_name[p.name] = p
end

-- Install only: `load` is a no-op so nothing lands on 'runtimepath' yet
vim.pack.add(
  vim.tbl_map(function(p)
    return gh(p[1])
  end, deferred),
  { confirm = false, load = function() end }
)

local opt_dir = vim.fn.stdpath("data") .. "/site/pack/core/opt/"
local loaded = {} ---@type table<string, boolean>

--- Load a deferred plugin: deps, drop its command stubs, :packadd, setup.
---@param name string
local function load(name)
  local p = by_name[name]
  if loaded[name] then
    return
  end
  loaded[name] = true
  for _, cmd in ipairs(p.cmds or {}) do
    pcall(vim.api.nvim_del_user_command, cmd)
  end
  for _, dep in ipairs(p.deps or {}) do
    load(dep)
  end
  vim.cmd.packadd(name)
  -- :packadd only sources plugin/; after/plugin/ must be sourced by hand
  for _, f in ipairs(vim.fn.glob(opt_dir .. name .. "/after/plugin/**/*.{vim,lua}", false, true)) do
    vim.cmd.source(vim.fn.fnameescape(f))
  end
  if p.setup then
    local ok, err = pcall(require, p.setup)
    if not ok then
      vim.notify(("pack: %s: %s"):format(p.setup, err), vim.log.levels.ERROR)
    end
  end
end

-- Placeholder command: load the plugin, then re-run the command for real
local function stub_command(name, cmd)
  vim.api.nvim_create_user_command(cmd, function(ev)
    load(name)
    local c = { cmd = cmd, bang = ev.bang or nil, mods = ev.smods, args = ev.fargs }
    if ev.range == 1 then
      c.range = { ev.line1 }
    elseif ev.range == 2 then
      c.range = { ev.line1, ev.line2 }
    end
    vim.cmd(c)
  end, {
    bang = true,
    range = true,
    nargs = "*",
    complete = function(_, line)
      load(name)
      return vim.fn.getcompletion(line, "cmdline")
    end,
  })
end

local colorschemes = {} ---@type table<string, string> scheme -> plugin name

for _, p in ipairs(deferred) do
  p.cmds = type(p.cmd) == "string" and { p.cmd } or p.cmd
  for _, cmd in ipairs(p.cmds or {}) do
    stub_command(p.name, cmd)
  end

  if p.event then
    vim.api.nvim_create_autocmd(p.event[1], {
      pattern = p.event[2],
      once = true,
      callback = function()
        load(p.name)
      end,
    })
  end

  local colors_dir = opt_dir .. p.name .. "/colors"
  if p.colorscheme and vim.fn.isdirectory(colors_dir) == 1 then
    for file in vim.fs.dir(colors_dir) do
      colorschemes[(file:gsub("%.%w+$", ""))] = p.name
    end
  end
end

vim.api.nvim_create_autocmd("ColorSchemePre", {
  group = vim.api.nvim_create_augroup("eps-pack-colors", { clear = true }),
  callback = function(ev)
    if colorschemes[ev.match] then
      load(colorschemes[ev.match])
    end
  end,
})
