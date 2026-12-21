vim.api.nvim_create_autocmd("VimEnter", {
	once = true,
	callback = function()
		if vim.v.argv[3] ~= "--" then
			return
		end
		local harpoon = require("harpoon")
		if #harpoon:list().items ~= 0 then
			harpoon:list():select(1)
			vim.cmd([[ bd # ]])
		else
			-- schedule so oil's own BufEnter autocmds run (autocmds don't nest);
			-- otherwise w:oil_did_enter is never set and splits warn
			vim.schedule(function()
				vim.cmd("Oil")
			end)
		end
	end,
})
