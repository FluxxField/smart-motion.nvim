-- The one place that merges the rules of a motion, and the order it does that in

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({ presets = { words = true, delete = true, surround = true } })
			helpers.create_buf({ "one two three" })
		end,
		post_case = helpers.cleanup,
	},
})

local function registry(name)
	return require("smart-motion.core.registries"):get()[name]
end

--- @param request table A motion, with what an operator borrows as `borrowed`
--- @param mode? string
local function resolve(request, mode)
	local motions = require("smart-motion.motions")
	request.motion.metadata = request.motion.metadata or {}
	motions.register_motion("test_motion", request.motion)
	request.motion_key = request.motion_key or "test_motion"
	local ctx = helpers.build_ctx({ mode = mode or "n" })
	return require("smart-motion.core.engine.resolve").run(ctx, require("smart-motion.config").validated, request)
end

--- A words motion whose extractor and own rules both set `flag`
local function motion_with(fields)
	registry("extractors").register("flagged", {
		run = registry("extractors").get_by_name("words").run,
		metadata = { motion_state = { flag = "module", module_only = true } },
	})
	return vim.tbl_extend(
		"force",
		{ collector = "lines", extractor = "flagged", visualizer = "hint_start" },
		fields or {}
	)
end

T["order"] = MiniTest.new_set()

T["order"]["modules win over defaults"] = function()
	local ms = resolve({ motion = motion_with({ visualizer = "hint_end" }) })
	expect.equality(ms.flag, "module")
	expect.equality(ms.hint_position, "end")
end

T["order"]["a motion wins over its modules"] = function()
	local ms = resolve({ motion = motion_with({ metadata = { motion_state = { flag = "motion" } } }) })
	expect.equality(ms.flag, "motion")
	expect.equality(ms.module_only, true)
end

T["order"]["the mode wins over the motion, only in that mode"] = function()
	local function motion()
		return motion_with({
			metadata = { motion_state = { flag = "motion" } },
			modes = { "n", o = { flag = "mode" } },
		})
	end
	expect.equality(resolve({ motion = motion() }, "no").flag, "mode")
	expect.equality(resolve({ motion = motion() }, "n").flag, "motion")
end

T["order"]["a count wins over everything"] = function()
	local ms = resolve({
		motion = motion_with({
			options = { flag = "motion" },
			when = { count = { range = "until_word", options = { flag = "count" } } },
		}),
		count = 3,
	})
	expect.equality({ ms.flag, ms.count_select, ms.motion.range }, { "count", 3, "until_word" })
end

T["operators"] = MiniTest.new_set()

local OPERATOR = { infer = true, collector = "lines", visualizer = "hint_start", action = "delete" }

T["operators"]["take over the parts and rules of a motion, but not its action"] = function()
	local ms = resolve({
		motion = vim.deepcopy(OPERATOR),
		motion_key = "w",
		borrowed = { composable = require("smart-motion.motions").by_key.w, motion_key = "w" },
	})
	expect.equality(ms.motion.extractor, "words")
	expect.equality(ms.motion.filter, "filter_words_after_cursor")
	expect.equality(ms.motion.action, "delete")
	expect.equality(ms.direction, "after_cursor")
	-- w only stops before the target when it is used alone in operator-pending mode
	expect.equality(ms.exclude_target, nil)
end

T["operators"]["inside and around change a textobject"] = function()
	local textobject = require("smart-motion.motions").textobjects["("]
	for _, scope in ipairs({ "inside", "around" }) do
		local ms = resolve({
			motion = vim.deepcopy(OPERATOR),
			borrowed = { textobject = textobject, textobject_key = scope, motion_key = "(" },
		})
		expect.equality({ ms.pair_scope, ms.motion.collector }, { scope, "pairs" })
	end
end

T["the registered motion is never changed"] = function()
	local before = vim.deepcopy(require("smart-motion.motions").by_key.w)
	resolve({ motion = require("smart-motion.motions").by_key.w, count = 3 })
	resolve({
		motion = vim.deepcopy(OPERATOR),
		borrowed = { composable = require("smart-motion.motions").by_key.w, motion_key = "w" },
		count = 3,
	})
	local after = vim.deepcopy(require("smart-motion.motions").by_name.w)
	expect.equality({ after.range, after.selection, after.filter }, { before.range, before.selection, before.filter })
end

T["an operator follows the filetype override of the motion after it"] = function()
	local before = [[
		vim.bo.filetype = "gitcommit"
		require("smart-motion").motions.register("Q", {
			composable = true, collector = "lines", extractor = "words", filter = "filter_words_after_cursor",
			visualizer = "hint_start", action = "jump_centered", map = true, modes = { "n", "o" }, count_passthrough = true,
			metadata = { motion_state = { filetype_overrides = {
				gitcommit = { collector = "patterns", extractor = "pass_through", motion_state = { patterns = { "#\\d\\+" } } },
			} } },
		})
	]]
	local result = helpers.press("d2Q", {
		lines = { "fix #1 and #22 now" },
		cursor = { 1, 0 },
		before = before,
		config = { presets = { delete = true } },
	})
	expect.equality(result.lines, { "fix #1 and  now" })
end

T["plan"] = MiniTest.new_set()

T["plan"]["stays the same while the motion runs"] = function()
	local ms = resolve({ motion = motion_with() })
	local ctx, cfg = helpers.build_ctx({ mode = "n" }), require("smart-motion.config").validated
	local plan, before = ms.plan, vim.deepcopy(ms.plan)

	require("smart-motion.core.engine.pipeline").run(ctx, cfg, ms)
	require("smart-motion.visualizers.hints").run(ctx, cfg, ms)

	expect.equality(#ms.jump_targets, 3)
	expect.equality(rawequal(ms.plan, plan), true)
	expect.equality(ms.plan, before)
end

T["plan"]["the same input gives the same plan, with what was changed on the way"] = function()
	local ms = resolve({ motion = motion_with({ filter = "filter_words_after_cursor" }) })
	require("smart-motion.core.state").change(ms, { direction = "before_cursor", motion = { filter = "default" } })

	local ctx, cfg = helpers.build_ctx({ mode = "n" }), require("smart-motion.config").validated
	local again = require("smart-motion.core.engine.resolve").run(ctx, cfg, ms.input)

	expect.equality(again.plan, ms.plan)
	expect.equality(ms.input.motion.filter, "filter_words_after_cursor")
end

return T
