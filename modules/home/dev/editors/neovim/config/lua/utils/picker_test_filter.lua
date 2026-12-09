--- Snacks pickers (LSP results, file lists) that can hide test code, with
--- <M-t> inside the picker to show or hide it. Each call site chooses the
--- starting state: hidden for LSP navigation, where tests are usually noise;
--- shown for file finders, where you often want to open a test on purpose.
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

---@param item table Snacks picker item
---@param picker_opts table
---@return string?
local function item_file(item, picker_opts)
	if not item.file then
		return nil
	end
	if vim.startswith(item.file, "/") then
		return item.file
	end
	-- Relative paths need a root so the directory patterns (which start with
	-- "/") can match. File finders set item.cwd; custom `proc` finders such as
	-- the jj file list only set the picker's own cwd.
	local cwd = item.cwd or picker_opts.cwd or vim.uv.cwd()
	return vim.fs.joinpath(cwd, item.file)
end

--- Turn a source's own transform (function or Snacks transform name) into a
--- function, so the test filter can run after it. `smart` relies on
--- "unique_file", and the jj file list sets item.file in its transform, so the
--- filter must see the item they produce.
local function resolve(base)
	if type(base) == "string" then
		return require("snacks.picker.transform")[base]
	end
	return base
end

---@param base? string|function
local function make_transform(base)
	local inner = resolve(base)
	--- Snacks `transform`: returning false drops the item.
	return function(item, ctx)
		if inner then
			local result = inner(item, ctx)
			if result == false then
				return false
			end
			if type(result) == "table" then
				item = result
			end
		end
		if ctx.picker.opts.hide_tests then
			local file = item_file(item, ctx.picker.opts)
			if file and M.is_test_file(file) then
				return false
			end
		end
		return item
	end
end

local function toggle_tests(picker)
	picker.opts.hide_tests = not picker.opts.hide_tests
	-- Re-runs the finder, so an LSP request is repeated; the filter lives in
	-- the finder, not the matcher.
	picker:find({ refresh = true })
	vim.notify(picker.opts.hide_tests and "Tests hidden" or "Tests shown", vim.log.levels.INFO, {
		title = "Picker",
	})
end

---@class picker_test_filter.Opts: snacks.picker.Config
---@field hide_tests? boolean starting state; defaults to hidden

--- Open a Snacks picker whose test results can be toggled with <M-t>.
---@param source string Snacks.picker source name, e.g. "lsp_references", "files"
---@param opts? picker_test_filter.Opts extra Snacks options; a `transform` is kept and runs first
function M.picker(source, opts)
	opts = opts or {}
	local hide = opts.hide_tests
	if hide == nil then
		hide = true
	end
	Snacks.picker[source](vim.tbl_deep_extend("force", opts, {
		hide_tests = hide,
		transform = make_transform(opts.transform),
		actions = { toggle_tests = toggle_tests },
		win = {
			input = { keys = { ["<M-t>"] = { "toggle_tests", mode = { "i", "n" }, desc = "Toggle tests" } } },
			list = { keys = { ["<M-t>"] = "toggle_tests" } },
		},
	}))
end

return M
