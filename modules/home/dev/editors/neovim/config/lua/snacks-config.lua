local utils = require("utils")
local picker_test_filter = require("utils.picker_test_filter")

local function is_openable_file(item)
	if not item.file then
		return false
	end

	local path = vim.fs.joinpath(item.cwd or vim.uv.cwd(), item.file)
	return vim.uv.fs_stat(path) ~= nil
end

-- queries/mermaid/images.scm needs is-root? before snacks.image runs it.
require("utils.treesitter.predicates").setup()

require("snacks").setup({
	explorer = {},
	picker = {},
	bigfile = {},
	image = {
		-- Snacks never upscales, so diagrams show at their rendered pixel size
		-- capped by these. The 80x40 default left architecture diagrams
		-- unreadable; mmdc's 2x scale gives them the pixels to fill the space.
		doc = { max_width = 200, max_height = 80 },
		convert = {
			mermaid = function()
				local theme = vim.o.background == "light" and "neutral" or "dark"
				return { "-i", "{src}", "-o", "{file}", "-b", "transparent", "-t", theme, "-s", "2" }
			end,
		},
	},
	lazygit = {},
	terminal = {},
	win = {},
	rename = {},
	notifier = {},
	indent = {},
	gitbrowse = {},
	scope = {},
})

-- HACK: Fix for snacks.nvim workspace symbols crash when range is missing
-- Some LSP servers (like nixd or gopls) might return symbols without a range.
local snacks_lsp = require("snacks.picker.source.lsp")
local original_add_loc = snacks_lsp.add_loc
snacks_lsp.add_loc = function(item, result, client)
	local uri = result.uri or result.targetUri
	local range = result.range or result.targetSelectionRange
	if not range then
		if uri then
			item.loc = {
				uri = uri,
				range = {
					start = { line = 0, character = 0 },
					["end"] = { line = 0, character = 0 },
				},
				encoding = client.offset_encoding,
			}
			item.pos = { 1, 0 }
			item.end_pos = { 1, 0 }
			item.file = vim.uri_to_fname(uri)
			return item
		end
	end
	return original_add_loc(item, result, client)
end

vim.keymap.set("n", "-", function()
	Snacks.explorer.open()
end, { desc = "Explorer" })

-- The terminal can only scale an image down; hand it to the OS for real zoom.
-- Mermaid goes out as SVG so zooming stays sharp, wrapped in an HTML page:
-- the default .svg handler is often not a viewer (e.g. ImageOptim on macOS)
-- and only browsers draw mermaid's HTML labels, while .html opens in the
-- default browser on macOS, Linux and WSL alike.
local function open_svg_in_browser(svg)
	local html = svg:gsub("%.svg$", ".html")
	local page = {
		"<!doctype html>",
		"<meta charset='utf-8'>",
		"<title>" .. vim.fs.basename(svg) .. "</title>",
		"<body style='margin:0;background:#fff'>",
	}
	vim.list_extend(page, vim.fn.readfile(svg))
	vim.fn.writefile(page, html)
	vim.ui.open(html)
end

vim.keymap.set("n", "<leader>I", function()
	Snacks.image.doc.at_cursor(function(src)
		if not src then
			vim.notify("No image under cursor", vim.log.levels.WARN)
			return
		end
		if not src:match("%.mmd$") then
			vim.ui.open(src)
			return
		end
		local svg = src:gsub("%.mmd$", ".svg")
		vim.system({ "mmdc", "-i", src, "-o", svg }, {}, function(result)
			vim.schedule(function()
				if result.code ~= 0 then
					vim.notify(result.stderr, vim.log.levels.ERROR)
				else
					open_svg_in_browser(svg)
				end
			end)
		end)
	end)
end, { desc = "Open Image in Viewer" })

vim.keymap.set({ "n", "t" }, "<c-\\>", function()
	Snacks.terminal.toggle()
end, { desc = "Terminal" })

-- ── Git Group (<leader>g) ───────────────────────────────────────────────────

vim.keymap.set("n", "<leader>gg", function()
	Snacks.lazygit.open()
end, { desc = "LazyGit" })

vim.keymap.set("n", "<leader>gj", function()
	Snacks.terminal.open("jjui")
end, { desc = "Jujutsu (jjui)" })

vim.keymap.set("n", "<leader>gb", function()
	Snacks.terminal.open("tig blame " .. vim.fn.expand("%"))
end, { desc = "Blame (Tig)" })

vim.keymap.set("n", "<leader>go", function()
	Snacks.gitbrowse.open({
		what = "permalink",
	})
end, { desc = "Open in Browser (Permalink)" })

vim.keymap.set("n", "<leader>gO", function()
	Snacks.gitbrowse.open({
		what = "file",
		branch = "master",
	})
end, { desc = "Open in Browser (Master)" })

-- File finders keep tests visible (you often open one on purpose); <M-t> in
-- the picker hides them. `smart` names its own transform so it still runs
-- before the test filter.
vim.keymap.set("n", "<leader>F", function()
	picker_test_filter.picker("smart", { hide_tests = false, transform = "unique_file" })
end, { desc = "Smart Find" })

vim.keymap.set("n", "<leader>b", function()
	Snacks.picker.buffers()
end, { desc = "Search Buffers" })

-- ── Find ──────────────────────────────────────────────────────────────────────

vim.keymap.set("n", "<leader>f", function()
	picker_test_filter.picker("files", { hide_tests = false })
end, { desc = "Files" })

