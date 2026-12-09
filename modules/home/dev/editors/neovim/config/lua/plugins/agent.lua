-- Coding-agent integration (<leader>A). Everything agent-specific lives in
-- this file and one line in nixcats-package.nix, so switching agents (e.g. to
-- sidekick.nvim) means writing another backend below, not touching keymaps.
--
-- A backend provides the plugin spec fields (`plugin`, `cmd`, `setup`) plus
-- `actions`: the neutral operations the <leader>A keymaps are built from.
-- Actions a backend doesn't support are simply omitted from its table.
local backends = {
	-- coder/claudecode.nvim: Claude Code connects back to Neovim over a local
	-- websocket, so it sees the current selection/file and proposes edits as
	-- native diffs.
	claudecode = {
		plugin = "claudecode.nvim",
		cmd = {
			"ClaudeCode",
			"ClaudeCodeFocus",
			"ClaudeCodeSelectModel",
			"ClaudeCodeAdd",
			"ClaudeCodeSend",
			"ClaudeCodeDiffAccept",
			"ClaudeCodeDiffDeny",
			"ClaudeCodeCloseAllDiffs",
		},
		setup = function()
			require("claudecode").setup({
				-- Moves focus to the agent after sending a selection, so the next
				-- keystroke is the prompt rather than a Neovim motion.
				focus_after_send = true,
				terminal = {
					provider = "snacks",
					split_side = "right",
					split_width_percentage = 0.35,
				},
				diff_opts = { layout = "vertical" },
			})
		end,
		actions = {
			-- Needs a running terminal to write into, so open one first if none
			-- exists. Claude reads piped input once its prompt is up; the delay
			-- covers startup, and the text is queued by the pty if it is short.
			ask = {
				function(mode)
					local terminal = require("claudecode.terminal")
					if mode == "x" then
						vim.cmd("ClaudeCodeSend")
					end
					Snacks.input({ prompt = "Ask Claude" }, function(text)
						if not text or text == "" then
							return
						end
						if terminal.get_active_terminal_bufnr() then
							terminal.send_to_terminal(text, { focus = true })
							return
						end
						terminal.open()
						vim.defer_fn(function()
							terminal.send_to_terminal(text, { focus = true })
						end, 1500)
					end)
				end,
				"Ask (prompt)",
			},
			toggle = { "<cmd>ClaudeCode<cr>", "Toggle" },
			focus = { "<cmd>ClaudeCodeFocus<cr>", "Focus" },
			resume = { "<cmd>ClaudeCode --resume<cr>", "Resume session" },
			continue = { "<cmd>ClaudeCode --continue<cr>", "Continue last session" },
			model = { "<cmd>ClaudeCodeSelectModel<cr>", "Select model" },
			add_file = { "<cmd>ClaudeCodeAdd %<cr>", "Add current file" },
			send_selection = { "<cmd>ClaudeCodeSend<cr>", "Send selection" },
			accept_diff = { "<cmd>ClaudeCodeDiffAccept<cr>", "Accept diff" },
			deny_diff = { "<cmd>ClaudeCodeDiffDeny<cr>", "Reject diff" },
		},
	},
}

local backend = backends.claudecode

-- action name -> { lhs suffix, mode(s) }. The double-tap `AA` is the most
-- frequent action; `Aa` asks a one-off question without leaving the buffer.
local layout = {
	toggle = { "A", "n" },
	ask = { "a", { "n", "x" } },
	focus = { "f", "n" },
	resume = { "r", "n" },
	continue = { "C", "n" },
	model = { "m", "n" },
	add_file = { "b", "n" },
	send_selection = { "s", "x" },
	accept_diff = { "y", "n" },
	deny_diff = { "n", "n" },
}

local keys = {}
for name, placement in pairs(layout) do
	local action = backend.actions[name]
	if action then
		local rhs = action[1]
		if type(rhs) == "function" then
			local fn = rhs
			-- Pass the mode through so one action can behave differently on a
			-- visual selection.
			rhs = function()
				local mode = vim.fn.mode():match("^[vV\22]") and "x" or "n"
				fn(mode)
			end
		end
		table.insert(keys, {
			"<leader>A" .. placement[1],
			rhs,
			mode = placement[2],
			desc = "Agent: " .. action[2],
		})
	end
end

return {
	{
		backend.plugin,
		enabled = nixCats("general") or false,
		cmd = backend.cmd,
		keys = keys,
		after = backend.setup,
	},
}
