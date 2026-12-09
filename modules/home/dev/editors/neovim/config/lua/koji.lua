-- Conventional commit editing: <leader>k in a commit buffer runs `koji` in a
-- floating terminal and inserts its output at the cursor. It also runs once
-- automatically when the buffer opens.
local utils = require("utils")

local koji_group = vim.api.nvim_create_augroup("KojiAutoInsert", { clear = true })

local function run_koji_native()
	-- 1. Save target destination
	local target_buf = vim.api.nvim_get_current_buf()
	local target_win = vim.api.nvim_get_current_win()
	local cursor = vim.api.nvim_win_get_cursor(target_win)
	local row, col = cursor[1] - 1, cursor[2]

	-- 2. Create a scratch buffer and floating window (the equivalent of `:new`)
	local term_buf = vim.api.nvim_create_buf(false, true)
	local width = math.floor(vim.o.columns * 0.8)
	local height = math.floor(vim.o.lines * 0.8)

	local term_win = vim.api.nvim_open_win(term_buf, true, {
		relative = "editor",
		width = width,
		height = height,
		col = math.floor((vim.o.columns - width) / 2),
		row = math.floor((vim.o.lines - height) / 2),
		style = "minimal",
	})

	-- 3. Run koji in a terminal and hook into the native on_exit callback
	vim.fn.jobstart("koji --stdout", {
		term = true,
		on_exit = function(_, exit_code, _)
			-- 4. Grab the exact output left in the terminal buffer
			local lines = vim.api.nvim_buf_get_lines(term_buf, 0, -1, false)

			local clean_lines = {}
			for _, line in ipairs(lines) do
				-- Strip ANSI codes and carriage returns
				local clean = line:gsub("\x1b%[[0-9;]*[mK]", ""):gsub("\r", "")
				-- Trim whitespace for cleaner matching
				clean = vim.trim(clean)

				-- Filter Criteria:
				-- 1. Not empty
				-- 2. Doesn't start with '>' (koji UI prompt/cursor)
				-- 3. Doesn't start with Neovim's exit message
				local is_ui_element = clean:sub(1, 1) == ">"
				local is_exit_msg = clean:match("^%[Process exited")

				if clean ~= "" and not is_ui_element and not is_exit_msg then
					table.insert(clean_lines, clean)
				end
			end

			-- 5. Close the terminal window immediately (bypassing the need for <CR>)
			if vim.api.nvim_win_is_valid(term_win) then
				vim.api.nvim_win_close(term_win, true)
			end

			-- 6. Insert the cleaned text into the commit buffer
			-- We check exit_code == 0 to ensure we don't insert errors if you cancel the prompt
			if exit_code == 0 and #clean_lines > 0 and vim.api.nvim_buf_is_valid(target_buf) then
				local success, err = pcall(vim.api.nvim_buf_set_text, target_buf, row, col, row, col, clean_lines)
				if not success then
					vim.notify("Koji insertion failed: " .. tostring(err), vim.log.levels.ERROR)
				end
			end
		end,
	})

	-- Automatically put you in insert mode so you can interact with koji immediately
	vim.cmd("startinsert")
end

vim.api.nvim_create_autocmd("FileType", {
	group = koji_group,
	pattern = { "gitcommit", "jjdescription" },
	callback = function(args)
		vim.keymap.set("n", "<leader>k", run_koji_native, {
			buffer = args.buf,
			desc = "Run koji and insert output",
		})

		utils.attachHelpFloat(args.buf, "<leader>k: Run Koji")

		if vim.b[args.buf].koji_auto_ran then
			return
		end
		vim.b[args.buf].koji_auto_ran = true

		vim.schedule(run_koji_native)
	end,
})
