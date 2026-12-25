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
-- Marks collector
-- =============================================================================

T["marks"] = MiniTest.new_set()

T["marks"]["yields nothing when no marks set"] = function()
	local bufnr = helpers.create_buf({ "line one", "line two", "line three" })
	helpers.set_cursor(1, 0)

	-- Delete all marks in buffer
	vim.cmd("delmarks!")

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local ms = {}

	local collector = require("smart-motion.collectors.marks")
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

	expect.equality(#results, 0)
end

T["marks"]["yields local marks"] = function()
	local bufnr = helpers.create_buf({ "line one", "line two", "line three" })
	helpers.set_cursor(1, 0)

	-- Set some marks
	helpers.set_cursor(1, 0)
	vim.cmd("mark a")
	helpers.set_cursor(3, 0)
	vim.cmd("mark b")

	helpers.set_cursor(1, 0) -- reset cursor
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local ms = {}

	local collector = require("smart-motion.collectors.marks")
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

	expect.equality(#results >= 2, true)
	expect.equality(results[1].type, "mark")
	expect.no_equality(results[1].metadata.mark_name, nil)

	-- Cleanup
	vim.cmd("delmarks!")
end

T["marks"]["filters local only when marks_local_only set"] = function()
	local bufnr = helpers.create_buf({ "line one", "line two" })
	helpers.set_cursor(1, 0)

	vim.cmd("mark a")

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local ms = { marks_local_only = true }

	local collector = require("smart-motion.collectors.marks")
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

	-- All results should be local (not global)
	for _, r in ipairs(results) do
		expect.equality(r.metadata.is_global, false)
	end

	vim.cmd("delmarks!")
end

T["marks"]["g' goes to a global mark"] = function()
	local opts = {
		lines = { "line one", "line two", "line three" },
		cursor = { 1, 0 },
		config = { presets = { marks = true } },
		before = 'vim.cmd("file /tmp/marks-test.txt") vim.cmd("3mark A")',
	}
	expect.equality(helpers.press("g'f", opts).cursor, { 3, 0 })
end

T["marks"]["g' goes to a global mark in another window"] = function()
	local opts = {
		lines = { "line one", "line two", "line three" },
		cursor = { 1, 0 },
		config = { presets = { marks = true } },
		before = [[
			vim.cmd("file /tmp/marks-test-1.txt")
			vim.cmd("belowright new /tmp/marks-test-2.txt")
			vim.api.nvim_buf_set_lines(0, 0, -1, false, { "a", "b", "c", "d" })
			vim.cmd("4mark B")
			vim.cmd("wincmd k")
		]],
	}
	-- Only one label, on the window that shows the mark
	local result = helpers.press("g'f", opts)
	expect.equality(result.lines, { "a", "b", "c", "d" })
	expect.equality(result.cursor, { 4, 0 })
	expect.equality(helpers.press("g'j", opts).lines, { "line one", "line two", "line three" })
end

T["marks"]["has metadata"] = function()
	local collector = require("smart-motion.collectors.marks")
	expect.no_equality(collector.metadata, nil)
	expect.no_equality(collector.metadata.label, nil)
	expect.no_equality(collector.metadata.description, nil)
end

return T
