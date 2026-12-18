-- opencode.nvim: chat panel frontend for the opencode CLI/server.
-- Global keymaps live under <leader>o (see `:help opencode.nvim`).
-- Full defaults: https://github.com/sudo-tee/opencode.nvim/blob/main/docs/configuration.md

-- Only render opencode's output buffers; leave plain markdown files untouched
require("render-markdown").setup({
  anti_conceal = { enabled = false },
  file_types = { "opencode_output" },
})

require("opencode").setup({
  preferred_picker = "telescope",
})
