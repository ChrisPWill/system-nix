vim.keymap.set("v", "<C-M-j>", ":m '>+1<CR>gv=gv", { desc = "Move Down" })
vim.keymap.set("v", "<C-M-k>", ":m '<-2<CR>gv=gv", { desc = "Move Up" })

-- Search & Select (Restoring native gn/gN functionality on Alt-n/N)
vim.keymap.set({ "n", "x" }, "<M-n>", "gn", { desc = "Search forward and select" })
vim.keymap.set({ "n", "x" }, "<M-N>", "gN", { desc = "Search backward and select" })

-- Scrolling
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Scroll Down" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "Scroll Up" })

-- Search
vim.keymap.set("n", "n", "nzzzv", { desc = "Next Search Result" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "Previous Search Result" })

-- Speed up gr by removing inbuilts (Neovim 0.11+). These are global
-- mappings, so they must be removed here; a buffer-local delete in on_attach
-- finds nothing to remove.
pcall(vim.keymap.del, "n", "grn")
pcall(vim.keymap.del, "n", "grr")
pcall(vim.keymap.del, "n", "gra")
pcall(vim.keymap.del, "n", "gri")
pcall(vim.keymap.del, "n", "grt")
pcall(vim.keymap.del, "n", "grx")

-- `gc` is the Helix "center of window" motion (see below). The built-in `gcc`
-- comment mapping is a longer mapping with the same prefix, so it would make
-- every `gc` wait out 'timeoutlen'. Commenting is <C-c> (mini.comment).
pcall(vim.keymap.del, "n", "gcc")

-- Remap for dealing with word wrap
vim.keymap.set("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })
vim.keymap.set("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })

-- Clipboard
vim.keymap.set({ "v", "x", "n" }, "<leader>y", '"+y', { noremap = true, silent = true, desc = "Yank to clipboard" })
vim.keymap.set(
	{ "n", "v", "x" },
	"<leader>Y",
	'"+yy',
	{ noremap = true, silent = true, desc = "Yank line to clipboard" }
)
vim.keymap.set({ "n", "v", "x" }, "<leader>p", '"+p', { noremap = true, silent = true, desc = "Paste from clipboard" })
vim.keymap.set("x", "<leader>P", '"_dP', { noremap = true, silent = true, desc = "Paste (Over selection)" })

-- ── Helix Alignment ──────────────────────────────────────────────────────────

-- Goto mode mappings
vim.keymap.set({ "n", "x", "o" }, "gh", "0", { desc = "Line start" })
vim.keymap.set({ "n", "x", "o" }, "gl", "$", { desc = "Line end" })
vim.keymap.set({ "n", "x", "o" }, "gs", "^", { desc = "First non-blank" })
vim.keymap.set({ "n", "x", "o" }, "ge", "G", { desc = "Last line" })
vim.keymap.set({ "n", "x", "o" }, "gt", "H", { desc = "Top of window" })
vim.keymap.set({ "n", "x", "o" }, "gb", "L", { desc = "Bottom of window" })
vim.keymap.set({ "n", "x", "o" }, "gc", "M", { desc = "Center of window" })
vim.keymap.set({ "n", "x", "o" }, "ga", "<C-^>", { desc = "Last accessed file" })
vim.keymap.set({ "n", "x", "o" }, "gf", "gf", { desc = "File under cursor" })
vim.keymap.set({ "n", "x", "o" }, "gm", function()
	require("snacks").picker.recent()
end, { desc = "Recent Files" })

-- Match mode
vim.keymap.set({ "n", "x", "o" }, "mm", "%", { desc = "Match bracket" })

-- Buffer navigation
vim.keymap.set("n", "gn", "<cmd>bnext<CR>", { desc = "Next buffer" })
vim.keymap.set("n", "gp", "<cmd>bprev<CR>", { desc = "Previous buffer" })

-- Tab navigation
vim.keymap.set("n", "<leader>]t", "<cmd>tabnext<CR>", { desc = "Next tab" })
vim.keymap.set("n", "<leader>[t", "<cmd>tabprev<CR>", { desc = "Previous tab" })

-- Diagnostic navigation
local bracket_repeat = require("utils.bracket-repeat")
bracket_repeat.map_pair({ "n" }, "]d", "[d", function()
	require("utils.diag").jump_next()
end, function()
	require("utils.diag").jump_prev()
end, { next_desc = "Next diagnostic (prioritized)", previous_desc = "Previous diagnostic (prioritized)" })

bracket_repeat.map_pair({ "n" }, "]D", "[D", function()
	require("utils.diag").jump_all_next()
end, function()
	require("utils.diag").jump_all_prev()
end, { next_desc = "Next diagnostic (any)", previous_desc = "Previous diagnostic (any)" })

for _, mode in ipairs({ "n", "x", "o" }) do
	vim.keymap.set(mode, "]]", function()
		bracket_repeat.repeat_move("next")
	end, { desc = "Repeat next bracket navigation" })
	vim.keymap.set(mode, "[[", function()
		bracket_repeat.repeat_move("previous")
	end, { desc = "Repeat previous bracket navigation" })
	vim.keymap.set(mode, "}", function()
		bracket_repeat.repeat_move("next")
	end, { desc = "Repeat next bracket navigation" })
	vim.keymap.set(mode, "{", function()
		bracket_repeat.repeat_move("previous")
	end, { desc = "Repeat previous bracket navigation" })
end

-- Diff windows (:DiffTool, jj dt) hold temp files gitsigns never attaches to,
-- so ]h / [h fall back to Vim's native change motion there.
for key, native in pairs({ ["]h"] = "]c", ["[h"] = "[c" }) do
	vim.keymap.set("n", key, function()
		if vim.wo.diff then
			vim.cmd.normal({ vim.v.count1 .. native, bang = true })
		end
	end, { desc = "Next/previous change (diff windows)" })
end

bracket_repeat.track_builtin_pairs()

-- Window management
vim.keymap.set("n", "<leader>w", "<C-w>", { desc = "Window management" })

-- Search forward for visually selected text
-- 'x' mode covers visual mode but not select mode
vim.keymap.set("x", "*", [[y/\V<C-R>=substitute(escape(@@, "/\\"), "\n", "\\\\n", "ge")<CR><CR>]], {
	desc = "Search forward for visually selected text",
})

-- Search backward for visually selected text
vim.keymap.set("x", "#", [[y?\V<C-R>=substitute(escape(@@, "?\\"), "\n", "\\\\n", "ge")<CR><CR>]], {
	desc = "Search backward for visually selected text",
})
