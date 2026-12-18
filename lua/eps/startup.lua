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
			vim.cmd([[ Oil ]])
		end
	end,
})
