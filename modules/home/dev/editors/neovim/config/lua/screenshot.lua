-- Copy the visual selection to the clipboard as a syntax-highlighted image.
-- `silicon` comes from the `general` runtime dependencies in nixcats-package.nix.
-- Experimental and known to be buggy.
vim.keymap.set("v", "<leader>cs", function()
	local ft = vim.bo.filetype
	vim.cmd("'<,'>w !silicon --to-clipboard --language " .. ft)
end, { desc = "Take screenshot of selection" })
