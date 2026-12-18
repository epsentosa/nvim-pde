require("go").setup({
  diagnostic = false,
  -- go.nvim enables inlay hints globally (all filetypes) by default;
  -- keep them off and toggle with <leader>ih
  lsp_inlay_hints = { enable = false },
})
