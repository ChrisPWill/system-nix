-- Coding-agent integration (<leader>A). Everything agent-specific lives in
-- this file and one line in nixcats-package.nix, so switching agents (e.g. to
-- sidekick.nvim) means writing another backend below, not touching keymaps.
--
-- A backend provides the plugin spec fields (`plugin`, `cmd`, `setup`) plus
-- `actions`: the neutral operations the <leader>A keymaps are built from.
-- Actions a backend doesn't support are simply omitted from its table.
-- claudecode.nvim keeps one terminal for the whole editor, but Claude's
-- sessions (and --resume) belong to the directory it starts in, and each
-- worktree is a different directory. `started_in` records where the running
-- terminal began so a switch to another worktree is noticed instead of the
-- tab silently talking to an agent working somewhere else.
local started_in

--- Run `proceed(is_running)` with a Claude terminal for this tab's directory.
--- If the running one belongs to another directory, ask before replacing it:
--- stopping it would interrupt whatever it is doing there.
local function with_agent_here(proceed)
	local terminal = require("claudecode.terminal")
	local here = vim.fn.getcwd()
	local bufnr = terminal.get_active_terminal_bufnr()

	if not bufnr then
		started_in = here
		return proceed(false)
	end
	if not started_in or started_in == here then
		return proceed(true)
	end

	vim.ui.select({ "Restart here", "Use the running one" }, {
		prompt = "Claude is running in " .. vim.fn.fnamemodify(started_in, ":~"),
	}, function(choice)
		if choice == "Restart here" then
			vim.api.nvim_buf_delete(bufnr, { force = true })
			started_in = here
			vim.schedule(function()
				proceed(false)
			end)
		elseif choice then
			proceed(true)
		end
	end)
end

-- Opens a terminal when needed, then sends `text`. Claude reads piped input
-- once its prompt is up, so a fresh terminal gets a delay to start.
local function ask(mode)
	local terminal = require("claudecode.terminal")
	if mode == "x" then
		vim.cmd("ClaudeCodeSend")
	end
	Snacks.input({ prompt = "Ask Claude" }, function(text)
		if not text or text == "" then
			return
		end
		with_agent_here(function(is_running)
			if is_running then
				terminal.send_to_terminal(text, { focus = true })
				return
			end
			terminal.open()
			vim.defer_fn(function()
				terminal.send_to_terminal(text, { focus = true })
			end, 1500)
		end)
	end)
end

-- A closed worktree's agent would otherwise keep running with nowhere to show.
vim.api.nvim_create_autocmd("User", {
	pattern = "WorktreeClosing",
	callback = function(args)
		local terminal = package.loaded["claudecode.terminal"]
		local bufnr = terminal and terminal.get_active_terminal_bufnr()
		if bufnr and started_in and require("utils.worktrees").is_under(args.data.root, started_in) then
			vim.api.nvim_buf_delete(bufnr, { force = true })
			started_in = nil
		end
	end,
})

local function command_here(command)
	return function()
		with_agent_here(function()
			vim.cmd(command)
		end)
	end
end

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
					-- The tab-local cwd, so each worktree's agent starts (and
					-- resumes sessions) in its own directory.
					cwd_provider = function()
						return vim.fn.getcwd()
					end,
				},
				diff_opts = { layout = "vertical" },
			})
		end,
		actions = {
			ask = { ask, "Ask (prompt)" },
			new_worktree = {
				function()
					require("utils.worktrees").create(function()
						ask("n")
					end)
				end,
				"New worktree and ask",
			},
			toggle = { command_here("ClaudeCode"), "Toggle" },
			focus = { command_here("ClaudeCodeFocus"), "Focus" },
			resume = { command_here("ClaudeCode --resume"), "Resume session" },
			continue = { command_here("ClaudeCode --continue"), "Continue last session" },
			model = { command_here("ClaudeCodeSelectModel"), "Select model" },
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
	new_worktree = { "W", "n" },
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
