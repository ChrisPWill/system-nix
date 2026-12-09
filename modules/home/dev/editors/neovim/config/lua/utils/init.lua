local M = {}

-- Helper function for normal mode keymaps
function M.nmap(keys, func, desc, opts)
	opts = opts or {}
	opts.desc = desc
	vim.keymap.set("n", keys, func, opts)
end

-- Register mappings created after WhichKey may have cached the current buffer.
function M.registerWhichKey(specs, bufnr)
	local ok, which_key = pcall(require, "which-key")
	if not ok then
		return false
	end

	local scoped_specs = vim.deepcopy(specs)
	for _, spec in ipairs(scoped_specs) do
		spec.buffer = bufnr
	end
	which_key.add(scoped_specs)
	return true
end

-- Helper function for finding project types
function M.rootHasFiles(files)
	return #vim.fs.find(files, { upward = true, stop = vim.env.HOME }) > 0
end

function M.getProjectRoot(files)
	local res = vim.fs.find(files, { upward = true, stop = vim.env.HOME })
	if #res > 0 then
		return vim.fs.dirname(res[1])
	end
	return nil
end

function M.isDeno()
	return M.rootHasFiles({ "deno.json" })
end

function M.isEslint()
	return M.rootHasFiles({ "eslint.config.*", ".eslintrc*" })
end

function M.isTreefmt()
	return M.rootHasFiles({ "treefmt.toml", ".treefmt.toml" })
end

--- The repository kind and root for the current directory. Jujutsu wins over
--- Git because colocated repos contain both and jj is the working tool there.
---@return "jj"|"git"|nil kind
---@return string? root
function M.vcsRoot()
	local jj = M.getProjectRoot({ ".jj" })
	if jj then
		return "jj", jj
	end
	local git = M.getProjectRoot({ ".git" })
	if git then
		return "git", git
	end
	return nil, nil
end

function M.insertIfTrue(t, exp, value)
	if exp then
		table.insert(t, value)
	end
end

-- Open a doc file in a floating window (optimized for documentation)
function M.viewDocFile(file_path)
	require("snacks").win({
		file = file_path,
		width = 0.8,
		height = 0.8,
		position = "float",
		backdrop = 60,
		zindex = 50,
		wo = {
			spell = false,
			wrap = true,
			signcolumn = "no",
			statuscolumn = "",
			conceallevel = 2,
		},
	})
end

-- Create a small transient help float at the bottom right
function M.createHelpFloat(text)
	local snacks = require("snacks")
	local win = snacks.win({
		text = text,
		width = #text + 2,
		height = 1,
		position = "float",
		backdrop = false, -- Disable background fade
		row = -2, -- Bottom
		col = -2, -- Right
		border = "rounded",
		zindex = 100,
		focusable = false,
		wo = {
			winhighlight = "Normal:DiagnosticInfo,FloatBorder:DiagnosticInfo",
			cursorline = false,
		},
	})
	return win
end

-- Show a help float for as long as `bufnr` is the current buffer.
function M.attachHelpFloat(bufnr, text)
	local win = M.createHelpFloat(text)
	vim.api.nvim_create_autocmd({ "BufLeave", "BufDelete" }, {
		buffer = bufnr,
		once = true,
		callback = function()
			if win then
				win:close()
			end
		end,
	})
end

return M
