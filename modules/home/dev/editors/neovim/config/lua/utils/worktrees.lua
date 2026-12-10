--- Switching between jj workspaces (preferred) and git worktrees. Each
--- worktree gets its own tab with a tab-local cwd, so the pickers, the VCS
--- helpers and any agent terminal started from that tab all follow it, and a
--- second worktree can sit beside the first without disturbing it.
local utils = require("utils")

local M = {}

---@class Worktree
---@field name string
---@field root string
---@field commit string?
---@field description string?

--- Output of `jj workspace list -T <JJ_LIST_TEMPLATE>`. Roots come from a
--- separate command because jj has no template field for them.
local JJ_LIST_TEMPLATE =
	[[name ++ "\t" ++ target.commit_id().short(8) ++ "\t" ++ target.description().first_line() ++ "\n"]]

---@param text string
---@return { name: string, commit: string, description: string }[]
function M.parse_jj_list(text)
	local entries = {}
	for line in text:gmatch("[^\n]+") do
		local name, commit, description = line:match("^([^\t]+)\t([^\t]*)\t?(.*)$")
		if name then
			table.insert(entries, { name = name, commit = commit, description = description })
		end
	end
	return entries
end

---@param text string `git worktree list --porcelain`
---@return Worktree[]
function M.parse_git_porcelain(text)
	local entries = {}
	local current
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local path = line:match("^worktree (.+)$")
		if path then
			current = { name = vim.fs.basename(path), root = path }
			table.insert(entries, current)
		elseif current then
			local head = line:match("^HEAD (%x+)$")
			if head then
				current.commit = head:sub(1, 8)
			end
			local branch = line:match("^branch refs/heads/(.+)$")
			if branch then
				current.description = branch
			end
		end
	end
	return entries
end

local function run(cmd, cwd)
	local result = vim.system(cmd, { text = true, cwd = cwd }):wait()
	if result.code ~= 0 then
		return nil
	end
	return result.stdout
end

---@return Worktree[]
function M.list()
	local kind, root = utils.vcsRoot()
	if kind == "jj" then
		local listing = run({ "jj", "--no-pager", "--color=never", "workspace", "list", "-T", JJ_LIST_TEMPLATE }, root)
		local worktrees = {}
		for _, entry in ipairs(M.parse_jj_list(listing or "")) do
			-- A workspace whose directory was deleted has no usable root.
			local workspace_root = run({ "jj", "workspace", "root", "--name", entry.name }, root)
			if workspace_root then
				entry.root = vim.trim(workspace_root)
				table.insert(worktrees, entry)
			end
		end
		return worktrees
	elseif kind == "git" then
		return M.parse_git_porcelain(run({ "git", "worktree", "list", "--porcelain" }, root) or "")
	end
	return {}
end

local function tab_for_root(root)
	for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
		local cwd = vim.fn.getcwd(0, vim.api.nvim_tabpage_get_number(tab))
		if vim.fs.normalize(cwd) == vim.fs.normalize(root) then
			return tab
		end
	end
end

