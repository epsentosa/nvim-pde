-- <C-p> keymap palette for the opencode panel, like the opencode TUI's Ctrl+P.
--
-- A centered floating Telescope picker listing every active opencode.nvim
-- keymap (global, output window, input window) with its description. Picking
-- an entry presses that key in the right window: global keys in the code
-- window, input/output keys in the panel window they belong to. So it behaves
-- exactly like pressing the key yourself, including custom mappings.
-- Keymaps are read from the plugin's resolved config, so changes in
-- lua/plugins/opencode.lua show up automatically.

local M = {}

local groups = {
  { key = "editor", scope = "global" },
  { key = "output_window", scope = "output" },
  { key = "input_window", scope = "input" },
}

local function modes_of(entry, default)
  local m = entry.mode or default
  return type(m) == "table" and m or { m }
end

local function has_mode(modes, mode)
  return vim.tbl_contains(modes, mode)
end

--- All active keymaps as palette items.
local function collect()
  local keymap = require("opencode.config").keymap or {}
  local items = {}
  for _, g in ipairs(groups) do
    local default = g.key == "editor" and { "n", "v" } or { "n" }
    for lhs, entry in pairs(keymap[g.key] or {}) do
      if type(entry) == "table" and lhs:lower() ~= "<c-p>" then
        local modes = modes_of(entry, default)
        local name = type(entry[1]) == "string" and entry[1] or "custom"
        table.insert(items, {
          lhs = lhs,
          desc = entry.desc or name:gsub("_", " "),
          scope = g.scope,
          -- insert-only keys (e.g. @, /, #) must be typed in insert mode
          insert = not has_mode(modes, "n") and has_mode(modes, "i"),
        })
      end
    end
  end
  -- Keys mapped outside the plugin's keymap table (see lua/plugins/opencode.lua).
  -- Run via fn: a fed <C-[> would arrive as a plain <Esc> byte.
  table.insert(items, {
    lhs = "<C-[>",
    desc = "Previous session tab",
    scope = "output",
    fn = function()
      require("opencode.api").prev_session_tab()
    end,
  })
  table.sort(items, function(a, b)
    if a.scope ~= b.scope then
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

--- Press `item.lhs` in its window.
local function run(item)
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
    vim.schedule(function()
      vim.api.nvim_feedkeys(keys, "m", false)
    end)
  else
    vim.cmd.stopinsert()
    vim.schedule(function()
      vim.api.nvim_feedkeys(keys, "m", false)
    end)
  end
end

function M.open()
  local ok = pcall(require, "telescope")
  if not ok then
    return
  end
  vim.cmd.stopinsert()

  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config").values
  local actions = require("telescope.actions")
  local action_state = require("telescope.actions.state")
  local entry_display = require("telescope.pickers.entry_display")

  local items = collect()
  local key_w = 6
  for _, it in ipairs(items) do
    key_w = math.max(key_w, vim.fn.strdisplaywidth(it.lhs))
  end
  local displayer = entry_display.create({
    separator = "  ",
    items = { { width = key_w }, { remaining = true }, { width = 6 } },
  })

  pickers
    .new(require("telescope.themes").get_dropdown({ previewer = false, layout_config = { width = 0.5 } }), {
      prompt_title = "Opencode keymaps",
      finder = finders.new_table({
        results = items,
        entry_maker = function(it)
          return {
            value = it,
            ordinal = it.desc .. " " .. it.lhs .. " " .. it.scope,
            display = function(e)
              return displayer({
                { e.value.lhs, "TelescopeResultsIdentifier" },
                e.value.desc,
                { e.value.scope, "TelescopeResultsComment" },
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

return M
