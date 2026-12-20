-- opencode.nvim: chat panel frontend for the opencode CLI/server.
-- Keys: <C-\> toggles the panel; inside it, <C-x> + key like the TUI's leader
-- (eps.opencode_keys) and <C-p> for the command palette (eps.opencode_palette).
-- Full defaults: https://github.com/sudo-tee/opencode.nvim/blob/main/docs/configuration.md

-- Only render opencode's output buffers; leave plain markdown files untouched
require("render-markdown").setup({
  anti_conceal = { enabled = false },
  file_types = { "opencode_output" },
  -- Keep list markers as a plain "-" like the opencode TUI (colour: tokyonight.lua)
  bullet = { icons = { "-" } },
})

-- opencode.nvim only registers `markdown` as the language of its buffers; start
-- treesitter highlighting there so **bold**/`code` render (render-markdown relies
-- on it for inline concealing). Scoped to opencode buffers only.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("eps-opencode-markdown", { clear = true }),
  pattern = { "opencode_output", "opencode" },
  callback = function(ev)
    pcall(vim.treesitter.start, ev.buf, "markdown")
  end,
})

-- <C-[> = previous session tab, inside the panel only.
-- Set here instead of in the plugin's keymap table: the plugin treats <C-[> and
-- <Esc> as the same key (both are "\27" raw), so it would silently skip one of
-- them. Neovim itself keeps them apart when the terminal supports it (Rex does).
-- Because of that same check, <Esc> ("close", the plugin default) is set here
-- too, so it survives no matter which of the two gets mapped first.
-- Input buffer: also in insert mode, so one press switches tabs while typing
-- (before, the first press only left insert mode). A raw ESC byte also matches
-- a lone <C-[> mapping, so insert-mode <Esc> is mapped to itself: an exact
-- <Esc> mapping wins over <C-[> for a plain Esc, which keeps leaving insert mode.
vim.api.nvim_create_autocmd("BufEnter", {
  group = vim.api.nvim_create_augroup("eps-opencode-tabs", { clear = true }),
  callback = function(ev)
    local ft = vim.bo[ev.buf].filetype
    if ft == "opencode" or ft == "opencode_output" then
      local prev_tab = function()
        require("opencode.api").prev_session_tab()
      end
      vim.keymap.set("n", "<Esc>", function()
        require("opencode.api").close()
      end, { buf = ev.buf, silent = true, desc = "Close Opencode windows" })
      vim.keymap.set("n", "<C-[>", prev_tab, { buf = ev.buf, silent = true, desc = "Previous session tab" })
      if ft == "opencode" then
        vim.keymap.set("i", "<Esc>", "<Esc>", { buf = ev.buf, silent = true, desc = "Leave insert mode" })
        vim.keymap.set("i", "<C-[>", prev_tab, { buf = ev.buf, silent = true, desc = "Previous session tab" })
      end
    end
  end,
})

-- Input window: Shift/Alt+Enter insert a line break (Enter submits, see below).
-- Fed with "n" (no remap) so the line break never triggers the submit mapping,
-- and "i" (front of the queue) so it lands before keys typed right after it.
local function newline()
  local key = vim.api.nvim_get_mode().mode:sub(1, 1) == "i" and "<CR>" or "o"
  vim.api.nvim_feedkeys(vim.keycode(key), "ni", false)
end

-- No <leader>o* keys anywhere: outside the panel only <C-\> (toggle) is mapped;
-- inside it the TUI-style <C-x> leader and <C-p> palette replace them. Turning
-- off every <leader>o* default (instead of listing them) also covers ones a
-- plugin update adds.
local keymap = {
  editor = {
    -- Fast show/hide of the panel (normal mode; <C-\><C-n> in :terminal unaffected)
    ["<C-\\>"] = { "toggle", mode = { "n" }, desc = "Opencode: toggle panel" },
  },
  output_window = {},
  input_window = {},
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

-- Like the TUI's ctrl+x leader: <C-x>l sessions, <C-x>m models, ... (eps.opencode_keys)
local keys = require("eps.opencode_keys")

require("opencode").setup({
  preferred_picker = "telescope",
  -- New tabs / a fresh panel start in the plan agent (resumed sessions keep their own)
  default_mode = "plan",
  keymap = {
    editor = keymap.editor,
    output_window = vim.tbl_extend("force", keymap.output_window, keys.panel_keymaps({ "n" }), {
      -- On a "+ 1 edit, 2 thoughts" summary line: expand/collapse its steps
      ["<CR>"] = {
        function()
          if not require("eps.opencode_summary").toggle_at_cursor() then
            require("opencode.api").jump_to_target_at_cursor()
          end
        end,
        desc = "Toggle step summary / jump to target at cursor",
      },
      ["za"] = {
        function()
          if not require("eps.opencode_summary").toggle_at_cursor() then
            pcall(vim.cmd, "normal! za")
          end
        end,
        desc = "Toggle step summary / fold",
      },
      -- No Alt (<M-…>) keys: Option doesn't reach nvim in this terminal
      ["<M-i>"] = false,
      ["<M-r>"] = false,
      -- Like the TUI: Shift+Tab switches agent (build <-> plan)
      ["<S-Tab>"] = { "switch_mode", mode = { "n" }, desc = "Switch agent (build/plan)" },
      -- Like the TUI's Ctrl+P: floating list of all opencode keymaps
      ["<C-p>"] = {
        function()
          require("eps.opencode_palette").open()
        end,
        mode = { "n" },
        desc = "Opencode keymap palette",
      },
      -- Like the TUI's Ctrl+T: cycle model variant (thinking effort)
      ["<C-t>"] = { "cycle_variant", mode = { "n" }, desc = "Cycle model variant (thinking effort)" },
      -- Session tabs: <C-]> next here; <C-[> previous is set below (eps-opencode-tabs)
      ["<C-]>"] = { "next_session_tab", mode = { "n" }, desc = "Next session tab" },
    }),
    -- <C-x> keys in insert mode too (like typing ctrl+x m in the TUI prompt)
    input_window = vim.tbl_extend("force", keymap.input_window, keys.panel_keymaps({ "n", "i" }), {
      -- Like the TUI: Enter sends, Shift/Alt+Enter add a new line. Lowercase
      -- "<cr>"/"<S-cr>" on purpose: same table keys as the plugin's defaults,
      -- so these replace them instead of both being merged in.
      -- defer_to_completion: with a completion menu open, Enter picks the item.
      ["<cr>"] = {
        "submit_input_prompt",
        mode = { "n", "i" },
        desc = "Submit prompt",
        defer_to_completion = true,
      },
      ["<S-cr>"] = { newline, mode = { "n", "i" }, desc = "New line" },
      -- Mapped so Neovim doesn't split Alt+Enter into <Esc><CR> (= submit)
      ["<M-cr>"] = { newline, mode = { "n", "i" }, desc = "New line" },
      ["<S-Tab>"] = {
        "switch_mode",
        mode = { "n", "i" },
        desc = "Switch agent (build/plan)",
        defer_to_completion = true,
      },
      ["<C-p>"] = {
        function()
          require("eps.opencode_palette").open()
        end,
        mode = { "n", "i" },
        desc = "Opencode keymap palette",
        defer_to_completion = true,
      },
      ["<C-t>"] = {
        "cycle_variant",
        mode = { "n", "i" },
        desc = "Cycle model variant (thinking effort)",
        defer_to_completion = true,
      },
      -- Insert mode too, so one press works while typing a prompt
      ["<C-]>"] = { "next_session_tab", mode = { "n", "i" }, desc = "Next session tab" },
      ["<M-i>"] = false,
      ["<M-r>"] = false,
      ["<M-m>"] = false,
      ["<M-v>"] = false,
    }),
  },
  ui = {
    -- Panel takes 70% of the editor; hide/show it with <C-\> (toggle)
    window_width = 0.70,
    output = {
      -- Like the TUI: no repeated "BUILD model" header for each step
      compact_assistant_headers = "hidden",
      tools = {
        -- Like the opencode TUI: tool calls and thoughts are hidden and
        -- summarised as "+ 1 edit, 2 thoughts" (see eps.opencode_summary).
        -- "Toggle tool output" / "Toggle thinking" in the <C-p> palette show
        -- the full step-by-step view again.
        show_output = false,
        show_reasoning_output = false,
      },
    },
  },
  debug = { show_ids = false }, -- no [msg_...] ids in headers
  hooks = {
    -- Footer shows "claude-agent · Claude Opus 5.5" instead of the raw id
    on_footer_render = function(segments)
      return require("eps.opencode_model").footer_hook(segments)
    end,
    -- Keep the sidebar's "Modified Files" list current
    on_file_edited = function(file)
      require("eps.opencode_sidebar").on_file_edited(file)
    end,
    on_done_thinking = function(session)
      require("eps.opencode_sidebar").on_done_thinking(session)
    end,
  },
  -- Don't attach the file/diagnostics of whatever buffer is open; only what is
  -- added explicitly (@ mentions, visual selection) goes with the prompt
  context = {
    current_file = { enabled = false },
    diagnostics = { enabled = false },
  },
})

-- /new opens a new session tab (like <C-x>n) instead of replacing the current
-- tab's session. The plugin refuses to register a command over a builtin, but
-- typed, picked and palette slash commands all read this one shared table.
-- "session tab [title]" = :Opencode session tab.
do
  local def = require("opencode.commands.slash").get_builtin_command_definitions()["/new"]
  if def then
    def.preset_args = { "tab" }
    def.cmd_str = "session tab"
    def.desc = "New session tab"
  end
end

require("eps.opencode_summary").setup()
require("eps.opencode_model").setup() -- model display names (with version) in headers
require("eps.opencode_picker").setup() -- <C-x>l: no preview, confirm before delete
require("eps.opencode_sidebar").setup() -- right sidebar: context, MCP, LSP, modified files
require("eps.opencode_drop").setup() -- image dragged from Finder -> attachment (like the TUI)

-- Workaround for a plugin bug: while a session streams, the renderer's line
-- records can drift past the end of the output buffer. Focusing the output
-- window then draws the "⋮ [R]evert [C]opy [F]ork" hint on a line that doesn't
-- exist and errors ("contextual_actions.lua: Invalid 'line': out of range").
-- Skip such hints and re-render once from cache, which rebuilds the line
-- records so hints and line lookups are correct again.
do
  local ca = require("opencode.ui.contextual_actions")
  local show = ca.show_contextual_actions_menu
  local last_resync = 0
  ca.show_contextual_actions_menu = function(buf, actions)
    if actions and vim.api.nvim_buf_is_valid(buf) then
      local n = vim.api.nvim_buf_line_count(buf)
      local valid = vim.tbl_filter(function(a)
        return not a.display_line or (a.display_line >= 0 and a.display_line < n)
      end, actions)
      if #valid < #actions then
        actions = valid
        -- At most once per 2s, so a state that stays stale can't loop
        local now = vim.uv.now()
        if now - last_resync > 2000 then
          last_resync = now
          vim.schedule(function()
            pcall(require("opencode.ui.ui").render_output_from_cache)
          end)
        end
      end
    end
    return show(buf, actions)
  end
end

-- Hide one harmless warning: sending a prompt while the agent is still working
-- merges it into the running turn, and the plugin then can't match replies to
-- prompts ("Prompt result is unknown: ... multiple inputs delivered in one
-- execution"). The message is still delivered. It stays in the plugin's log
-- file (if logging is enabled); every other opencode notification is untouched.
do
  local log = require("opencode.log")
  local notify = log.notify
  log.notify = function(msg, level)
    if type(msg) == "string" and msg:find("multiple inputs delivered in one execution", 1, true) then
      pcall(log.warn, "%s", msg)
      return
    end
    return notify(msg, level)
  end
end
