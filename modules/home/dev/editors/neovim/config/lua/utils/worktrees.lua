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
---@field servers string[]? language servers running in it (picker only)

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

-- Servers that cost enough memory (kotlin-lsp runs with a 6g heap and keeps
-- a separate index per root) to be worth flagging when they pile up.
local HEAVY_SERVERS = { kotlin_lsp = true, jdtls = true }

--- Whether `path` is `root` or inside it. The trailing slash matters: a
--- sibling like `/code/repo-fix` must not count as inside `/code/repo`.
---@param root string
---@param path string
---@return boolean
function M.is_under(root, path)
	root, path = vim.fs.normalize(root), vim.fs.normalize(path)
	return path == root or path:sub(1, #root + 1) == root .. "/"
end

--- Clients whose workspace root is inside `root`. Neovim never stops a
--- language server just because its last buffer closed, so these keep
--- running after you leave a worktree.
---@param root string
---@param clients vim.lsp.Client[]
---@return vim.lsp.Client[]
function M.clients_under(root, clients)
	local found = {}
	for _, client in ipairs(clients) do
		local dir = client.root_dir or (client.config and client.config.root_dir)
		if dir and M.is_under(root, dir) then
			table.insert(found, client)
		end
	end
	return found
end

local function client_names(clients)
	local names = {}
	for _, client in ipairs(clients) do
		table.insert(names, client.name)
	end
	table.sort(names)
	return names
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

	if not existing then
		M.warn_heavy_servers_elsewhere(worktree.root)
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

--- Heavy servers belonging to other worktrees are the likeliest source of
--- sudden memory pressure, so say so when opening another one.
---@param current_root string
function M.warn_heavy_servers_elsewhere(current_root)
	local elsewhere = {}
	for _, client in ipairs(vim.lsp.get_clients()) do
		local dir = client.root_dir or (client.config and client.config.root_dir)
		if HEAVY_SERVERS[client.name] and dir and not M.is_under(current_root, dir) then
			table.insert(elsewhere, ("%s in %s"):format(client.name, vim.fn.fnamemodify(dir, ":~")))
		end
	end
	if #elsewhere > 0 then
		vim.notify(
			"Still running elsewhere: " .. table.concat(elsewhere, ", ") .. "\n<leader>gq in that tab closes it.",
			vim.log.levels.INFO
		)
	end
end

--- Close the current tab's worktree: stops its language servers (and any
--- agent started there, via the WorktreeClosing event), wipes its buffers and
--- closes the tab. The directory and the workspace itself are left alone.
function M.close()
	local _, root = utils.vcsRoot()
	if not root then
		return
	end
	if #vim.api.nvim_list_tabpages() == 1 then
		vim.notify("This is the only tab; open another worktree first", vim.log.levels.WARN)
		return
	end

	local buffers = {}
	for _, buf in ipairs(vim.api.nvim_list_bufs()) do
		local name = vim.api.nvim_buf_get_name(buf)
		if name ~= "" and M.is_under(root, name) then
			if vim.bo[buf].modified then
				vim.notify("Unsaved changes in " .. vim.fn.fnamemodify(name, ":~:."), vim.log.levels.WARN)
				return
			end
			table.insert(buffers, buf)
		end
	end

	local clients = M.clients_under(root, vim.lsp.get_clients())
	local stops = #clients > 0 and (" Stops: " .. table.concat(client_names(clients), ", ")) or ""

	vim.ui.select({ "Close", "Cancel" }, {
		prompt = "Close worktree " .. vim.fs.basename(root) .. "?" .. stops,
	}, function(choice)
		if choice ~= "Close" then
			return
		end
		vim.api.nvim_exec_autocmds("User", { pattern = "WorktreeClosing", data = { root = root } })
		for _, client in ipairs(clients) do
			client:stop()
		end
		vim.cmd.tabclose()
		for _, buf in ipairs(buffers) do
			if vim.api.nvim_buf_is_valid(buf) and #vim.fn.win_findbuf(buf) == 0 then
				vim.api.nvim_buf_delete(buf, { force = true })
			end
		end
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
	local all_clients = vim.lsp.get_clients()
	for _, worktree in ipairs(worktrees) do
		worktree.servers = client_names(M.clients_under(worktree.root, all_clients))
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
				{
					#worktree.servers > 0 and ("  [" .. table.concat(worktree.servers, ", ") .. "]") or "",
					"SnacksPickerSpecial",
				},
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
