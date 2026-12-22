-- opencode.nvim (epsentosa fork): chat panel frontend for the opencode CLI/server.
-- The TUI-style layer (<C-x> leader keys, <C-p> palette, sidebar, step
-- summaries, model names, image drop, output fixes) is the fork's opencode.tui
-- recipe; this file only holds personal preferences on top of it.
-- Keys: <C-\> toggles the panel; inside it, <C-x> + key like the TUI's leader.

-- Only render opencode's output buffers; leave plain markdown files untouched
require("render-markdown").setup({
  anti_conceal = { enabled = false },
  file_types = { "opencode_output" },
  -- Keep list markers as a plain "-" like the opencode TUI (colour: tokyonight.lua)
  bullet = { icons = { "-" } },
})

-- No <leader>o* keys anywhere: outside the panel only <C-\> (toggle) is mapped;
-- inside it the TUI-style <C-x> leader and <C-p> palette replace them. Turning
-- off every <leader>o* default (instead of listing them) also covers ones a
-- plugin update adds.
local keymap = {
  editor = {
    -- Fast show/hide of the panel (normal mode; <C-\><C-n> in :terminal unaffected)
    ["<C-\\>"] = { "toggle", mode = { "n" }, desc = "Opencode: toggle panel" },
  },
  -- No Alt (<M-…>) keys: Option doesn't reach nvim in this terminal.
  -- <esc> doesn't close the panel (also turns off opencode.tui's <Esc> close in
  -- the panel and sidebar); only <C-\> hides it.
  output_window = { ["<M-i>"] = false, ["<M-r>"] = false, ["<esc>"] = false },
  input_window = {
    ["<M-i>"] = false, ["<M-r>"] = false, ["<M-m>"] = false, ["<M-v>"] = false,
    ["<esc>"] = false,
    -- <C-\> also hides the panel while typing (input buffer only, so
    -- <C-\><C-n>/<C-\><C-o> keep working everywhere else); leave insert
    -- first or you'd land in insert mode in the code buffer
    ["<C-\\>"] = {
      function()
        vim.cmd.stopinsert()
        require("opencode.api").toggle()
      end,
      mode = { "i" },
      desc = "Opencode: toggle panel",
    },
    -- Enter sends and drops to normal mode (the recipe's Enter stays in insert).
    -- An empty prompt sends nothing, so stay in insert then.
    -- defer_to_completion: with a completion menu open, Enter still picks the item.
    ["<cr>"] = {
      function()
        local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
        if vim.trim(text) ~= "" then
          vim.cmd.stopinsert()
        end
        require("opencode.api").submit_input_prompt()
      end,
      mode = { "n", "i" },
      desc = "Submit prompt",
      defer_to_completion = true,
    },
    -- Type a literal ~ (default opens the file picker; @ already mentions files)
    ["~"] = false,
  },
}
for group, maps in pairs(require("opencode.config").defaults.keymap) do
  if keymap[group] then
    for lhs in pairs(maps) do
      if lhs:find("^<[lL]eader>o") then
        keymap[group][lhs] = false
      end
    end
  end
end

-- Sounds like the TUI's "attention" setting (~/.config/opencode/cli.json).
-- Set a sound to false to mute it.
local sounds = { done = "Glass", permission = "Ping", question = "Ping" }
local volume = 0.4

local last_played = {}
local function play(kind, key)
  local now = vim.uv.now()
  key = kind .. (key or "")
  -- One finished run can fire the done hook twice
  if not sounds[kind] or (last_played[key] and now - last_played[key] < 2000) then
    return
  end
  last_played[key] = now
  local file = "/System/Library/Sounds/" .. sounds[kind] .. ".aiff"
  pcall(vim.system, { "afplay", "-v", tostring(volume), file })
end

-- The done hook also fires for subagents and for sessions running elsewhere
-- (the native TUI plays its own sound); only sessions in a panel tab count.
local function in_panel_tab(session)
  for _, tab in ipairs(require("opencode.state.session_tabs").all()) do
    if tab.active_session and tab.active_session.id == session.id then
      return true
    end
  end
  return false
end

require("opencode").setup({
  recipes = { "opencode.tui" },
  -- Features of the opencode.tui recipe: false turns one off together with its
  -- keys, <C-p> entries and slash commands (restart nvim after changing)
  tui = {
    leader_keys = true, -- all <C-x> keys
    palette = true, -- <C-p> command palette
    sidebar = true, -- context / MCP / LSP / modified files (<C-x>b)
    summary = true, -- "+ 1 edit, 2 thoughts" lines for hidden steps
    model_names = true, -- "provider · Model Name" in headers and footer
    session_picker = true, -- no preview, confirm before delete
    image_drop = true, -- images dragged onto the panel become attachments
    output_fixes = true, -- drift self-heal, markdown highlighting
    new_in_tab = true, -- /new opens a new session tab
    queue = true, -- <C-x><CR> queue prompt, <C-x>q manage queue
    shell = true, -- !cmd runs in the session (false: locally in nvim)
    background = true, -- <C-b> in the input: running tools to background
    recent_models = true, -- <F2> / <S-F2> cycle recent models
    reload = true, -- /reload server configuration
    copy_session = true, -- copy transcript / session ID (palette)
  },
  preferred_picker = "telescope",
  -- New tabs / a fresh panel start in the plan agent (resumed sessions keep their own)
  default_mode = "plan",
  keymap = keymap,
  ui = {
    -- Panel takes 70% of the editor; hide/show it with <C-\> (toggle)
    window_width = 0.70,
    -- First <C-\> starts on an empty session; old ones stay in <C-x>l
    restore_tabs_on_startup = false,
    output = {
      -- Like the TUI: no repeated "BUILD model" header for each step
      compact_assistant_headers = "hidden",
      tools = {
        -- Like the opencode TUI: tool calls and thoughts are hidden and
        -- summarised as "+ 1 edit, 2 thoughts" (opencode.tui.summary).
        -- "Toggle tool output" / "Toggle thinking" in the <C-p> palette show
        -- the full step-by-step view again.
        show_output = false,
        show_reasoning_output = false,
      },
    },
  },
  hooks = {
    on_done_thinking = function(session)
      if in_panel_tab(session) then
        play("done", session.id)
      end
    end,
    on_permission_requested = function() play("permission") end,
    on_question_asked = function() play("question") end,
  },
  debug = { show_ids = false }, -- no [msg_...] ids in headers
  -- Don't attach the file/diagnostics of whatever buffer is open; only what is
  -- added explicitly (@ mentions, visual selection) goes with the prompt
  context = {
    current_file = { enabled = false },
    diagnostics = { enabled = false },
  },
})
