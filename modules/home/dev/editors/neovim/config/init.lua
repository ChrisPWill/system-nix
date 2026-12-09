if vim.loader then
	vim.loader.enable()
end

-- NOTE: These 2 need to be set up before any plugins are loaded.
vim.g.mapleader = " "
vim.g.maplocalleader = " "

-- [[ Setting options ]]
require("global-options")

-- [[ Basic Keymaps ]]
require("keymaps")

require("theme")

require("snacks-config")
require("snacks-keymaps")

-- Load modularized plugins
require("plugins")

if nixCats("leet") then
	require("leet-config")
end

if nixCats("review") then
	require("review")
end

require("autocmds")
require("koji")
require("screenshot")

require("plugins.lsp").setup()
