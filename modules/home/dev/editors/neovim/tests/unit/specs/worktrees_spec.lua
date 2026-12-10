local source = debug.getinfo(1, "S").source:sub(2)
local specs_dir = vim.fs.dirname(source)
local unit_dir = vim.fs.dirname(specs_dir)
local config_root = vim.fs.dirname(vim.fs.dirname(unit_dir)) .. "/config/lua"
package.path = unit_dir .. "/?.lua;" .. config_root .. "/?.lua;" .. config_root .. "/?/init.lua;" .. package.path

local h = require("helpers")
local worktrees = require("utils.worktrees")

local function read(name)
	local file = assert(io.open(unit_dir .. "/fixtures/worktrees/" .. name))
	local text = file:read("*a")
	file:close()
	return text
end

-- jj: a workspace with an empty description must still be listed.
local jj = worktrees.parse_jj_list(read("jj-workspace-list.txt"))
h.assert_equal(#jj, 3, "jj workspace count")
h.assert_equal(jj[1].name, "default", "first jj workspace")
h.assert_equal(jj[1].description, "feat: something", "jj description")
h.assert_equal(jj[2].name, "agent-kt", "workspace with empty description is kept")
h.assert_equal(jj[2].description, "", "empty jj description")
h.assert_equal(jj[3].commit, "ab12cd34", "jj commit")

-- git: branch is the description, a detached worktree has none.
local git = worktrees.parse_git_porcelain(read("git-porcelain.txt"))
h.assert_equal(#git, 2, "git worktree count")
h.assert_equal(git[1].root, "/Users/me/repo", "git root")
h.assert_equal(git[1].name, "repo", "git name is the directory")
h.assert_equal(git[1].commit, "5f2787b0", "git commit is abbreviated")
h.assert_equal(git[1].description, "main", "git branch")
h.assert_nil(git[2].description, "detached worktree has no branch")

-- Names become directory suffixes, so they must be filesystem-safe.
h.assert_equal(worktrees.slug("Fix the Bug!"), "fix-the-bug", "slug punctuation and case")
h.assert_equal(worktrees.slug("  --kotlin/heap  "), "kotlin-heap", "slug trims separators")
h.assert_equal(worktrees.slug("!!!"), "", "slug of only punctuation is empty")
h.assert_equal(worktrees.destination("/code/repo", "fix"), "/code/repo-fix", "destination is a sibling")

-- Closing a worktree must not stop a sibling's servers: "/code/repo-fix" is
-- not inside "/code/repo".
h.assert_true(worktrees.is_under("/code/repo", "/code/repo"), "root itself")
h.assert_true(worktrees.is_under("/code/repo", "/code/repo/app/src"), "nested path")
h.assert_true(not worktrees.is_under("/code/repo", "/code/repo-fix"), "sibling with shared prefix")
local clients = {
	{ name = "kotlin_lsp", root_dir = "/code/repo/app" },
	{ name = "nixd", config = { root_dir = "/code/repo" } },
	{ name = "kotlin_lsp", root_dir = "/code/repo-fix" },
	{ name = "lua_ls" },
}
local under = worktrees.clients_under("/code/repo", clients)
h.assert_equal(#under, 2, "only clients rooted inside the worktree")
h.assert_equal(under[2].name, "nixd", "root_dir falls back to config.root_dir")

print("worktrees_spec: all assertions passed")
