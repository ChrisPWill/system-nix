-- Loaded eagerly, before the plugin specs, so every plugin that reads
-- highlight groups sees the final colours.
require("onedark").setup({})
vim.cmd.colorscheme("onedark")
