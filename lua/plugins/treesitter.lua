return {
  'nvim-treesitter/nvim-treesitter',
  branch = 'main',
  build = ':TSUpdate',
  config = function()
    -- Register parsers not shipped with the `main` branch (required by Neorg)
    vim.api.nvim_create_autocmd('User', {
      pattern = 'TSUpdate',
      callback = function()
        require('nvim-treesitter.parsers').norg = {
          install_info = {
            url = 'https://github.com/nvim-neorg/tree-sitter-norg',
          },
        }
        require('nvim-treesitter.parsers').norg_meta = {
          install_info = {
            url = 'https://github.com/nvim-neorg/tree-sitter-norg-meta',
          },
        }
      end,
    })

    require('nvim-treesitter').install({
      ensure_installed = { "javascript", "typescript", "c", "lua", "rust", "python", "go", "sql", "yaml", "norg", "norg_meta" },
    })

    vim.api.nvim_create_autocmd('FileType', {
      pattern = { 'go', 'python', 'javascript', 'typescript', 'c', 'rust', 'sql', 'yaml', 'norg' },
      callback = function()
        -- A missing/failing parser must never abort startup (e.g. harpoon
        -- auto-loading a file before parsers are ready)
        pcall(vim.treesitter.start)
      end,
    })
  end,
}
