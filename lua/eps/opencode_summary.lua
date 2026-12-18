-- TUI-style compact output for opencode.nvim.
--
-- While tool output / reasoning output are hidden (config.ui.output.tools.
-- show_output / show_reasoning_output = false), tool calls, thoughts and patches
-- are not rendered at all. Instead the next assistant text gets one summary line
-- such as "+ 1 edit, 2 thoughts, 1 read", like the opencode TUI.
-- <leader>ott / <leader>otr (toggle tool / reasoning output) bring the full
-- step-by-step view back.
--
-- Implemented by wrapping formatter.format_part (the renderer calls it through
-- the module table), so the plugin itself is untouched.

local M = {}

-- Tool name -> summary category (singular, plural)
local categories = {
  bash = { "command", "commands" },
  read = { "read", "reads" },
  edit = { "edit", "edits" },
  write = { "edit", "edits" },
  apply_patch = { "edit", "edits" },
  patch = { "edit", "edits" },
  multiedit = { "edit", "edits" },
  task = { "agent", "agents" },
}
local thought = { "thought", "thoughts" }
local tool = { "tool", "tools" }

-- Tools that need user interaction stay visible
local always_show = { question = true }

local function tools_cfg()
  return require("opencode.config").ui.output.tools
end

---@return table|nil category when the part is hidden
local function hidden_category(part)
  local cfg = tools_cfg()
  if part.kind == "reasoning" then
    return not cfg.show_reasoning_output and thought or nil
  end
  if part.kind == "tool" and not always_show[part.name] then
    return not cfg.show_output and (categories[part.name] or tool) or nil
  end
  if part.kind == "patch" then
    return not cfg.show_output and categories.patch or nil
  end
end

local function is_text(part)
  return part.kind == "text" and part.text and vim.trim(part.text) ~= ""
end

--- Count the hidden parts between the previous text/user message and `part`.
---@return string|nil summary
local function summary_before(part, message)
  local ok, contexts = pcall(require, "opencode.ui.renderer.ctx")
  local entries = ok and contexts.current().entries or nil
  if not entries then
    return nil
  end

  local msg_idx
  for i = #entries, 1, -1 do
    if entries[i].id == message.id then
      msg_idx = i
      break
    end
  end
  if not msg_idx then
    return nil
  end

  local counts, order = {}, {}
  local function count(cat)
    local key = cat[1]
    if not counts[key] then
      counts[key] = { n = 0, cat = cat }
      table.insert(order, key)
    end
    counts[key].n = counts[key].n + 1
  end

  -- Walk backwards: this message's earlier parts, then earlier assistant messages
  local started = false
  for i = msg_idx, 1, -1 do
    local entry = entries[i]
    if entry.kind ~= "assistant" then
      break
    end
    local content = entry.content or {}
    for j = #content, 1, -1 do
      local p = content[j]
      if i == msg_idx and not started then
        if p == part or (p.id and p.id == part.id) then
          started = true
        end
      elseif is_text(p) then
        goto done
      else
        local cat = hidden_category(p)
        if cat then
          count(cat)
        end
      end
    end
    started = true
  end
  ::done::

  if #order == 0 then
    return nil
  end
  -- Reverse to first-seen order
  local chunks = {}
  for k = #order, 1, -1 do
    local c = counts[order[k]]
    table.insert(chunks, string.format("%d %s", c.n, c.n == 1 and c.cat[1] or c.cat[2]))
  end
  return "+ " .. table.concat(chunks, ", ")
end

function M.setup()
  local formatter = require("opencode.ui.formatter")
  if formatter._eps_summary then
    return
  end
  formatter._eps_summary = true

  local Output = require("opencode.ui.output")
  local format_part = formatter.format_part

  formatter.format_part = function(part, message, is_last_part, context)
    if not (message and message.kind == "assistant" and part) then
      return format_part(part, message, is_last_part, context)
    end

    -- Hidden step: render nothing (keep a message-level error visible)
    if hidden_category(part) then
      local output = Output.new()
      if is_last_part and message.error then
        local err = message.error.message or message.error.type or vim.inspect(message.error)
        formatter._format_callout(output, "ERROR", err)
        output:add_empty_line()
      end
      return output
    end

    local output = format_part(part, message, is_last_part, context)
    if is_text(part) then
      local ok, summary = pcall(summary_before, part, message)
      if ok and summary then
        -- Virtual lines above the reply: no buffer lines shift, so the
        -- plugin's folds/actions/targets stay valid
        output:add_extmark(0, {
          virt_lines = { { { summary, "OpencodeHint" } }, { { "" } } },
          virt_lines_above = true,
          priority = 5,
        })
      end
    end
    return output
  end
end

return M
