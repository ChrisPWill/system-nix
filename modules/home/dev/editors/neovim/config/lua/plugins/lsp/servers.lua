local utils = require("utils")
local lsp_utils = require("plugins.lsp")

vim.api.nvim_create_autocmd("LspAttach", {
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		lsp_utils.on_attach(client, ev.buf)
	end,
})

return {
	{
		"nvim-lspconfig",
		enabled = nixCats("general") or false,
		-- the on require handler will be needed here if you want to use the
		-- fallback method of getting filetypes if you don't provide any
		on_require = { "lspconfig" },
		dep_of = { "typescript-tools.nvim" },
		-- define a function to run over all type(plugin.lsp) == table
		-- when their filetype trigger loads them
		lsp = function(plugin)
			vim.lsp.config(plugin.name, plugin.lsp or {})
			vim.lsp.enable(plugin.name)
		end,
	},
	{
		"tombi",
		enabled = nixCats("general") or false,
		lsp = {
			cmd = { "tombi", "lsp" },
			fileTypes = { "toml" },
			root_markers = { "tombi.toml", "pyproject.toml", ".git" },
		},
	},
	{
		"basedpyright",
		enabled = nixCats("python") or false,
		lsp = {
			fileTypes = { "python" },
		},
	},
	{
		"nushell",
		enabled = nixCats("general") or false,
		lsp = {
			fileTypes = { "nu" },
		},
	},
	{
		"ruff",
		enabled = nixCats("python") or false,
		lsp = {
			fileTypes = { "python" },
		},
	},
	{
		-- name of the lsp
		"lua_ls",
		enabled = nixCats("lua") or false,
		-- provide a table containing filetypes,
		-- and then whatever your functions defined in the function type specs expect.
		-- in our case, it just expects the normal lspconfig setup options.
		lsp = {
			-- if you provide the filetypes it doesn't ask lspconfig for the filetypes
			filetypes = { "lua" },
			settings = {
				Lua = {
					runtime = { version = "LuaJIT" },
					formatters = {
						ignoreComments = true,
					},
					signatureHelp = { enabled = true },
					diagnostics = {
						globals = { "nixCats", "vim" },
						disable = { "missing-fields" },
					},
					telemetry = { enabled = false },
				},
			},
		},
		-- also these are regular specs and you can use before and after and all the other normal fields
	},
	{
		"typescript-tools.nvim",
		enabled = function()
			return nixCats("node") and not utils.isDeno()
		end,
		ft = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
		on_require = { "typescript-tools" },
		after = function()
			require("typescript-tools").setup({
				on_attach = function(client, bufnr)
					-- Provided by prettierd and conform
					client.server_capabilities.documentFormattingProvider = false
					client.server_capabilities.documentRangeFormattingProvider = false

					lsp_utils.on_attach(client, bufnr)

					-- Custom TypeScript keymaps
					local keymaps = {
						{
							"<leader>cio",
							"<cmd>TSToolsOrganizeImports<CR>",
							"[C]ode [I]mport [O]rganise",
						},
						{ "<leader>cis", "<cmd>TSToolsSortImports<CR>", "[C]ode [I]mport [S]ort" },
						{
							"<leader>cim",
							"<cmd>TSToolsAddMissingImports<CR>",
							"[C]ode [I]mport [M]issing",
						},
						{ "<leader>cxa", "<cmd>TSToolsFixAll<CR>", "[C]ode Fi[x] [A]ll" },
						{ "<leader>cFe", "<cmd>TSToolsRenameFile<CR>", "[C]ode [F]ILE r[E]name" },
						{
							"<leader>cFr",
							"<cmd>TSToolsFileReferences<CR>",
							"[C]ode [F]ILE [R]eferences",
						},
					}
					local which_key_specs = {}
					for _, keymap in ipairs(keymaps) do
						utils.nmap(keymap[1], keymap[2], keymap[3], { buffer = bufnr })
						table.insert(which_key_specs, { keymap[1], desc = keymap[3] })
					end

					if not vim.b[bufnr].typescript_which_key_registered then
						local registered = utils.registerWhichKey(which_key_specs, bufnr)
						vim.b[bufnr].typescript_which_key_registered = registered
					end
				end,
				settings = {
					-- possible values: ("off"|"all"|"implementations_only"|"references_only")
					-- Disabled because it caused cursor to jump around
					code_lens = "off",
				},
			})
		end,
	},
	{
		"denols",
		enabled = function()
			return nixCats("node") and utils.isDeno()
		end,
		lsp = {
			filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact" },
			root_markers = { "deno.json", "deno.jsonc" },
		},
	},
	{
		"gopls",
		enabled = nixCats("go") or false,
		-- if you don't provide the filetypes it asks lspconfig for them using the function we set above
		lsp = {
			-- filetypes = { "go", "gomod", "gowork", "gotmpl" },
		},
	},
	{
		"nixd",
		enabled = nixCats("nix") or false,
		lsp = {
			filetypes = { "nix" },
			settings = {
				nixd = {
					-- nixd requires some configuration.
					-- luckily, the nixCats plugin is here to pass whatever we need!
					-- we passed this in via the `extra` table in our packageDefinitions
					-- for additional configuration options, refer to:
					-- https://github.com/nix-community/nixd/blob/main/nixd/docs/configuration.md
					nixpkgs = {
						-- in the extras set of your package definition:
						-- nixdExtras.nixpkgs = ''import ${pkgs.path} {}''
						expr = nixCats.extra("nixdExtras.nixpkgs") or [[import <nixpkgs> {}]],
					},
					options = {
						nixos = {
							-- nixdExtras.nixos_options = ''(builtins.getFlake "path:${builtins.toString inputs.self.outPath}").nixosConfigurations.configname.options''
							expr = nixCats.extra("nixdExtras.nixos_options"),
						},
						["home-manager"] = {
							-- nixdExtras.home_manager_options = ''(builtins.getFlake "path:${builtins.toString inputs.self.outPath}").homeConfigurations.configname.options''
							expr = nixCats.extra("nixdExtras.home_manager_options"),
						},
					},
					formatting = {
						command = { "alejandra" },
					},
					diagnostic = {
						suppress = {
							"sema-escaping-with",
						},
					},
				},
			},
		},
	},
	{
		"html",
		enabled = nixCats("web") or false,
		lsp = {
			filetypes = { "html", "templ" },
		},
	},
	{
		"cssls",
		enabled = nixCats("web") or false,
		lsp = {
			filetypes = { "css", "scss", "less" },
		},
	},
	{
		"graphql",
		enabled = nixCats("node") or false,
		lsp = {
			filetypes = { "graphql", "typescriptreact", "javascriptreact" },
		},
	},
	{
		"marksman",
		enabled = nixCats("general") or false,
		lsp = {
			filetypes = { "markdown", "markdown.mdx" },
		},
	},
	{
		"kotlin_lsp",
		enabled = nixCats("kotlin") or false,
		lsp = {
			-- Keep IntelliJ's indexes between server restarts. The server imports
			-- the Gradle/Maven workspace, so avoiding a broad VCS-root workspace
			-- is equally important for its request latency.
			--
			-- The server takes an exclusive lock on its system-path and exits with
			-- code 1 if another process holds it. A single shared path therefore
			-- broke whenever a second Neovim (e.g. the `review` build, or a
			-- long-lived one in another terminal) had already started a server.
			-- So the state directory is keyed by workspace root and by the Neovim
			-- binary: warm indexes survive restarts, and different editors or
			-- projects never contend for the same lock.
			cmd = function(dispatchers, config)
				local root = config.root_dir or vim.fn.getcwd()
				local key = vim.fn.sha256(root):sub(1, 12)
				local variant = vim.fs.basename(vim.v.progpath)
				local base = vim.fs.joinpath(vim.fn.stdpath("cache"), "kotlin-lsp", variant, key)
				vim.fn.mkdir(base, "p")
				return vim.lsp.rpc.start({ "kotlin-lsp", "--stdio", "--system-path", vim.fs.joinpath(base, "system") }, dispatchers, {
					cwd = config.cmd_cwd,
					-- A private user-home avoids JetBrains' global cache lock too.
					-- Gradle derives its default user home from `user.home`, so the
					-- override above would hide ~/.gradle (gradle.properties holds the
					-- corporate TLS trust-store settings). Pin it back explicitly.
					env = {
						-- The bundled intellij-server.vmoptions caps the heap at 2g, which
						-- a large Gradle workspace outgrows; find-usages then spends its
						-- time in GC. Later flags win, so this overrides that default.
						IJ_JAVA_OPTIONS = "-Duser.home=" .. vim.fs.joinpath(base, "home") .. " -Xmx6g",
						GRADLE_USER_HOME = vim.env.GRADLE_USER_HOME or vim.fs.joinpath(vim.uv.os_homedir(), ".gradle"),
					},
				})
			end,
			filetypes = { "kotlin" },
			root_markers = {
				"settings.gradle",
				"settings.gradle.kts",
				"build.gradle",
				"build.gradle.kts",
				"pom.xml",
			},
			workspace_required = true,
		},
	},
	{
		"jsonls",
		enabled = nixCats("general") or false,
		lsp = {
			filetypes = { "json", "jsonc" },
		},
	},
	{
		"yamlls",
		enabled = nixCats("general") or false,
		lsp = {
			filetypes = { "yaml", "yaml.dockerfile", "yaml.gitlab" },
			settings = {
				yaml = {
					schemaStore = {
						enable = true,
						url = "https://www.schemastore.org/api/json/catalog.json",
					},
					schemas = {
						["https://json.schemastore.org/github-workflow.json"] = "/.github/workflows/*",
						["https://json.schemastore.org/github-action.json"] = "/.github/actions/*",
					},
				},
			},
		},
	},
	{
		"tailwindcss",
		enabled = nixCats("web") or false,
		lsp = {
			filetypes = {
				"html",
				"javascript",
				"typescript",
				"javascriptreact",
				"typescriptreact",
				"css",
				"scss",
				"less",
			},
		},
	},
	{
		"bashls",
		enabled = nixCats("general") or false,
		lsp = {
			filetypes = { "sh", "bash", "zsh" },
		},
	},
	{
		"fish_lsp",
		enabled = nixCats("general") or false,
		lsp = {
			filetypes = { "fish" },
		},
	},
	{
		"clangd",
		enabled = nixCats("cpp") or false,
		lsp = {
			filetypes = { "c", "cpp", "h", "hpp", "objc", "objcpp", "cuda", "proto" },
		},
	},
}
