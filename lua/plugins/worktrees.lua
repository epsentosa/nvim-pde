return {
  "Juksuu/worktrees.nvim",
  dependencies = { "nvim-telescope/telescope.nvim" },


  config = function()
    require("worktrees").setup({
      switch_file_command = "Oil",
      hooks = {
        -- Sync secrets whenever we switch to a worktree that is missing them
        on_switch = function(from, to)
          local files_to_copy = {
            "src/frontend/src/utils/service_account/btjui-service-account.json",
          }
          
          local copied_any = false
          for _, file in ipairs(files_to_copy) do
            local src = from .. "/" .. file
            local dest = to .. "/" .. file
            
            -- If it exists in the source but NOT in destination, copy it
            if (vim.fn.filereadable(src) == 1 or vim.fn.isdirectory(src) == 1) and
               (vim.fn.filereadable(dest) == 0 and vim.fn.isdirectory(dest) == 0) then
              
              -- Ensure the parent directory exists in the destination first
              local parent_dir = vim.fn.fnamemodify(dest, ":h")
              if vim.fn.isdirectory(parent_dir) == 0 then
                vim.fn.system({ "mkdir", "-p", parent_dir })
              end

              vim.fn.system({ "cp", "-r", src, dest })
              copied_any = true
            end
          end
          
          if copied_any then
            vim.schedule(function()
              vim.notify("Secrets synced to worktree!", vim.log.levels.INFO)
            end)
          end
        end,
      }
    })
    require("telescope").load_extension("worktrees")
  end,
}
