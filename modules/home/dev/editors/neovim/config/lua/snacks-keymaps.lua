-- Keymaps for snacks.nvim features: explorer, image viewer, terminal, git
-- helpers and the pickers. Plugin setup lives in snacks-config.lua, which must
-- load first because these call the global `Snacks`.
local utils = require("utils")
local picker_test_filter = require("utils.picker_test_filter")
local vcs_files = require("utils.vcs-files")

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

vim.keymap.set("n", "<leader>gf", vcs_files.files, { desc = "Git / JJ Files" })

vim.keymap.set("n", "<leader>gc", vcs_files.changed_picker, { desc = "Changed Files" })

vim.keymap.set("n", "<leader>gw", function()
	require("utils.worktrees").pick()
end, { desc = "Worktree (switch)" })

vim.keymap.set("n", "<leader>gW", function()
	require("utils.worktrees").create()
end, { desc = "Worktree (new)" })

vim.keymap.set("n", "<leader>gq", function()
	require("utils.worktrees").close()
end, { desc = "Worktree (close)" })

require("utils.bracket-repeat").map_pair({ "n" }, "<leader>]f", "<leader>[f", function()
	vcs_files.navigate(1)
end, function()
	vcs_files.navigate(-1)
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
