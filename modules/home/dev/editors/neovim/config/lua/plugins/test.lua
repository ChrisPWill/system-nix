local utils = require("utils")

return {
	{
		"neotest",
		enabled = nixCats("general") or false,
		event = "DeferredUIEnter",
		after = function()
			local adapters = {}
			local path_checkable = {}
			if nixCats("python") then
				local adapter = require("neotest-python")({
					runner = "unittest",
				})
				table.insert(adapters, adapter)
				table.insert(path_checkable, adapter)
			end
			if nixCats("rust") then
				table.insert(adapters, require("rustaceanvim.neotest"))
			end
			if nixCats("cpp") then
				local adapter = require("neotest-ctest").setup({
					-- Any options here
				})
				table.insert(adapters, adapter)
				table.insert(path_checkable, adapter)
			end
			if nixCats("java") then
				local adapter = require("neotest-java")({})
				table.insert(adapters, adapter)
				table.insert(path_checkable, adapter)
			end
			if nixCats("kotlin") then
				table.insert(adapters, require("neotest-kotlin"))
				table.insert(path_checkable, require("neotest-kotlin"))
			end
			-- LSP pickers hide test results using these adapters' is_test_file.
			-- rustaceanvim is not in path_checkable: its adapter is built
			-- around cargo targets, not a cheap path check, so tests/ is
			-- caught by the fallback patterns instead.
			require("utils.picker_test_filter").set_adapters(path_checkable)
			require("neotest").setup({
				log_level = vim.log.levels.DEBUG,
				adapters = adapters,
				watch = {
					symbol_queries = {
						kotlin = [[
							(import_header (identifier) @symbol)
							(class_declaration (type_identifier) @symbol)
							(function_declaration (simple_identifier) @symbol)
						]],
					},
				},
			})

			utils.nmap("<leader>ctt", require("neotest").run.run, "Test (Nearest)")
			utils.nmap("<leader>cT", function()
				require("neotest").run.run(vim.fn.expand("%"))
			end, "Test (File)")
			utils.nmap("<leader>ctw", require("neotest").watch.toggle, "Test (Watch)")
			utils.nmap("<leader>cts", require("neotest").run.stop, "Test (Stop)")
			utils.nmap("<leader>tt", require("neotest").summary.toggle, "Test Summary")
		end,
	},
	{
		"neotest-python",
		enabled = nixCats("python") or false,
		on_require = { "neotest-python" },
	},
	{
		"neotest-ctest",
		enabled = nixCats("cpp") or false,
		on_require = { "neotest-ctest" },
	},
	{
		"neotest-java",
		enabled = nixCats("java") or false,
		on_require = { "neotest-java" },
	},
	{
		"neotest-kotlin",
		enabled = nixCats("kotlin") or false,
		on_require = { "neotest-kotlin" },
	},
}
