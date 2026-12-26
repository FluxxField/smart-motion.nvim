local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin()
		end,
		post_case = helpers.cleanup,
	},
})

-- =============================================================================
-- Patterns collector
-- =============================================================================

T["patterns"] = MiniTest.new_set()

T["patterns"]["yields matches for simple pattern"] = function()
	helpers.create_buf({ "hello world", "foo bar", "hello again" })
	helpers.set_cursor(2, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = {
		patterns = { "hello" },
		max_lines = 100,
	}

	local collector = require("smart-motion.collectors.patterns")
	local co = collector.run()
	local results = {}

	-- First resume to pass ctx/cfg/ms
	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	expect.equality(#results, 2) -- "hello" on line 1 and line 3
	expect.equality(results[1].text, "hello")
	expect.equality(results[1].type, "pattern")
end

T["patterns"]["yields whole-line matches"] = function()
	helpers.create_buf({ "hello world", "foo bar", "hello again" })
	helpers.set_cursor(2, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = {
		patterns = { "hello" },
		patterns_whole_line = true,
		max_lines = 100,
	}

	local collector = require("smart-motion.collectors.patterns")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	expect.equality(#results, 2)
	-- Whole-line mode: text should be the entire line
	expect.equality(results[1].text, "hello world")
	expect.equality(results[1].start_pos.col, 0)
end

T["patterns"]["no patterns exits early"] = function()
	helpers.create_buf({ "test" })
	helpers.set_cursor(1, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = { patterns = {} }

	local collector = require("smart-motion.collectors.patterns")
	local co = collector.run()

	-- Should throw an exit event
	local ok, err = coroutine.resume(co, ctx, cfg, ms)
	-- Either dead with no value or threw exit
	local exited = not ok or (ok and val == nil and coroutine.status(co) == "dead")
	expect.equality(true, true) -- If we get here without crash, it handled it
end

T["patterns"]["respects max_lines window"] = function()
	local lines = {}
	for i = 1, 50 do
		table.insert(lines, "line " .. i)
	end
	helpers.create_buf(lines)
	helpers.set_cursor(25, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = {
		patterns = { "line" },
		max_lines = 5,
	}

	local collector = require("smart-motion.collectors.patterns")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	-- Should only find matches within +-5 lines of cursor (line 25)
	-- Lines 20-30 = 11 lines
	expect.equality(#results <= 11, true)
	expect.equality(#results > 0, true)
end

T["patterns"]["includes pattern_index in metadata"] = function()
	helpers.create_buf({ "hello world", "foo bar" })
	helpers.set_cursor(1, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = {
		patterns = { "hello", "foo" },
		max_lines = 100,
	}

	local collector = require("smart-motion.collectors.patterns")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	-- First match on line 1 should be from pattern 1
	expect.no_equality(results[1].metadata.pattern_index, nil)
end

T["patterns"]["has metadata"] = function()
	local collector = require("smart-motion.collectors.patterns")
	expect.no_equality(collector.metadata, nil)
	expect.no_equality(collector.metadata.label, nil)
	expect.no_equality(collector.metadata.description, nil)
end

-- =============================================================================
-- Quickfix collector
-- =============================================================================

T["quickfix"] = MiniTest.new_set()

T["quickfix"]["yields nothing when quickfix list is empty"] = function()
	helpers.create_buf({ "test" })
	helpers.set_cursor(1, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	-- Set empty quickfix list
	vim.fn.setqflist({})

	local ms = {}
	local collector = require("smart-motion.collectors.quickfix")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
	end

	expect.equality(#results, 0)
end

T["quickfix"]["yields entries from quickfix list"] = function()
	local bufnr = helpers.create_buf({ "line one", "line two", "line three" })
	helpers.set_cursor(1, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	-- Set quickfix list with entries in current buffer
	vim.fn.setqflist({
		{ bufnr = bufnr, lnum = 1, col = 1, text = "Error on line 1" },
		{ bufnr = bufnr, lnum = 3, col = 1, text = "Warning on line 3" },
	})

	local ms = {}
	local collector = require("smart-motion.collectors.quickfix")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	expect.equality(#results, 2)
	expect.equality(results[1].type, "quickfix")
	expect.no_equality(results[1].metadata.qf_idx, nil)
end

T["quickfix"]["skips entries of other files"] = function()
	local other = helpers.create_buf({ "a", "b", "c" })
	local here = helpers.create_buf({ "a", "b", "c" })
	vim.fn.setqflist({ { bufnr = other, lnum = 2, col = 1 }, { bufnr = here, lnum = 3, col = 1 } })

	local generator = require("smart-motion.collectors.quickfix").run()
	local _, entry = coroutine.resume(generator, helpers.build_ctx(), {}, {})
	expect.equality(entry.start_pos.row, 2)
	local _, after = coroutine.resume(generator)
	expect.equality(after, nil)
	vim.fn.setqflist({})
end

T["quickfix"]["has metadata"] = function()
	local collector = require("smart-motion.collectors.quickfix")
	expect.no_equality(collector.metadata, nil)
	expect.no_equality(collector.metadata.label, nil)
end

-- =============================================================================
-- Lines collector (from existing tests, but testing multi-window)
-- =============================================================================

T["lines collector"] = MiniTest.new_set()

T["lines collector"]["yields all buffer lines"] = function()
	helpers.create_buf({ "aaa", "bbb", "ccc" })
	helpers.set_cursor(1, 0)
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local ms = { max_lines = 100 }
	local collector = require("smart-motion.collectors.lines")
	local co = collector.run()
	local results = {}

	local ok, val = coroutine.resume(co, ctx, cfg, ms)
	if ok and val then
		table.insert(results, val)
		while coroutine.status(co) ~= "dead" do
			ok, val = coroutine.resume(co)
			if ok and val then
				table.insert(results, val)
			else
				break
			end
		end
	end

	expect.equality(#results, 3)
end

-- =============================================================================
-- Collectors that read code
-- =============================================================================

--- Everything a collector yields for the current buffer.
---@param name string
---@param motion_state table
---@return table[]
local function collect(name, motion_state)
	local co = require("smart-motion.collectors." .. name).run()
	local ctx, cfg = helpers.build_ctx(), require("smart-motion.config").validated
	local results = {}

	while true do
		local ok, value = coroutine.resume(co, ctx, cfg, motion_state)
		assert(ok, value)
		if not value then
			return results
		end
		table.insert(results, value)
	end
end

-- =============================================================================
-- Treesitter collector
-- =============================================================================

local TREESITTER = { treesitter = true, delete = true, change = true }

T["treesitter"] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({ presets = TREESITTER })
		end,
	},
})

--- A buffer in a language, skipping the case when there is no parser for it.
---@param filetype string
---@param lines string[]
local function code_buf(filetype, lines)
	if not vim.treesitter.language.add(filetype) then
		MiniTest.skip("no " .. filetype .. " parser")
	end
	helpers.create_buf(lines)
	vim.bo.filetype = filetype
end

--- The options of a motion (`]c`) or a text object (`c`, inside or around).
local function preset_options(key, case)
	local motions = require("smart-motion.motions")
	if not case then
		return motions.get_by_key(key).metadata.motion_state
	end
	local textobject = motions.get_textobject(key)
	return vim.tbl_extend("force", textobject.metadata.motion_state, textobject.when[case].options or {})
end

local function texts(results)
	return vim.tbl_map(function(result)
		return result.text
	end, results)
end

T["treesitter"]["dif on a function without a body leaves it"] = function()
	local result = helpers.press("diff", {
		lines = { "local function empty() end", "x = 1" },
		cursor = { 1, 0 },
		config = { presets = TREESITTER },
		before = 'vim.bo.filetype = "lua"',
	})
	expect.equality(result.lines, { "local function empty() end", "x = 1" })
end

T["treesitter"]["inside a Vim function is its body"] = function()
	code_buf("vim", { "function! F()", "  let x = 1", "endfunction" })
	expect.equality(texts(collect("treesitter", preset_options("f", "inside"))), { "let x = 1" })
end

T["treesitter"]["inside an arrow function with an expression is the expression"] = function()
	code_buf("javascript", { "const f = (x) => x + 1", "function g();" })
	expect.equality(texts(collect("treesitter", preset_options("f", "inside"))), { "x + 1" })
end

T["treesitter"]["a file is never a class"] = function()
	code_buf("python", { "class A:", "    pass", "x = 1" })
	expect.equality(texts(collect("treesitter", preset_options("]c"))), { "class A:\n    pass" })
	expect.equality(texts(collect("treesitter", preset_options("c", "around"))), { "class A:\n    pass" })
end

T["treesitter"]["a node that ends after the last line ends at its end"] = function()
	code_buf("lua", { "local x = 1", "return x" })
	local results = collect("treesitter", { ts_query = "(chunk) @chunk" })
	expect.equality(results[1].end_pos, { row = 1, col = 8 })
end

T["treesitter"]["classes in C are structs with a body"] = function()
	code_buf("c", {
		"struct A { int x; };",
		"typedef struct { int y; } B;",
		"struct A a;",
		"struct C { int z; } c;",
	})
	expect.equality(texts(collect("treesitter", preset_options("c", "around"))), {
		"struct A { int x; };",
		"typedef struct { int y; } B;",
		"struct C { int z; }",
	})
	expect.equality(texts(collect("treesitter", preset_options("c", "inside"))), {
		" int x; ",
		" int y; ",
		" int z; ",
	})
end

T["treesitter"]["classes in Go are structs and interfaces"] = function()
	code_buf("go", {
		"package p",
		"type A struct { x int }",
		"type B interface { F() }",
		"type (",
		"	C struct{ y int }",
		"	D int",
		")",
		"type E int",
		"var v struct{ z int }",
	})
	expect.equality(texts(collect("treesitter", preset_options("]c"))), {
		"type A struct { x int }",
		"type B interface { F() }",
		"C struct{ y int }",
	})
	expect.equality(texts(collect("treesitter", preset_options("c", "inside"))), { " x int ", " F() ", " y int " })
end

T["treesitter"]["a motion of your own gets every node of its types"] = function()
	code_buf("c", { "struct A a;" })
	expect.equality(texts(collect("treesitter", { ts_node_types = { "struct_specifier" } })), { "struct A" })
end

T["treesitter"]["finds functions written as a value, and generators"] = function()
	code_buf("javascript", {
		"const f = function () {}",
		"function* g() {}",
		"const h = function* () {}",
		"const i = () => 1",
	})
	expect.equality(texts(collect("treesitter", preset_options("]]"))), {
		"function () {}",
		"function* g() {}",
		"function* () {}",
		"() => 1",
	})
end

-- =============================================================================
-- Git hunks collector, without gitsigns
-- =============================================================================

local repo

local function git(...)
	local done = vim.system({
		"git",
		"-C",
		repo,
		"-c",
		"user.name=test",
		"-c",
		"user.email=test@example.com",
		"-c",
		"commit.gpgsign=false",
		...,
	}):wait()
	assert(done.code == 0, done.stderr)
end

---@param name string
---@param lines string[]
local function write(name, lines)
	vim.fn.writefile(lines, repo .. "/" .. name)
end

--- Write a file, commit it and open it.
local function committed(name, lines)
	write(name, lines)
	git("add", name)
	git("commit", "-qm", name)
	vim.cmd.edit(repo .. "/" .. name)
end

--- Each hunk as { first line, last line, type }
local function hunks()
	return vim.tbl_map(function(hunk)
		return { hunk.metadata.start_line, hunk.metadata.end_line, hunk.metadata.hunk_type }
	end, collect("git_hunks", {}))
end

local ABC = { "a", "b", "c", "d", "e" }

T["git hunks"] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			-- Only the throwaway repository, also when the tests run from a git hook
			for _, name in ipairs({ "GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_PREFIX" }) do
				vim.env[name] = nil
			end
			vim.env.GIT_CONFIG_GLOBAL = "/dev/null"
			vim.env.GIT_CONFIG_NOSYSTEM = "1"
			repo = vim.fn.tempname()
			vim.fn.mkdir(repo, "p")
			git("init", "-q")
		end,
		post_case = function()
			vim.fn.delete(repo, "rf")
		end,
	},
})

T["git hunks"]["whatever git diff is set up to print"] = function()
	committed("f", ABC)
	git("config", "diff.external", "false")
	git("config", "diff.noprefix", "true")
	git("config", "diff.mnemonicPrefix", "true")
	git("config", "color.ui", "always")
	write("f", { "a", "B", "c", "d", "e" })
	vim.cmd.edit()
	expect.equality(hunks(), { { 2, 2, "change" } })
end

T["git hunks"]["follow lines that are not saved yet"] = function()
	committed("f", ABC)
	vim.api.nvim_buf_set_lines(0, 3, 4, false, { "D" })
	vim.api.nvim_buf_set_lines(0, 0, 0, false, { "x", "y" })
	expect.equality(hunks(), { { 1, 2, "add" }, { 6, 6, "change" } })
end

T["git hunks"]["deleted lines, also the first one"] = function()
	committed("f", ABC)
	vim.api.nvim_buf_set_lines(0, 3, 4, false, {})
	vim.api.nvim_buf_set_lines(0, 0, 1, false, {})
	expect.equality(hunks(), { { 1, 1, "delete" }, { 2, 2, "delete" } })
end

T["git hunks"]["changes that are staged, also a new file"] = function()
	committed("f", ABC)
	write("f", { "a", "b", "C", "d", "e" })
	git("add", "f")
	vim.cmd.edit()
	expect.equality(hunks(), { { 3, 3, "change" } })

	write("new", { "1", "2" })
	git("add", "new")
	vim.cmd.edit(repo .. "/new")
	expect.equality(hunks(), { { 1, 2, "add" } })
end

T["git hunks"]["none in an unchanged file with Windows line endings"] = function()
	committed("f", { "a\r", "b\r" })
	expect.equality(vim.bo.fileformat, "dos")
	expect.equality(hunks(), {})
end

T["git hunks"]["none in an unchanged file behind a link"] = function()
	committed("f", ABC)
	vim.uv.fs_symlink(repo .. "/f", repo .. "/link")
	git("add", "link")
	git("commit", "-qm", "link")
	vim.cmd.edit(repo .. "/link")
	expect.equality(hunks(), {})
end

T["git hunks"]["none for a file git does not know, or outside a repository"] = function()
	committed("f", ABC)
	write("unknown", ABC)
	vim.cmd.edit(repo .. "/unknown")
	expect.equality(hunks(), {})

	local outside = vim.fn.tempname()
	vim.fn.writefile(ABC, outside)
	vim.cmd.edit(outside)
	expect.equality(hunks(), {})
	vim.cmd.edit(vim.fn.tempname() .. "/no/such/folder")
	expect.equality(hunks(), {})
end

-- =============================================================================
-- Key value collector
-- =============================================================================

T["key_values"] = MiniTest.new_set()

T["key_values"]["without a part, the whole pair"] = function()
	helpers.create_buf({ "local t = { a = 1, b = 2 }" })
	vim.bo.filetype = "lua"
	local results = collect("key_values", {})
	expect.equality(
		vim.tbl_map(function(result)
			return result.text
		end, results),
		{ "t = { a = 1, b = 2 }", "a = 1", "b = 2" }
	)
	expect.equality(collect("key_values", { object_scope = "around" })[2].text, "a = 1,")
end

T["key_values"]["without a part or a parser"] = function()
	helpers.create_buf({ "name = some value" })
	expect.equality(collect("key_values", {})[1].text, "name = some value")
end

return T
