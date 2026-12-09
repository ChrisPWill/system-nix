local M = {}
local utils = require("utils")
local picker_test_filter = require("utils.picker_test_filter")

function M.on_attach(client, bufnr)
	-- kotlin-lsp imports sizeable Gradle workspaces and serializes these extra
	-- requests with completion. Tree-sitter still provides structural navigation,
	-- while inlay hints remain available on demand via <leader>ti.
	local is_kotlin_lsp = client.name == "kotlin_lsp"

	if client.server_capabilities.documentSymbolProvider and not is_kotlin_lsp then
		require("nvim-navic").attach(client, bufnr)
	end

	local which_key_specs = {}
	local nmap = function(keys, func, desc, extras)
		if desc then
			desc = "LSP: " .. desc
		end
		local config = extras or {}
		config.buffer = bufnr
		config.desc = desc
		vim.keymap.set("n", keys, func, config)
		table.insert(which_key_specs, { keys, desc = desc })
	end

	-- speed up gr by removing inbuilts
	pcall(vim.keymap.del, "n", "grn", { buffer = bufnr })
	pcall(vim.keymap.del, "n", "grr", { buffer = bufnr })
	pcall(vim.keymap.del, "n", "gra", { buffer = bufnr })
	pcall(vim.keymap.del, "n", "gri", { buffer = bufnr })
	pcall(vim.keymap.del, "n", "grt", { buffer = bufnr })
	pcall(vim.keymap.del, "n", "grx", { buffer = bufnr })

	nmap("<leader>rn", function()
		return ":IncRename " .. vim.fn.expand("<cword>")
	end, "Rename", { expr = true })

	nmap("<leader>a", function()
		if vim.bo.filetype == "rust" then
			vim.cmd.RustLsp("codeAction")
		else
			require("actions-preview").code_actions()
		end
	end, "Code Actions")

	-- Replaces Neovim's default `grx`, which had to be removed so `gr` fires
	-- immediately. `<leader>c` is the Code group and `cl` is unused there.
	if client.server_capabilities.codeLensProvider then
		nmap("<leader>cl", vim.lsp.codelens.run, "Code Lens (Run)")
	end

	nmap("gd", vim.lsp.buf.definition, "Definition")
	nmap("gy", vim.lsp.buf.type_definition, "Type Definition")

	if nixCats("general") then
		require("snacks")
		-- Test results are hidden by default; <M-t> in the picker shows them.
		nmap("gr", function()
			picker_test_filter.picker("lsp_references")
		end, "References (no tests)")
		nmap("gI", function()
			picker_test_filter.picker("lsp_implementations")
		end, "Implementation (no tests)")
		nmap("<leader>s", function()
			Snacks.picker.lsp_symbols()
		end, "Symbols (Document)")
		nmap("<leader>/s", function()
			Snacks.picker.lsp_symbols()
		end, "Symbols (Document)")
		nmap("<leader>S", function()
			picker_test_filter.picker("lsp_workspace_symbols")
		end, "Symbols (Workspace, no tests)")
		nmap("<leader>/S", function()
			picker_test_filter.picker("lsp_workspace_symbols")
		end, "Symbols (Workspace, no tests)")
	end

	nmap("K", function()
		if vim.bo.filetype == "rust" then
			vim.cmd.RustLsp({ "hover", "actions" })
		else
			vim.lsp.buf.hover()
		end
	end, "Hover")
	nmap("<C-k>", vim.lsp.buf.signature_help, "Signature")
	if client.server_capabilities.inlayHintProvider then
		if not is_kotlin_lsp then
			vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
		end
	end
	nmap("<leader>ti", function()
		vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
	end, "Inlay Hints")

	nmap("gD", vim.lsp.buf.declaration, "Declaration")
	nmap("<leader>Wa", vim.lsp.buf.add_workspace_folder, "Workspace (Add Folder)")
	nmap("<leader>Wr", vim.lsp.buf.remove_workspace_folder, "Workspace (Remove Folder)")
	nmap("<leader>Wl", function()
		print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
	end, "Workspace (List Folders)")

	vim.api.nvim_buf_create_user_command(bufnr, "Format", function(_)
		vim.lsp.buf.format()
	end, { desc = "Format (LSP)" })

	if not vim.b[bufnr].lsp_which_key_registered then
		local registered = utils.registerWhichKey(which_key_specs, bufnr)
		vim.b[bufnr].lsp_which_key_registered = registered
	end
end

-- rustaceanvim configures itself from vim.g and attaches its own client, so
-- it needs our on_attach handed over rather than going through lspconfig.
function M.configure_rustaceanvim()
	vim.g.rustaceanvim = {
		server = {
			on_attach = M.on_attach,
		},
	}
end

return M