--- Path of the current buffer relative to the current VCS root, so the same
--- file can be reopened in another worktree.
local function relative_path()
	local _, root = utils.vcsRoot()
	local file = vim.api.nvim_buf_get_name(0)
	if root and file:sub(1, #root + 1) == root .. "/" then
		return file:sub(#root + 2)
	end
end

--- Switch to `worktree`: reuse its tab if one is open, otherwise open one.
--- The current file is reopened at the same relative path when it exists
--- there, otherwise the file picker opens.
---@param worktree Worktree
function M.switch(worktree)
	local relative = relative_path()
	local existing = tab_for_root(worktree.root)
	if existing then
		vim.api.nvim_set_current_tabpage(existing)
	else
		vim.cmd.tabnew()
		vim.cmd.tcd(vim.fn.fnameescape(worktree.root))
		vim.t.worktree = worktree.name
	end

	local target = relative and vim.fs.joinpath(worktree.root, relative)
	if target and vim.uv.fs_stat(target) then
		vim.cmd.edit(vim.fn.fnameescape(target))
	elseif not existing then
		require("utils.vcs-files").files()
	end
end

--- Directory-safe workspace name: "Fix the Bug!" -> "fix-the-bug".
---@param name string
---@return string
function M.slug(name)
	local slug = name:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
	return slug
end

--- Sibling directory for a new worktree, e.g. `~/code/repo` + "fix" ->
--- `~/code/repo-fix`, so worktrees sit beside the repo rather than inside it.
---@param main_root string
---@param slug string
---@return string
function M.destination(main_root, slug)
	return vim.fs.joinpath(vim.fs.dirname(main_root), vim.fs.basename(main_root) .. "-" .. slug)
end

local function create_command(kind, root, slug, destination)
	if kind == "jj" then
		-- Start from trunk so the new workspace isn't stacked on whatever
		-- unfinished change the current workspace has checked out.
		return { "jj", "workspace", "add", "--name", slug, "-r", "trunk()", destination }, root
	end
	return { "git", "worktree", "add", "--detach", destination }, root
end

--- Prompt for a name, create a worktree beside the repo, and switch into it.
--- `on_created` runs afterwards with the new worktree (e.g. to start an agent).
---@param on_created? fun(worktree: Worktree)
function M.create(on_created)
	local kind, root = utils.vcsRoot()
	if not kind then
		vim.notify("Not in a jj workspace or git repository", vim.log.levels.WARN)
		return
	end

	vim.ui.input({ prompt = "New worktree name" }, function(input)
		local slug = input and M.slug(input) or ""
		if slug == "" then
			return
		end

		-- Name the directory after the main checkout, not whichever worktree
		-- this tab happens to be in.
		local main_root = root
		for _, worktree in ipairs(M.list()) do
			if worktree.name == "default" then
				main_root = worktree.root
			end
		end
		local destination = M.destination(main_root, slug)
		local cmd, cwd = create_command(kind, root, slug, destination)

		vim.system(cmd, { text = true, cwd = cwd }, function(result)
			vim.schedule(function()
				if result.code ~= 0 then
					vim.notify("Creating worktree failed:\n" .. (result.stderr or ""), vim.log.levels.ERROR)
					return
				end
				local worktree = { name = slug, root = destination }
				M.switch(worktree)
				if on_created then
					on_created(worktree)
				end
			end)
		end)
	end)
end

function M.pick()
	local worktrees = M.list()
	if #worktrees == 0 then
		vim.notify("No jj workspace or git worktree found", vim.log.levels.WARN)
		return
	end

	local current = vim.fs.normalize(vim.fn.getcwd())
	local items = {}
	for _, worktree in ipairs(worktrees) do
		table.insert(items, {
			text = table.concat({ worktree.name, worktree.description or "", worktree.root }, " "),
			worktree = worktree,
			is_current = vim.fs.normalize(worktree.root) == current,
		})
	end

	Snacks.picker.pick({
		title = "Worktrees",
		items = items,
		format = function(item)
			local worktree = item.worktree
			return {
				{ item.is_current and "● " or "  ", "SnacksPickerSpecial" },
				{ worktree.name, "SnacksPickerLabel" },
				{ " " },
				{ worktree.commit or "", "SnacksPickerComment" },
				{ " " },
				{ worktree.description or "", "SnacksPickerComment" },
				{ "  " .. vim.fn.fnamemodify(worktree.root, ":~"), "SnacksPickerDir" },
			}
		end,
		confirm = function(picker, item)
			picker:close()
			if item and not item.is_current then
				vim.schedule(function()
					M.switch(item.worktree)
				end)
			end
		end,
	})
end

--- Statusline text: the tab's worktree name, set when switching into it.
function M.statusline()
	return vim.t.worktree or ""
end

return M