vim.keymap.set("n", "<leader>gf", function()
	if utils.isJujutsu() then
		local root = utils.getProjectRoot({ ".jj" })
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
end, { desc = "Git / JJ Files" })

vim.keymap.set("n", "<leader>gc", function()
	if utils.isJujutsu() then
		local root = utils.getProjectRoot({ ".jj" })
		require("snacks").picker.pick({
			finder = "proc",
			cwd = root,
			cmd = "jj",
			args = { "--no-pager", "--color=never", "diff", "--name-only", "-r", "@" },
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
end, { desc = "Changed Files" })

local function changed_files(callback)
	local root
	local command
	local args

	if utils.isJujutsu() then
		root = utils.getProjectRoot({ ".jj" })
		command = "jj"
		args = { "--no-pager", "--color=never", "diff", "--name-only", "-r", "@" }
	else
		root = utils.getProjectRoot({ ".git" })
		command = "git"
		args = { "status", "--short", "--untracked-files=all" }
	end

	if not root then
		vim.notify("Not in a Jujutsu or Git repository", vim.log.levels.WARN)
		return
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
			if command == "git" then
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

local function navigate_changed_file(direction)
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

require("utils.bracket-repeat").map_pair({ "n" }, "<leader>]f", "<leader>[f", function()
	navigate_changed_file(1)
end, function()
	navigate_changed_file(-1)
end, { next_desc = "Next changed file", previous_desc = "Previous changed file" })

-- ── Grep ──────────────────────────────────────────────────────────────────────

vim.keymap.set("n", "<leader>/b", function()
	Snacks.picker.lines()
end, { desc = "Buffer Lines" })

vim.keymap.set("n", "<leader>/B", function()
	Snacks.picker.grep_buffers()
end, { desc = "Grep (Buffers)" })

vim.keymap.set("n", "<leader>//", function()
	Snacks.picker.grep()
end, { desc = "Grep (All)" })

vim.keymap.set({ "n", "x" }, "<leader>/w", function()
	Snacks.picker.grep_word()
end, { desc = "Grep (Word/Selection)" })

-- ── Search Group ─────────────────────────────────────────────────────────────

vim.keymap.set("n", "<leader>/t", function()
	local allowed_kinds = {
		Class = true,
		Interface = true,
		Enum = true,
		Struct = true,
		TypeAlias = true,
		Object = true, -- Kotlin
		Trait = true, -- Rust
		Module = true, -- Lua / Python
	}
	picker_test_filter.picker("lsp_workspace_symbols", {
		transform = function(item)
			if not allowed_kinds[item.kind] then
				return false
			end
		end,
		-- Still provide symbols to the LSP for server-side optimization if supported
		symbols = {
			"Class",
			"Interface",
			"Enum",
			"Struct",
			"TypeAlias",
			"Object",
			"Trait",
			"Module",
		},
	})
end, { desc = "Find Class / Type" })

vim.keymap.set("n", "<leader>D", function()
	Snacks.picker.diagnostics()
end, { desc = "Workspace Diagnostics" })

vim.keymap.set("n", "<leader>d", function()
	Snacks.picker.diagnostics_buffer()
end, { desc = "Buffer Diagnostics" })

vim.keymap.set("n", "<leader>/h", function()
	Snacks.picker.help()
end, { desc = "Help" })

vim.keymap.set("n", "<leader>/j", function()
	Snacks.picker.jumps()
end, { desc = "Jumps" })

vim.keymap.set("n", "<leader>/k", function()
	Snacks.picker.files({
		cwd = nixCats.extra("docsPath"),
		confirm = function(picker, item)
			picker:close()
			if item then
				utils.viewDocFile(item.cwd .. "/" .. item.file)
			end
		end,
	})
end, { desc = "Knowledge Base" })

vim.keymap.set("n", "<leader>/K", function()
	Snacks.picker.grep({
		cwd = nixCats.extra("docsPath"),
		confirm = function(picker, item)
			picker:close()
			if item then
				utils.viewDocFile(item.cwd .. "/" .. item.file)
			end
		end,
	})
end, { desc = "Knowledge Base (Grep)" })

vim.keymap.set("n", "<leader>kc", function()
	utils.viewDocFile((nixCats.extra("docsPath") or "") .. "/cheatsheet.md")
end, { desc = "Cheat-sheet" })

vim.keymap.set("n", "<leader>km", function()
	utils.viewDocFile((nixCats.extra("docsPath") or "") .. "/KEYMAPS.md")
end, { desc = "Keymaps Guide" })

vim.keymap.set("n", "<leader>kr", function()
	utils.viewDocFile(vim.api.nvim_get_runtime_file("doc/quickref.txt", false)[1])
end, { desc = "Neovim Quickref" })

vim.keymap.set("n", "<leader>/m", function()
	Snacks.picker.keymaps()
end, { desc = "Keymaps" })

vim.keymap.set("n", "<leader>/l", function()
	Snacks.picker.loclist()
end, { desc = "Location List" })

vim.keymap.set("n", "<leader>/;", function()
	Snacks.picker.marks()
end, { desc = "Marks" })

vim.keymap.set("n", "<leader>/M", function()
	Snacks.picker.man()
end, { desc = "Man Pages" })

vim.keymap.set("n", "<leader>/q", function()
	Snacks.picker.qflist()
end, { desc = "Quickfix List" })

vim.keymap.set("n", "<leader>/R", function()
	Snacks.picker.resume()
end, { desc = "Resume" })

vim.keymap.set("n", "<leader>/u", function()
	Snacks.picker.undo()
end, { desc = "Undo" })
