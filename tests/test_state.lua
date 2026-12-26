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
-- init_motion_state
-- =============================================================================

T["init"] = MiniTest.new_set()

T["init"]["initializes static state from config"] = function()
	local state = require("smart-motion.core.state")

	expect.equality(state.static.total_keys, 16) -- "fjdksleirughtynm"
	expect.equality(state.static.max_labels, 16 * 16) -- keys squared
	expect.equality(state.static.max_lines, 16 * 16)
end

-- =============================================================================
-- create_motion_state
-- =============================================================================

T["create"] = MiniTest.new_set()

T["create"]["returns fresh state with correct defaults"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	expect.equality(ms.total_keys, 16)
	expect.equality(ms.max_labels, 256)
	expect.equality(ms.max_lines, 256)
	expect.equality(ms.ignore_whitespace, true)
	expect.equality(ms.hint_position, "start")
	expect.equality(ms.jump_target_count, 0)
	expect.equality(#ms.jump_targets, 0)
	expect.equality(ms.single_label_count, 0)
	expect.equality(ms.double_label_count, 0)
	expect.equality(ms.selection_mode, "first")
	expect.equality(ms.selected_jump_target, nil)
end

T["create"]["creates independent instances"] = function()
	local state = require("smart-motion.core.state")
	local ms1 = state.create_motion_state()
	local ms2 = state.create_motion_state()

	ms1.jump_target_count = 99
	expect.equality(ms2.jump_target_count, 0) -- should be unaffected
end

-- =============================================================================
-- finalize_motion_state
-- =============================================================================

T["finalize"] = MiniTest.new_set()

T["finalize"]["calculates single-only labels when targets fit in keys"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	-- Add 5 targets (less than 16 keys)
	for i = 1, 5 do
		table.insert(ms.jump_targets, { text = "t" .. i })
	end

	helpers.create_buf({ "test" })
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	state.finalize_motion_state(ctx, cfg, ms)

	expect.equality(ms.jump_target_count, 5)
	expect.equality(ms.single_label_count, 5)
	expect.equality(ms.double_label_count, 0)
	expect.equality(ms.sacrificed_keys_count, 0)
end

T["finalize"]["calculates double labels when targets exceed keys"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	-- Add 30 targets (more than 16 keys)
	for i = 1, 30 do
		table.insert(ms.jump_targets, { text = "t" .. i })
	end

	helpers.create_buf({ "test" })
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	state.finalize_motion_state(ctx, cfg, ms)

	expect.equality(ms.jump_target_count, 30)
	expect.equality(ms.double_label_count > 0, true)
	expect.equality(ms.sacrificed_keys_count > 0, true)
	expect.equality(ms.single_label_count + ms.sacrificed_keys_count, ms.total_keys)
end

T["finalize"]["every target gets a label while there are enough pairs of keys"] = function()
	local state = require("smart-motion.core.state")
	for keys = 2, 26 do
		for targets = 1, keys * keys do
			local singles, doubles, sacrificed = state.count_labels(targets, keys)
			expect.equality(singles + doubles, targets)
			expect.equality(singles + sacrificed == keys or sacrificed == 0, true)
			expect.equality(doubles <= sacrificed * sacrificed, true)
		end
	end
	expect.equality({ state.count_labels(100, 3) }, { 0, 100, 3 })
end

T["finalize"]["exactly total_keys targets uses all singles"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	for i = 1, 16 do
		table.insert(ms.jump_targets, { text = "t" .. i })
	end

	helpers.create_buf({ "test" })
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	state.finalize_motion_state(ctx, cfg, ms)

	expect.equality(ms.single_label_count, 16)
	expect.equality(ms.double_label_count, 0)
end

-- =============================================================================
-- reset
-- =============================================================================

T["reset"] = MiniTest.new_set()

T["reset"]["clears all selection and target state"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	-- Set some state
	ms.jump_target_count = 10
	ms.jump_targets = { { text = "a" }, { text = "b" } }
	ms.single_label_count = 5
	ms.double_label_count = 3
	ms.selected_jump_target = { text = "a" }
	ms.selection_mode = "second"

	state.reset(ms)

	expect.equality(ms.jump_target_count, 0)
	expect.equality(#ms.jump_targets, 0)
	expect.equality(ms.single_label_count, 0)
	expect.equality(ms.double_label_count, 0)
	expect.equality(ms.selected_jump_target, nil)
	expect.equality(ms.selection_mode, "first")
end

-- =============================================================================
-- Multi-select state fields
-- =============================================================================

T["multi_select_state"] = MiniTest.new_set()

T["multi_select_state"]["create includes multi_select fields"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	expect.equality(ms.multi_select_budget, nil)
	expect.equality(ms.selected_jump_targets, nil)
end

T["multi_select_state"]["reset clears the picked targets, not the count that was typed"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state()

	ms.multi_select_budget = 3
	ms.selected_jump_targets = { { text = "a" }, { text = "b" } }

	state.reset(ms)

	expect.equality(ms.multi_select_budget, 3)
	expect.equality(ms.selected_jump_targets, nil)
end

-- =============================================================================
-- Input, plan and result
-- =============================================================================

T["parts"] = MiniTest.new_set()

T["parts"]["the name of a field decides which table it is in"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state({ direction = "after_cursor", search_text = "" })

	ms.search_text = "ab"
	ms.jump_targets = { { text = "a" } }

	expect.equality(ms.input.search_text, "ab")
	expect.equality(#ms.result.jump_targets, 1)
	expect.equality(ms.plan.direction, "after_cursor")
	expect.equality(ms.plan.search_text, nil)
	expect.equality({ ms.search_text, #ms.jump_targets, ms.direction }, { "ab", 1, "after_cursor" })
end

T["parts"]["a changed rule is a new plan, and the input remembers it"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state({ direction = "after_cursor", motion = { filter = "a", extractor = "words" } })
	local before = ms.plan

	state.change(ms, { direction = "before_cursor", motion = { filter = "b" } })

	expect.equality({ ms.direction, ms.motion.filter, ms.motion.extractor }, { "before_cursor", "b", "words" })
	expect.equality({ before.direction, before.motion.filter }, { "after_cursor", "a" })
	expect.equality(ms.input.changes, { direction = "before_cursor", motion = { filter = "b" } })
end

T["parts"]["reset starts a new result and leaves the rest"] = function()
	local state = require("smart-motion.core.state")
	local ms = state.create_motion_state({ search_text = "ab" })
	local plan, result = ms.plan, ms.result
	ms.selected_jump_target = { text = "a" }

	state.reset(ms)

	expect.equality(rawequal(ms.plan, plan), true)
	expect.equality(rawequal(ms.result, result), false)
	expect.equality(ms.search_text, "ab")
	expect.equality(result.selected_jump_target.text, "a")
end

T["parts"]["SmartMotion itself cannot write a rule"] = function()
	local ms = require("smart-motion.core.state").create_motion_state({ direction = "after_cursor" })

	expect.error(function()
		ms.direction = "before_cursor"
	end, "direction")
	expect.equality(ms.direction, "after_cursor")
end

T["parts"]["a custom module still can, and can keep its own fields"] = function()
	local state = require("smart-motion.core.state")
	state.strict = false
	local ms = state.create_motion_state({ direction = "after_cursor" })
	local before = ms.plan

	ms.direction = "before_cursor"
	ms.my_cache = { 1 }
	state.reset(ms)

	expect.equality(ms.direction, "before_cursor")
	expect.equality(before.direction, "after_cursor")
	expect.equality(ms.input.changes, { direction = "before_cursor" })
	expect.equality(ms.my_cache, { 1 })
end

return T
