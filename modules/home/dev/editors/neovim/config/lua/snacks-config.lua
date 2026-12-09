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
