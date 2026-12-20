-- <C-p> command palette for the opencode panel, like the opencode TUI's Ctrl+P.
--
-- A centered floating Telescope picker listing every opencode command (the
-- plugin's built-in slash commands, custom/user commands and server skills)
-- plus every active opencode.nvim keymap (global, output window, input
-- window). A command that also has a key shows that key next to it.
--
-- Picking an entry:
--   * command without arguments: runs it right away (e.g. /new, /models)
--   * command that takes arguments (/review, user commands, skills): puts
--     "/name " in the input window so the arguments can be typed, then Enter
--   * keymap: presses that key in the right window (global keys in the code
--     window, input/output keys in the panel window they belong to), so it
--     behaves exactly like pressing the key yourself, including custom maps.
-- Keymaps are read from the plugin's resolved config and commands from the
-- plugin itself, so changes in lua/plugins/opencode.lua show up automatically.

local M = {}

local groups = {
  { key = "editor", scope = "global" },
  { key = "output_window", scope = "output" },
  { key = "input_window", scope = "input" },
}

-- Keymap actions whose name doesn't follow the slash command's
-- "<command> <args>" / "<arg>_<command>" pattern.
local aliases = {
  ["/new"] = "open_input_new_session",
  ["/models"] = "configure_provider",
  ["/variant"] = "configure_variant",
  ["/history"] = "select_history",
  ["/child-sessions"] = "navigate_session_tree child picker",
}

-- Clearer titles for built-in commands whose plugin description is generic
-- (all "session ..." commands share "Manage sessions and Opencode panel tabs").
local titles = {
  ["/new"] = "New session",
  ["/sessions"] = "Switch session",
  ["/rename"] = "Rename session",
  ["/share"] = "Share session",
  ["/unshare"] = "Unshare session",
  ["/compact"] = "Compact session (summarize)",
  ["/agents_init"] = "Create/update AGENTS.md",
  ["/child-sessions"] = "Select child session",
  ["/agent"] = "Switch agent",
  ["/help"] = "Help",
}

--- First sentence of a (possibly long) description, at most 90 chars.
local function short(desc)
  desc = vim.trim((desc or ""):gsub("%s+", " "))
  local first = desc:match("^(.-%.)%s") or desc
  if vim.fn.strchars(first) > 90 then
    first = vim.fn.strcharpart(first, 0, 89) .. "…"
  end
  return first
end

-- Sort order of the kinds of entry
local rank = { command = 1, keymap = 2, custom = 3, skill = 4 }

local function modes_of(entry, default)
  local m = entry.mode or default
  return type(m) == "table" and m or { m }
end

local function has_mode(modes, mode)
  return vim.tbl_contains(modes, mode)
end

--- "name arg1 arg2" for a keymap entry, to match it with a slash command.
local function keymap_signature(entry)
  local name = entry[1]
  local args = entry[2]
  if type(args) == "table" and #args > 0 then
    return name .. " " .. table.concat(args, " ")
  elseif type(args) == "string" then
    return name .. " " .. args
  end
  return name
end

--- Keymap signatures a built-in slash command answers to.
local function command_signatures(slash_cmd, def)
  local sigs = {}
  if aliases[slash_cmd] then
    table.insert(sigs, aliases[slash_cmd])
  end
  local name, preset = def.command_name, def.preset_args or {}
  if type(name) == "string" then
    table.insert(sigs, #preset > 0 and (name .. " " .. table.concat(preset, " ")) or name)
    if #preset == 1 then
      table.insert(sigs, preset[1] .. "_" .. name) -- session select -> select_session
    end
  end
  return sigs
end

--- All active keymaps as palette items.
local function collect_keymaps()
  local keymap = require("opencode.config").keymap or {}
  local items = {}
  local global = {} -- "lhs\0desc" of global keys, to skip panel copies of them
  for _, g in ipairs(groups) do
    local default = g.key == "editor" and { "n", "v" } or { "n" }
    for lhs, entry in pairs(keymap[g.key] or {}) do
      local id = lhs .. "\0" .. tostring(type(entry) == "table" and entry.desc)
      if g.key == "editor" then
        global[id] = true
      end
      if type(entry) == "table" and lhs:lower() ~= "<c-p>" and (g.key == "editor" or not global[id]) then
        local modes = modes_of(entry, default)
        local name = type(entry[1]) == "string" and entry[1] or "custom"
        table.insert(items, {
          kind = "keymap",
          lhs = lhs,
          desc = entry.desc or name:gsub("_", " "),
          scope = g.scope,
          signature = type(entry[1]) == "string" and keymap_signature(entry) or nil,
          -- insert-only keys (e.g. @, /, #) must be typed in insert mode
          insert = not has_mode(modes, "n") and has_mode(modes, "i"),
        })
      end
    end
  end
  -- Keys mapped outside the plugin's keymap table (see lua/plugins/opencode.lua).
  -- Run via fn: a fed <C-[> would arrive as a plain <Esc> byte.
  table.insert(items, {
    kind = "keymap",
    lhs = "<C-[>",
    desc = "Previous session tab",
    scope = "output",
    fn = function()
      require("opencode.api").prev_session_tab()
    end,
  })
  return items
end

--- Palette items for the commands returned by the plugin (or only the
--- built-in ones when `commands` is nil, e.g. the server isn't reachable).
local function collect_commands(commands)
  local slash = require("opencode.commands.slash")
  local builtin = slash.get_builtin_command_definitions()
  local items = {}

  if not commands then
    commands = {}
    for slash_cmd, def in pairs(builtin) do
      table.insert(commands, {
        slash_cmd = slash_cmd,
        desc = def.desc,
        args = def.args,
        fn = function(args)
          return slash.execute_builtin(slash_cmd, args)
        end,
      })
    end
  end

  local seen = {}
  for _, cmd in ipairs(commands) do
    if cmd.slash_cmd and not seen[cmd.slash_cmd] then
      seen[cmd.slash_cmd] = true
      local def = builtin[cmd.slash_cmd]
      table.insert(items, {
        kind = def and "command" or "custom",
        slash = cmd.slash_cmd,
        desc = titles[cmd.slash_cmd] or short(cmd.desc or cmd.slash_cmd),
        args = cmd.args == true,
        fn = cmd.fn,
        signatures = def and command_signatures(cmd.slash_cmd, def) or {},
      })
    end
  end
  return items
end

--- Mark skills (they come from the server, not from commands/user config).
local function mark_skills(items, skill_names)
  for _, it in ipairs(items) do
    if it.kind == "custom" and skill_names[it.slash] then
      it.kind = "skill"
    end
  end
end

--- Commands + keymaps; keymaps that run a listed command are folded into it.
local function build(command_items)
  local keymaps = collect_keymaps()
  local by_sig = {}
  for _, km in ipairs(keymaps) do
    if km.signature then
      by_sig[km.signature] = by_sig[km.signature] or {}
      table.insert(by_sig[km.signature], km)
    end
  end

  local folded = {}
  for _, cmd in ipairs(command_items) do
    local keys = {}
    for _, sig in ipairs(cmd.signatures) do
      for _, km in ipairs(by_sig[sig] or {}) do
        if not folded[km] then
          folded[km] = true
          if not vim.tbl_contains(keys, km.lhs) then
            table.insert(keys, km.lhs)
          end
        end
      end
    end
    cmd.lhs = table.concat(keys, " ")
    cmd.scope = cmd.kind == "skill" and "skill" or "cmd"
  end

  local items = vim.list_extend({}, command_items)
  for _, km in ipairs(keymaps) do
    if not folded[km] then
      table.insert(items, km)
    end
  end

  table.sort(items, function(a, b)
    if rank[a.kind] ~= rank[b.kind] then
      return rank[a.kind] < rank[b.kind]
    end
    if a.kind == "keymap" and a.scope ~= b.scope then
      return a.scope < b.scope
    end
    return a.desc < b.desc
  end)
  return items
end

local function valid(win)
  return type(win) == "number" and vim.api.nvim_win_is_valid(win)
end

--- Window to press a key in, per scope.
local function target_win(scope)
  local state = require("opencode.state")
  local windows = state.windows or {}
  if scope == "input" then
    return windows.input_win
  elseif scope == "output" then
    return windows.output_win
  end
  -- global: the code window the panel was opened from, else any non-panel window
  local ok, win = pcall(function()
    return state.last_code_win_before_opencode
  end)
  if ok and valid(win) then
    return win
  end
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    local ft = vim.bo[vim.api.nvim_win_get_buf(w)].filetype
    local cfg = vim.api.nvim_win_get_config(w)
    if not ft:match("^opencode") and cfg.relative == "" then
      return w
    end
  end
end

--- Put "/name " in the input window, cursor at the end in insert mode.
local function prefill(text)
  local state = require("opencode.state")
  local input = require("opencode.ui.input_window")
  local windows = state.windows
  if not (windows and valid(windows.input_win)) then
    pcall(require("opencode.api").open_input)
  end
  vim.schedule(function()
    input.set_content(text)
    input.focus_input()
    local win = (state.windows or {}).input_win
    if valid(win) then
      vim.api.nvim_set_current_win(win)
      vim.api.nvim_win_set_cursor(win, { 1, #text })
      vim.cmd.startinsert({ bang = true })
    end
  end)
end

--- Run a command item.
local function run_command(item)
  vim.cmd.stopinsert()
  if item.args then
    prefill(item.slash .. " ")
    return
  end
  vim.schedule(function()
    local ok, err = pcall(item.fn, {})
    if not ok then
      vim.notify("opencode " .. item.slash .. ": " .. tostring(err), vim.log.levels.ERROR)
    end
  end)
end

--- Press `item.lhs` in its window.
local function run_keymap(item)
  local win = target_win(item.scope)
  if valid(win) then
    vim.api.nvim_set_current_win(win)
  end
  if item.fn then
    vim.cmd.stopinsert()
    vim.schedule(item.fn)
    return
  end
  local leader = vim.g.mapleader or "\\"
  local lhs = item.lhs:gsub("<[lL]eader>", function()
    return leader == " " and "<Space>" or leader
  end)
  local keys = vim.keycode(lhs)
  if item.insert then
    vim.cmd.startinsert()
  else
    vim.cmd.stopinsert()
  end
  vim.schedule(function()
    vim.api.nvim_feedkeys(keys, "m", false)
  end)
end

local function run(item)
  if item.kind == "keymap" then
    run_keymap(item)
  else
    run_command(item)
  end
end

local function show(items)
  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local entry_display = require("telescope.pickers.entry_display")

  local slash_w, key_w = 4, 4
  for _, it in ipairs(items) do
    slash_w = math.max(slash_w, vim.fn.strdisplaywidth(it.slash or ""))
    key_w = math.max(key_w, vim.fn.strdisplaywidth(it.lhs or ""))
  end
  slash_w = math.min(slash_w, 24)
  key_w = math.min(key_w, 20)
  local displayer = entry_display.create({
    separator = "  ",
    items = { { remaining = true }, { width = slash_w }, { width = key_w }, { width = 6 } },
  })

  pickers
    .new(require("telescope.themes").get_dropdown({ previewer = false, layout_config = { width = 0.6 } }), {
      prompt_title = "Opencode commands",
      finder = finders.new_table({
        results = items,
        entry_maker = function(it)
          return {
            value = it,
            ordinal = table.concat({ it.desc, it.slash or "", it.lhs or "", it.scope or "" }, " "),
            display = function(e)
              local v = e.value
              return displayer({
                v.desc .. (v.args and " …" or ""),
                { v.slash or "", "TelescopeResultsFunction" },
                { v.lhs or "", "TelescopeResultsIdentifier" },
                { v.scope or "", "TelescopeResultsComment" },
              })
            end,
          }
        end,
      }),
      sorter = conf.generic_sorter({}),
      attach_mappings = function(prompt_bufnr)
        actions.select_default:replace(function()
          local selection = action_state.get_selected_entry()
          actions.close(prompt_bufnr)
          if selection then
            vim.schedule(function()
              run(selection.value)
            end)
          end
        end)
        return true
      end,
    })
    :find()
end

--- Skill names: whatever isn't built-in, a registered or a user command.
local function skill_set(commands, user)
  local names = {}
  local builtin = require("opencode.commands.slash").get_builtin_command_definitions()
  local custom = require("opencode.services.slash_registry").list()
  user = type(user) == "table" and user or {}
  for _, cmd in ipairs(commands or {}) do
    local name = cmd.slash_cmd and cmd.slash_cmd:sub(2)
    if name and not builtin[cmd.slash_cmd] and not custom[name] and not user[name] then
      names[cmd.slash_cmd] = true
    end
  end
  return names
end

--- Promise of { commands, user_commands } from the plugin/server.
local fetch = function()
  local Promise = require("opencode.promise")
  return Promise.async(function()
    local commands = require("opencode.commands.slash").get_commands():await()
    local ok, user = pcall(function()
      return require("opencode.config_file").get_user_commands(vim.fn.getcwd()):await()
    end)
    return { commands = commands, user = ok and user or nil }
  end)()
end

function M.open()
  if not pcall(require, "telescope") then
    return
  end
  vim.cmd.stopinsert()

  -- Commands come from the server (user commands, skills); open with only the
  -- built-in ones if it doesn't answer quickly.
  local opened = false
  local function open_with(result)
    if opened then
      return
    end
    opened = true
    local commands = result and result.commands
    local command_items = collect_commands(commands)
    if commands then
      mark_skills(command_items, skill_set(commands, result.user))
    end
    show(build(command_items))
  end

  local ok, promise = pcall(fetch)
  if not ok or not promise then
    open_with(nil)
    return
  end
  promise
    :and_then(function(result)
      vim.schedule(function()
        open_with(result)
      end)
    end)
    :catch(function()
      vim.schedule(function()
        open_with(nil)
      end)
    end)
  vim.defer_fn(function()
    open_with(nil)
  end, 1500)
end

return M
