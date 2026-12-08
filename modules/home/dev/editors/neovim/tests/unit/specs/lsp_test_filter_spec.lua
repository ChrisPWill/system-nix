local source = debug.getinfo(1, "S").source:sub(2)
local specs_dir = vim.fs.dirname(source)
local unit_dir = vim.fs.dirname(specs_dir)
local config_root = vim.fs.dirname(vim.fs.dirname(unit_dir)) .. "/config/lua"
package.path = unit_dir .. "/?.lua;" .. config_root .. "/?.lua;" .. config_root .. "/?/init.lua;" .. package.path

local h = require("helpers")
local filter = require("utils.lsp_test_filter")

filter.set_adapters({})

-- Path fallback: languages with no neotest adapter.
local test_paths = {
	"/repo/app/src/test/kotlin/FooTest.kt",
	"/repo/app/src/integrationTest/kotlin/FooIT.kt",
	"/repo/app/src/testFixtures/kotlin/Fakes.kt",
	"/repo/web/src/__tests__/foo.ts",
	"/repo/web/src/foo.test.tsx",
	"/repo/web/src/foo.spec.ts",
	"/repo/svc/foo_test.go",
	"/repo/crate/tests/api.rs",
}
for _, path in ipairs(test_paths) do
	h.assert_true(filter.is_test_file(path), "should be a test file: " .. path)
end

-- Regression guard: "latest" ends in "test" but is not a test directory.
local prod_paths = {
	"/repo/app/src/main/kotlin/Foo.kt",
	"/repo/app/src/latest/Foo.kt",
	"/repo/web/src/foo.ts",
	"/repo/svc/foo.go",
}
for _, path in ipairs(prod_paths) do
	h.assert_true(not filter.is_test_file(path), "should not be a test file: " .. path)
end

-- Adapters are consulted first, and one that errors must not break filtering.
filter.set_adapters({
	{
		is_test_file = function()
			error("boom")
		end,
	},
	{
		is_test_file = function(path)
			return path:match("/checks/") ~= nil
		end,
	},
	{}, -- no is_test_file: ignored
})
h.assert_true(filter.is_test_file("/repo/checks/a.py"), "adapter verdict should count")
h.assert_true(not filter.is_test_file("/repo/app/a.py"), "adapter miss and no pattern match is production")
filter.set_adapters({})

-- Picker wiring: transform hides tests until the <M-t> action flips the flag.
local captured
_G.Snacks = { picker = {
	lsp_references = function(opts)
		captured = opts
	end,
} }
filter.picker("lsp_references")
h.assert_true(captured.hide_tests, "tests should be hidden by default")

local picker = { opts = captured }
local ctx = { picker = picker }
local test_item = { file = "/repo/app/src/test/kotlin/FooTest.kt" }
local prod_item = { file = "/repo/app/src/main/kotlin/Foo.kt" }
local relative_item = { file = "app/src/test/kotlin/FooTest.kt", cwd = "/repo" }

h.assert_equal(captured.transform(test_item, ctx), false, "test item hidden by default")
h.assert_true(captured.transform(prod_item, ctx), "production item kept")
h.assert_equal(captured.transform(relative_item, ctx), false, "relative path resolved against item.cwd")

local refreshed
picker.find = function(_, opts)
	refreshed = opts.refresh
end
captured.actions.toggle_tests(picker)
h.assert_true(refreshed, "toggle must refresh the finder")
h.assert_true(captured.transform(test_item, ctx), "test item shown after toggle")
captured.actions.toggle_tests(picker)
h.assert_equal(captured.transform(test_item, ctx), false, "test item hidden again after second toggle")

_G.Snacks = nil
print("lsp_test_filter_spec: all assertions passed")
