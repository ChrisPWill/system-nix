--- Snacks LSP pickers (references, implementations, workspace symbols) that
--- hide test code by default, with <M-t> inside the picker to show it.
---
--- Language servers have no "exclude tests" option, so results are filtered
--- by path after the fact. Test files are recognised in two layers:
---   1. neotest adapters' `is_test_file`, which read each language's own
---      conventions (Gradle source sets, pytest naming, ...) so we don't
---      duplicate them.
---   2. A short pattern list for languages with no adapter (TypeScript, Go).
--- Inline tests (Rust `#[cfg(test)]`) share a file with production code, so a
--- path check cannot see them.
local M = {}

---@type { is_test_file: fun(path: string): boolean }[]
local adapters = {}

-- Lua patterns, matched against the absolute path.
local PATTERNS = {
	"/src/test%w*/", -- Gradle/Maven: test, testFixtures
	"/src/%l+Test/", -- Gradle custom source sets: integrationTest, functionalTest
	"/__tests__/",
	"/tests?/",
	"%.test%.[cm]?[jt]sx?$",
	"%.spec%.[cm]?[jt]sx?$",
	"_test%.go$",
}

--- Called from test.lua once the neotest adapters exist, so this module reads
--- whatever adapters the config enables rather than keeping its own list.
---@param list { is_test_file?: fun(path: string): boolean }[]
function M.set_adapters(list)
	adapters = vim.tbl_filter(function(adapter)
		return type(adapter.is_test_file) == "function"
	end, list)
end

---@param file string absolute path
---@return boolean
function M.is_test_file(file)
	for _, adapter in ipairs(adapters) do
		-- A misbehaving adapter must not break navigation.
		local ok, result = pcall(adapter.is_test_file, file)
		if ok and result then
			return true
		end
	end
	for _, pattern in ipairs(PATTERNS) do
		if file:find(pattern) then
			return true
		end
	end
	return false
end

local function item_file(item)
	if not item.file then
		return nil
	end
	-- Snacks items carry paths relative to item.cwd when one is set.
	if item.cwd and not vim.startswith(item.file, "/") then
		return vim.fs.joinpath(item.cwd, item.file)
	end
	return item.file
end

--- Snacks `transform`: returning false drops the item.
local function transform(item, ctx)
	if not ctx.picker.opts.hide_tests then
		return true
	end
	local file = item_file(item)
	return not (file and M.is_test_file(file))
end

local function toggle_tests(picker)
	picker.opts.hide_tests = not picker.opts.hide_tests
	-- Re-runs the finder, so the LSP request is repeated; the filter lives in
	-- the finder, not the matcher.
	picker:find({ refresh = true })
	vim.notify(picker.opts.hide_tests and "Tests hidden" or "Tests shown", vim.log.levels.INFO, {
		title = "LSP picker",
	})
end

--- Open a Snacks LSP picker with test results hidden.
---@param source "lsp_references"|"lsp_implementations"|"lsp_workspace_symbols"
function M.picker(source)
	Snacks.picker[source]({
		hide_tests = true,
		transform = transform,
		actions = { toggle_tests = toggle_tests },
		win = {
			input = { keys = { ["<M-t>"] = { "toggle_tests", mode = { "i", "n" }, desc = "Toggle tests" } } },
			list = { keys = { ["<M-t>"] = "toggle_tests" } },
		},
	})
end

return M
