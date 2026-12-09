-- [[ Setting options ]]
-- See `:help vim.o`
-- NOTE: You can change these options as you wish!

-- Sets how neovim will display certain whitespace characters in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
vim.o.list = true
vim.o.listchars = "tab:» ,trail:·,nbsp:␣"

-- Auto reload changed file if not modified
vim.o.autoread = true
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
	pattern = "*",
	-- checktime: checks if any buffers have been changed on disk
	command = "if mode() != 'c' | checktime | endif",
})

-- Set highlight on search
vim.o.hlsearch = true
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- Preview substitutions live, as you type!
vim.o.inccommand = "split"

-- Minimal number of screen lines to keep above and below the cursor.
vim.o.scrolloff = 10

-- Highlight the current line
vim.o.cursorline = true

-- Make line numbers default
vim.wo.number = true

-- Enable mouse mode
vim.o.mouse = "a"

-- Indent
-- NOTE: vim-sleuth is installed and handles dynamic detection per-project.
-- These settings serve as the global fallback.
vim.opt.cpoptions:append("I") -- Preserve indent on join
vim.o.expandtab = true
vim.o.autoindent = true
vim.o.tabstop = 2
vim.o.shiftwidth = 2

-- stops line wrapping from being confusing
vim.o.breakindent = true
vim.o.breakindentopt = "sbr,shift:1" -- shows the showbreak character, shifts by 1
vim.o.showbreak = "↪ "

-- Save undo history
vim.o.undofile = true

-- Case-insensitive searching UNLESS \C or capital in search
vim.o.ignorecase = true
vim.o.smartcase = true

-- Keep signcolumn on by default
vim.wo.signcolumn = "yes"
vim.wo.relativenumber = true

-- Decrease update time for swapfile
vim.o.updatetime = 250
vim.o.timeoutlen = 300

-- Set completeopt to have a better completion experience
vim.o.completeopt = "menu,preview,noselect"

-- NOTE: You should make sure your terminal supports this
vim.o.termguicolors = true

-- [[ Disable auto comment on enter ]]
-- See :help formatoptions
vim.api.nvim_create_autocmd("FileType", {
	desc = "remove formatoptions",
	callback = function()
		vim.opt.formatoptions:remove({ "c", "r", "o" })
	end,
})

-- [[ Highlight on yank ]]
-- See `:help vim.highlight.on_yank()`
local highlight_group = vim.api.nvim_create_augroup("YankHighlight", { clear = true })
vim.api.nvim_create_autocmd("TextYankPost", {
	callback = function()
		vim.highlight.on_yank()
	end,
	group = highlight_group,
	pattern = "*",
})

vim.g.netrw_liststyle = 0
vim.g.netrw_banner = 0

-- [[ Folding ]]
-- 'foldmethod'/'foldexpr' are window-local, so they must be set here at startup
-- rather than from a plugin's load hook: windows that already exist when a
-- lazy-loaded plugin runs would otherwise keep the default manual folding.
-- vim.treesitter.foldexpr() safely reports no folds until a parser is attached.
vim.o.foldenable = true
vim.o.foldlevelstart = 2
vim.o.foldmethod = "expr"
vim.o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
-- Structural fold summaries (a folded function shows its signature, an
-- if/else chain its branches, ...) with the line count at the end. Also
-- window-local, so set at startup for the same reason as above; the module is
-- only required when a fold is rendered, so this doesn't load treesitter early.
vim.o.foldtext = "v:lua.require'utils.treesitter.foldtext'.render()"

-- Nunjucks templates are Jinja-flavoured HTML.
vim.filetype.add({
	extension = {
		njk = "html.jinja",
	},
})

-- Rounded borders for every floating window that doesn't set its own (0.11+).
vim.o.winborder = "rounded"

-- Show the most severe diagnostics first in signs and virtual text. The
-- insert-mode hide and cursor-hold float live in autocmds.lua; diagnostic
-- config has no equivalent for either.
vim.diagnostic.config({ severity_sort = true })
