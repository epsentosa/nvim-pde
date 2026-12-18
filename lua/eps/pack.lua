-- Native plugin manager (vim.pack, Neovim >= 0.12) replacing lazy.nvim.
--
-- Plugin specs in lua/plugins/*.lua keep their lazy.nvim-style shape. This file
-- understands the subset of fields they use:
--   [1]/dir, name, branch/version, dependencies, enabled, init, config, opts,
--   main, build, cmd, lazy (colorschemes), event = "BufNew <pattern>".
--
-- Loading rules (matching what lazy.nvim actually did with this config):
--   * plugins with `cmd`                -> loaded on first use of the command
--   * `lazy = true` with colors/ dir    -> loaded on `:colorscheme <name>`
--   * `event = "BufNew <pattern>"`      -> loaded on that autocmd
--   * everything else (incl. event/ft/keys) -> loaded at startup
--   * dependency-only plugins load with their first loaded parent

vim.g.mapleader = " "
vim.g.maplocalleader = " "

local M = {}

local function gh(repo)
  return "https://github.com/" .. repo
end

-- Plugins that lazy.nvim pulled in implicitly (luarocks for neorg, or
-- auto-loaded on `require` by eager plugins). Loaded at startup.
local extra = {
  "nvim-tree/nvim-web-devicons", -- required by lualine/telescope/oil
  "nvim-neorg/lua-utils.nvim", -- neorg rocks deps
  "MunifTanjim/nui.nvim",
  "nvim-neotest/nvim-nio",
  "pysan3/pathlib.nvim",
}

---@class eps.Plugin
---@field name string
---@field src? string
---@field dir? string
---@field spec table
---@field deferred boolean
---@field deps string[]
---@field loaded? boolean
---@field active? boolean

---@type table<string, eps.Plugin>
local plugins = {}
---@type string[]
local order = {}

local function repo_name(repo)
  return repo:match("[^/]+$")
end

---@param spec string|table
---@param top boolean top-level spec (not just a dependency reference)
---@return string? name
local function register(spec, top)
  if type(spec) == "string" then
    spec = { spec }
  end
  if spec.enabled == false then
    return nil
  end
  local name = spec.name or (spec[1] and repo_name(spec[1])) or (spec.dir and vim.fs.basename(spec.dir))
  local p = plugins[name]
  if not p then
    p = { name = name, spec = {}, deferred = true, deps = {} }
    plugins[name] = p
    order[#order + 1] = name
  end
  if spec[1] then
    p.src = gh(spec[1])
  end
  p.dir = p.dir or spec.dir
  -- A spec with real fields (not a bare string reference) overrides
  local has_fields = false
  for k in pairs(spec) do
    has_fields = has_fields or k ~= 1
  end
  if top or has_fields then
    p.spec = vim.tbl_extend("force", p.spec, spec)
  end
  for _, dep in ipairs(spec.dependencies or {}) do
    local dname = register(dep, false)
    if dname then
      table.insert(p.deps, dname)
    end
  end
  if top then
    local s = p.spec
    local on_event = type(s.event) == "string" and s.event:match("^BufNew (.+)$") ~= nil
    p.deferred = s.cmd ~= nil or s.lazy == true or on_event
  end
  return name
end

local function collect()
  local dir = vim.fn.stdpath("config") .. "/lua/plugins"
  local files = {}
  for file, kind in vim.fs.dir(dir) do
    if kind == "file" and file:match("%.lua$") then
      files[#files + 1] = file:sub(1, -5)
    end
  end
  table.sort(files)
  for _, file in ipairs(files) do
    local ok, mod = pcall(require, "plugins." .. file)
    if not ok then
      vim.notify("plugins." .. file .. ": " .. mod, vim.log.levels.ERROR)
    elseif type(mod) == "table" then
      if type(mod[1]) == "string" or mod.dir then
        register(mod, true)
      else
        for _, s in ipairs(mod) do
          register(s, true)
        end
      end
    end
  end
  for _, repo in ipairs(extra) do
    local name = register(repo, false)
    plugins[name].deferred = false
  end
  -- Dependencies of an eager plugin are eager too
  local function mark(name)
    for _, d in ipairs(plugins[name].deps) do
      if plugins[d].deferred then
        plugins[d].deferred = false
        mark(d)
      end
    end
  end
  for _, name in ipairs(order) do
    if not plugins[name].deferred then
      mark(name)
    end
  end
end

local function to_version(s)
  if s.branch then
    return s.branch
  end
  if s.version then
    return vim.version.range((s.version:gsub("^v", "")))
  end
  return s.tag or s.commit
end

local function plugin_path(p)
  return p.dir and vim.fs.normalize(p.dir) or (vim.fn.stdpath("data") .. "/site/pack/core/opt/" .. p.name)
end

-- Guess the Lua module of a plugin for `config = true` / `opts`, like lazy.nvim
local function main_module(p)
  if p.spec.main then
    return p.spec.main
  end
  local norm = function(s)
    return s:lower():gsub("^n?vim%-", ""):gsub("[%.%-_]n?vim$", ""):gsub("%.lua$", ""):gsub("[%.%-_]", "")
  end
  local want = norm(p.name)
  local mods = {}
  local lua_dir = plugin_path(p) .. "/lua"
  if vim.fn.isdirectory(lua_dir) == 0 then
    return nil
  end
  for entry in vim.fs.dir(lua_dir) do
    local mod = entry:gsub("%.lua$", "")
    mods[#mods + 1] = mod
    if norm(mod) == want then
      return mod
    end
  end
  return #mods == 1 and mods[1] or nil
end

local function run_config(p)
  local s = p.spec
  local opts = type(s.opts) == "table" and s.opts or {}
  if type(s.opts) == "function" then
    opts = s.opts(s, {}) or {}
  end
  if type(s.config) == "function" then
    s.config(s, opts)
  elseif s.config == true or type(s.opts) == "table" or type(s.opts) == "function" then
    local mod = main_module(p)
    if mod then
      require(mod).setup(opts)
    end
  end
end

local function safe(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    vim.notify(("pack: %s: %s"):format(what, err), vim.log.levels.ERROR)
  end
end

local stubs = {} ---@type table<string, string[]>

-- Put plugin (and deps) on 'runtimepath'
---@param p eps.Plugin
---@param startup? boolean during init.lua (plugin/ files get sourced by Nvim later)
local function activate(p, startup)
  if p.active then
    return
  end
  p.active = true
  for _, d in ipairs(p.deps) do
    activate(plugins[d], startup)
  end
  if p.dir then
    local path = plugin_path(p)
    vim.opt.rtp:append(path)
    if not startup then
      for _, f in ipairs(vim.fn.glob(path .. "/plugin/**/*.{vim,lua}", false, true)) do
        vim.cmd.source(vim.fn.fnameescape(f))
      end
    end
  else
    vim.cmd.packadd({ p.name, bang = startup, magic = { file = false } })
    if not startup then
      for _, f in ipairs(vim.fn.glob(plugin_path(p) .. "/after/plugin/**/*.{vim,lua}", false, true)) do
        vim.cmd.source(vim.fn.fnameescape(f))
      end
    end
  end
