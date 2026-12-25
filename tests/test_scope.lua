-- How many lines a motion looks at: no more than its filter can show, unless a count asks for more

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({ presets = { words = true, lines = true, search = true, delete = true } })
			local lines = {}
			for i = 1, 400 do
				lines[i] = "word" .. i .. " x"
			end
			helpers.create_buf(lines)
			vim.api.nvim_win_set_height(0, 10)
			helpers.set_cursor(200, 0)
			vim.cmd("normal! zt")
		end,
		post_case = helpers.cleanup,
	},
})

--- The first and last line a collector gives to the rest of the pipeline
local function collected(motion, opts)
	motion = vim.tbl_extend("force", { collector = "lines", extractor = "words", visualizer = "hint_start" }, motion)
	require("smart-motion.motions").register_motion("scope_test", motion)
	local ctx, cfg, motion_state = require("smart-motion.core.engine.setup").run("scope_test", opts)

	local generator = require("smart-motion.core.registries"):get().collectors.get_by_name(motion.collector).run()
	local first, last
	while true do
		local ok, item = coroutine.resume(generator, ctx, cfg, motion_state)
		assert(ok, item)
		if not item then
			return { first, last }
		end
		first, last = first or item.line_number + 1, item.line_number + 1
	end
end

local PATTERNS = { collector = "patterns", metadata = { motion_state = { patterns = { "word\\d\\+" } } } }

T["filters for visible lines"] = function()
	for _, filter in ipairs({ "filter_visible", "filter_words_after_cursor", "filter_lines_before_cursor" }) do
		expect.equality(collected({ filter = filter }), { 200, 209 })
		expect.equality(collected(vim.tbl_extend("force", PATTERNS, { filter = filter })), { 200, 209 })
	end
end

T["filters for the cursor line"] = function()
	expect.equality(collected({ filter = "filter_words_on_cursor_line_after_cursor" }), { 200, 200 })
	expect.equality(collected({ filter = "filter_cursor_line_only" }), { 200, 200 })
end

T["a filter that says nothing gets max_lines around the cursor"] = function()
	expect.equality(collected({ filter = "default", metadata = { motion_state = { max_lines = 30 } } }), { 170, 230 })
end

T["a count looks past the visible lines, but not past the cursor line"] = function()
	local counted = { filter = "filter_words_after_cursor", count_passthrough = true }
	expect.equality(collected(counted, { count = 50 }), { 150, 250 })

	local on_line = { filter = "filter_words_on_cursor_line_after_cursor", count_passthrough = true }
	expect.equality(collected(on_line, { count = 50 }), { 200, 200 })
end

T["every visible line can still get a label"] = function()
	local ctx, cfg, motion_state = require("smart-motion.core.engine.setup").run("w")
	require("smart-motion.core.engine.pipeline").run(ctx, cfg, motion_state)
	local targets = motion_state.jump_targets
	expect.equality({ targets[1].text, targets[#targets].text, #targets }, { "x", "x", 19 })
	expect.equality(targets[#targets].start_pos.row + 1, 209)
end

return T
