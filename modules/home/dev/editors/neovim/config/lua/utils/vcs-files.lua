--- Pickers and navigation over the files in the current repository, for
--- Jujutsu (preferred, including colocated repos) or plain Git.
local utils = require("utils")
local picker_test_filter = require("utils.picker_test_filter")

local M = {}

local JJ_CHANGED_ARGS = { "--no-pager", "--color=never", "diff", "--name-only", "-r", "@" }

-- Deleted files show up in the changed list but cannot be opened.
local function is_openable_file(item)
	if not item.file then
		return false
	end

	local path = vim.fs.joinpath(item.cwd or vim.uv.cwd(), item.file)
	return vim.uv.fs_stat(path) ~= nil
end

--- All tracked files. Tests start visible: you often open one on purpose.
function M.files()
	local kind, root = utils.vcsRoot()
	if kind == "jj" then
		picker_test_filter.picker("pick", {
			hide_tests = false,
			finder = "proc",
			cwd = root,
			cmd = "jj",
			args = { "file", "list" },
			transform = function(item)
				item.file = item.text
			end,
			title = "Jujutsu Files",
		})
	else
		picker_test_filter.picker("git_files", { hide_tests = false })
	end
end

--- Files changed in the working copy.
function M.changed_picker()
	local kind, root = utils.vcsRoot()
	if kind == "jj" then
		Snacks.picker.pick({
			finder = "proc",
			cwd = root,
			cmd = "jj",
			args = JJ_CHANGED_ARGS,
			transform = function(item)
				item.cwd = root
				item.file = item.text
			end,
			filter = { filter = is_openable_file },
			title = "Changed Files (Jujutsu)",
		})
	else
		Snacks.picker.git_status({
			filter = { filter = is_openable_file },
			title = "Changed Files (Git)",
		})
	end
end

--- Calls `callback(root, files)` with the changed files that still exist.
local function changed_files(callback)
	local kind, root = utils.vcsRoot()
	if not kind then
		vim.notify("Not in a Jujutsu or Git repository", vim.log.levels.WARN)
		return
	end

	local command, args
	if kind == "jj" then
		command, args = "jj", JJ_CHANGED_ARGS
	else
		command, args = "git", { "status", "--short", "--untracked-files=all" }
	end

	vim.system({ command, unpack(args) }, { cwd = root, text = true }, function(result)
		if result.code ~= 0 then
			vim.schedule(function()
				vim.notify(
					result.stderr ~= "" and result.stderr or "Could not read changed files",
					vim.log.levels.ERROR
				)
			end)
			return
		end

		local files = {}
		local seen = {}
		for line in result.stdout:gmatch("[^\r\n]+") do
			local file = line
			if kind == "git" then
				file = line:sub(4)
				-- Porcelain status represents renames as "old -> new".
				file = file:match("^.* %-> (.*)$") or file
			end
			local path = vim.fs.joinpath(root, file)
			if file ~= "" and vim.uv.fs_stat(path) and not seen[file] then
				seen[file] = true
				table.insert(files, file)
			end
		end

		vim.schedule(function()
			callback(root, files)
		end)
	end)
end

--- Open the next (direction = 1) or previous (-1) changed file, wrapping.
---@param direction 1|-1
function M.navigate(direction)
	changed_files(function(root, files)
		if #files == 0 then
			vim.notify("No changed files", vim.log.levels.INFO)
			return
		end

		local current = vim.fs.normalize(vim.api.nvim_buf_get_name(0))
		local current_index
		for index, file in ipairs(files) do
			if vim.fs.normalize(vim.fs.joinpath(root, file)) == current then
				current_index = index
				break
			end
		end

		local next_index
		if current_index then
			next_index = ((current_index - 1 + direction) % #files) + 1
		elseif direction > 0 then
			next_index = 1
		else
			next_index = #files
		end

		vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(root, files[next_index])))
	end)
end

return M