end

-- Activate and configure plugin (deps first)
---@param name string
---@param startup? boolean
function M.load(name, startup)
  local p = plugins[name]
  if not p or p.loaded then
    return
  end
  p.loaded = true
  for _, cmd in ipairs(stubs[name] or {}) do
    pcall(vim.api.nvim_del_user_command, cmd)
  end
  for _, d in ipairs(p.deps) do
    M.load(d, startup)
  end
  activate(p, startup)
  safe(name .. " config", run_config, p)
end

local function setup_triggers(p)
  local s = p.spec
  -- Commands
  local cmds = type(s.cmd) == "string" and { s.cmd } or s.cmd or {}
  stubs[p.name] = cmds
  for _, cmd in ipairs(cmds) do
    vim.api.nvim_create_user_command(cmd, function(ev)
      M.load(p.name)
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
        M.load(p.name)
        return vim.fn.getcompletion(line, "cmdline")
      end,
    })
  end
  -- Event "BufNew <pattern>"
  local pattern = type(s.event) == "string" and s.event:match("^BufNew (.+)$")
  if pattern then
    vim.api.nvim_create_autocmd("BufNew", {
      pattern = pattern,
      once = true,
      callback = function()
        M.load(p.name)
      end,
    })
  end
end

-- Colorschemes of deferred plugins load on `:colorscheme <name>`
local function setup_colorschemes()
  local colors = {} ---@type table<string, string>
  for _, name in ipairs(order) do
    local p = plugins[name]
    local colors_dir = plugin_path(p) .. "/colors"
    if p.deferred and vim.fn.isdirectory(colors_dir) == 1 then
      for file in vim.fs.dir(colors_dir) do
        colors[(file:gsub("%.%w+$", ""))] = name
      end
    end
  end
  vim.api.nvim_create_autocmd("ColorSchemePre", {
    group = vim.api.nvim_create_augroup("eps-pack-colors", { clear = true }),
    callback = function(ev)
      if colors[ev.match] then
        M.load(colors[ev.match])
      end
    end,
  })
end

-- `build` replacement: runs after install/update (once plugins are loaded)
local function setup_build_hook()
  vim.api.nvim_create_autocmd("PackChanged", {
    group = vim.api.nvim_create_augroup("eps-pack-build", { clear = true }),
    callback = function(ev)
      local name, kind = ev.data.spec.name, ev.data.kind
      local p = plugins[name]
      local build = p and p.spec.build
      if not build or (kind ~= "install" and kind ~= "update") then
        return
      end
      vim.schedule(function()
        if build:sub(1, 1) == ":" then
          if not p.loaded then
            M.load(name)
          end
          safe(name .. " build", vim.cmd, build:sub(2))
        else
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
        end
      end)
    end,
  })
end

collect()
setup_build_hook()

local specs = {}
for _, name in ipairs(order) do
  local p = plugins[name]
  if p.src then
    specs[#specs + 1] = { src = p.src, name = name, version = to_version(p.spec) }
  end
end
-- Only register on disk / install here; loading is done below
vim.pack.add(specs, { confirm = false, load = function() end })

for _, name in ipairs(order) do
  local init = plugins[name].spec.init
  if type(init) == "function" then
    safe(name .. " init", init, plugins[name].spec)
  end
end

for _, name in ipairs(order) do
  local p = plugins[name]
  if p.deferred then
    setup_triggers(p)
  end
end
setup_colorschemes()

-- 1) every eager plugin on 'runtimepath' before any config runs
local startup = vim.v.vim_did_enter == 0
for _, name in ipairs(order) do
  if not plugins[name].deferred then
    activate(plugins[name], startup)
  end
end
-- 2) configs: plain plugins first, then the ones lazy.nvim loaded on
--    event/ft/keys (they ran after all startup plugins there too)
local function triggered(p)
  return p.spec.event ~= nil or p.spec.ft ~= nil or p.spec.keys ~= nil
end
for pass = 1, 2 do
  for _, name in ipairs(order) do
    local p = plugins[name]
    if not p.deferred and triggered(p) == (pass == 2) then
      M.load(name, startup)
    end
  end
end

M.plugins = plugins
return M
