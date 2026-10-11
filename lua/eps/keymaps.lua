local M = {}
 -- Shorten function name
 local keymap = vim.keymap.set
 -- Silent keymap option
 local opts = { silent = true }
 -- Telescope
 local telescope = require("telescope.builtin")
 -- See `:help telescope.builtin`

 local function get_git_find_command()
   local git_dir = vim.fn.finddir(".git", vim.fn.getcwd() .. ";")
   if git_dir ~= "" then
     return { "git", "ls-files", "--cached", "--others", "--exclude-standard" }
   end
   return nil
 end

function M.default_keymaps()
  -- Insert --
  -- Press jk fast to enter
  -- keymap("i", "jk", "<ESC>", opts)  -- Currently use CapSlock, no need to map

  -- Visual --
  -- Stay in indent mode
  keymap("v", "<", "<gv", opts)
  keymap("v", ">", ">gv", opts)

  -- Normal --
  -- Better window navigation
  -- keymap("n", "<C-h>", "<C-w>h", opts)
  -- keymap("n", "<C-j>", "<C-w>j", opts)
  -- keymap("n", "<C-k>", "<C-w>k", opts)
  -- keymap("n", "<C-l>", "<C-w>l", opts)

  -- Better paste
  keymap("v", "p", '"_dP', opts)

  keymap("v", "J", ":m '>+1<CR>gv=gv")
  keymap("v", "K", ":m '<-2<CR>gv=gv")

  keymap("n", "J", "mzJ`z<cmd>delm z<CR>")
  keymap("n", "u", "u<cmd>delm z<CR>") -- to works well with marks
  -- keymap("n", "<C-d>", "<C-d>zz")
  -- keymap("n", "<C-u>", "<C-u>zz")
  keymap("n", "<C-f>", "<C-f>zz")
  keymap("n", "<C-b>", "<C-b>zz")
  keymap("n", "n", "nzzzv")
  keymap("n", "N", "Nzzzv")

  keymap("n", "<C-n>", vim.cmd.bnext)
  keymap("n", "<C-p>", vim.cmd.bprev)

  -- Find and Replace current word under cursor
  keymap("n", "<leader>s", [[:%s/\<<C-r><C-w>\>/<C-r><C-w>/gI<Left><Left><Left>]], { silent = false })

  -- delete to void
  keymap({ "n", "v" }, "<leader>d", [["_d]])

  -- copy just only use for mac
  keymap({ "n", "v" }, "<C-c>", [["+y]])

  keymap("n", "<leader>t", vim.cmd.TransparentToggle, opts)

  -- change to light mode
  keymap("n", "<leader>lm", "<cmd>colorscheme monokai-nightasty<CR>", opts)

  -- buffer management
  keymap("n", "qq", "<cmd>Bdelete this<CR>", opts)

  -- Lazy Git
  keymap("n", "<leader>lg", vim.cmd.LazyGit, opts)

  -- Mind Notes
  keymap("n", "<leader>n", "<cmd>Neorg index<CR>", opts)

  -- Toggle TSContext
  keymap("n", "<leader>ce", vim.cmd.TSContextEnable, opts)
  keymap("n", "<leader>ct", vim.cmd.TSContextToggle, opts)

  keymap("n", "<leader>/", "<cmd>lua require'telescope.builtin'.live_grep{ search_dirs={\"%:p\"} }<cr>")

  keymap("n", "<leader>?", telescope.oldfiles, { desc = "[?] Find recently opened files" })
  keymap("n", "<leader><leader>", telescope.buffers, { desc = "[ ] Find existing buffers" })
  keymap("n", "<leader>sf", function()
    telescope.find_files({ find_command = get_git_find_command() })
  end, { desc = "[S]earch [F]iles" })
  keymap("n", "<leader>sh", telescope.help_tags, { desc = "[S]earch [H]elp" })
  keymap("n", "<leader>sw", telescope.grep_string, { desc = "[S]earch current [W]ord" })
  keymap("n", "<leader>sg", telescope.live_grep, { desc = "[S]earch by [G]rep" })
  keymap("n", "<leader>sd", telescope.diagnostics, { desc = "[S]earch [D]iagnostics" })
  keymap("n", "<leader>sk", telescope.keymaps, { desc = "[S]earch [K]eymap" })
  
  -- Worktrees
  keymap("n", "<leader>gws", function() require("telescope").extensions.worktrees.list_worktrees(require("telescope.themes").get_dropdown({ previewer = false })) end, { desc = "[G]it [W]orktree [S]witch" })
  keymap("n", "<leader>gwb", function()
    require("telescope.builtin").git_branches({
      prompt_title = "Create Worktree from Branch",
      attach_mappings = function(prompt_bufnr, map)
        local actions = require("telescope.actions")
        local action_state = require("telescope.actions.state")
        local create_wt = function()
          local selection = action_state.get_selected_entry()
          if not selection then return end
          actions.close(prompt_bufnr)
          local branch = selection.value
          local dir = vim.fn.input("Worktree Directory: ", branch)
          if dir ~= "" then
            local result = vim.fn.system({ "git", "worktree", "add", dir, branch })
            if vim.v.shell_error == 0 then
              vim.notify("Worktree created! Pick it from the list to switch.", vim.log.levels.INFO)
              vim.schedule(function()
                require("telescope").extensions.worktrees.list_worktrees(require("telescope.themes").get_dropdown({ previewer = false }))
              end)
            else
              vim.notify("Failed to create worktree: " .. result, vim.log.levels.ERROR)
            end
          end
        end
        map('i', '<cr>', create_wt)
        map('n', '<cr>', create_wt)
        return true
      end
    })
  end, { desc = "Create Worktree from Branch" })

  keymap("n", "<leader>hh", telescope.highlights, { desc = "highlights" })

  -- CopilotCHat
  keymap("n", "<leader>zc", vim.cmd.CopilotChat, { desc = "Chat With Copilot" })
  keymap("v", "<leader>ze", vim.cmd.CopilotChatExplain, { desc = "Explain Code" })
  keymap("v", "<leader>zr", vim.cmd.CopilotChatReview, { desc = "Review Code" })
  keymap("v", "<leader>zf", vim.cmd.CopilotChatFix, { desc = "Fix Code" })
  keymap("v", "<leader>zo", vim.cmd.CopilotChatOptimize, { desc = "Optimize Code" })
  keymap("n", "<leader>zl", vim.cmd.CopilotChatReset, { desc = "Reset Chat Window" })

  -- Diagnostic keymaps
  keymap("n", "[d", function ()
    vim.diagnostic.jump({ count = -1, float = true })
  end)
  keymap("n", "]d", function ()
    vim.diagnostic.jump({ count = 1, float = true })
  end)
  keymap("n", "<leader>df", vim.diagnostic.open_float)
  keymap("n", "<leader>q", vim.diagnostic.setloclist)

  -- Oil File Browser
  keymap("n", "<leader>fb", "<cmd>Oil --float<cr>", { desc = "Open parent directory" })

  -- Toggle diagnostic
  local diagnostics_active = true
  vim.keymap.set("n", "<leader>da", function()
    diagnostics_active = not diagnostics_active
    if diagnostics_active then
      vim.diagnostic.show()
    else
      vim.diagnostic.hide()
    end
  end)
end

M.harpoon_keymap = function(harpoon)
  keymap("n", "<leader>a", function() harpoon:list():add() end)

  local Path = require("plenary.path")
  local function normalize_path(buf_name, root)
    return Path:new(buf_name):make_relative(root)
  end
  keymap("n", "<C-e>", function()
    local ui_opts = {
      ui_fallback_width = 4,
      ui_width_ratio = 0.35,
    }
    local curr_file = normalize_path(vim.api.nvim_buf_get_name(0), vim.loop.cwd())
    harpoon.ui:toggle_quick_menu(harpoon:list(), ui_opts)
    local cmd = string.format("call search('%s')", curr_file)
    vim.cmd(cmd)
  end)
  keymap("n", "H", function() harpoon:list():prev() end)
  keymap("n", "L", function() harpoon:list():next() end)
end

M.hop_keymap = function()
  local hop = require("hop")
  local directions = require("hop.hint").HintDirection
  keymap("", "f", function()
    hop.hint_char1({ direction = directions.AFTER_CURSOR, current_line_only = true })
  end, { remap = true })
  keymap("", "F", function()
    hop.hint_char1({ direction = directions.BEFORE_CURSOR, current_line_only = true })
  end, { remap = true })
  keymap("", "t", function()
    hop.hint_char1({ direction = directions.AFTER_CURSOR, current_line_only = true, hint_offset = -1 })
  end, { remap = true })
  keymap("", "T", function()
    hop.hint_char1({ direction = directions.BEFORE_CURSOR, current_line_only = true, hint_offset = 1 })
  end, { remap = true })
  keymap("n", "s", vim.cmd.HopWord)
end

--  LSP
-- params as --> {keys, func, desc}
M.lsp_mappings = {
  { "<leader>r",  vim.lsp.buf.rename,                                               "[R]ename" },
  { "<leader>ca", vim.lsp.buf.code_action,                                          "[C]ode [A]ction" },
  { "gd",         telescope.lsp_definitions,                                        "[G]oto [D]efinition" },
  { "gr",         telescope.lsp_references,                                         "[G]oto [R]eferences" },
  { "gI",         telescope.lsp_implementations,                                    "[G]oto [I]mplementation" },
  { "<leader>D",  vim.lsp.buf.type_definition,                                      "Type [D]efinition" },
  { "<leader>ds", telescope.lsp_document_symbols,                                   "[D]ocument [S]ymbols" },
  { "<leader>ws", telescope.lsp_dynamic_workspace_symbols,                          "[W]orkspace [S]ymbols" },
  { "gp",         "<cmd>lua require('goto-preview').goto_preview_definition()<CR>", "[G]oto [P]review" },
  { "gP",         "<cmd>lua require('goto-preview').close_all_win()<CR>",           "Clear Preview" },
  { "gD",         vim.lsp.buf.declaration,                                          "[G]oto [D]eclaration" },
  { "<leader>wa", vim.lsp.buf.add_workspace_folder,                                 "[W]orkspace [A]dd Folder" },
  { "<leader>wr", vim.lsp.buf.remove_workspace_folder,                              "[W]orkspace [R]emove Folder" },
  { "K",
    function ()
      vim.lsp.buf.hover({ border = "rounded" })
    end, "Hover Documentation",
  },
  { "<C-k>",
    function ()
       vim.lsp.buf.signature_help({ border = "rounded" })
    end, "Signature Documentation",
  },
  -- Lesser used LSP functionality
  {
    "<leader>wl",
    function()
      print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
    end,
    "[W]orkspace [L]ist Folders",
  },
}

M.inlay_hints = function (bufnr)
  keymap("n", "<leader>ih", function()
    vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled { bufnr = bufnr })
  end, { buffer = bufnr, desc = "Toggle [I]nlay [H]ints"})
end

return M
