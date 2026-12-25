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
-- Module loading
-- =============================================================================

T["multi_selection"] = MiniTest.new_set()

T["multi_selection"]["module loads"] = function()
	local ms = require("smart-motion.core.multi_selection")
	expect.equality(type(ms.wait_for_multi_selection), "function")
	expect.equality(type(ms._resolve_hint_key), "function")
	expect.equality(type(ms._redraw_with_selections), "function")
	expect.equality(type(ms._collect_targets), "function")
end

-- =============================================================================
-- _resolve_hint_key
-- =============================================================================

T["resolve_hint_key"] = MiniTest.new_set()

T["resolve_hint_key"]["returns label and entry for single-char hint"] = function()
	local ms = require("smart-motion.core.multi_selection")
	local target = { start_pos = { row = 0, col = 0 }, end_pos = { row = 0, col = 3 } }
	local motion_state = {
		assigned_hint_labels = {
			f = { target = target, is_single_prefix = true },
		},
	}

	local label, entry = ms._resolve_hint_key("f", nil, nil, motion_state, nil)
	expect.equality(label, "f")
	expect.equality(entry.target, target)
end

T["resolve_hint_key"]["returns nil for unknown char"] = function()
	local ms = require("smart-motion.core.multi_selection")
	local motion_state = {
		assigned_hint_labels = {},
	}

	local label, entry = ms._resolve_hint_key("x", nil, nil, motion_state, nil)
	expect.equality(label, nil)
	expect.equality(entry, nil)
end

-- =============================================================================
-- _collect_targets
-- =============================================================================

T["collect_targets"] = MiniTest.new_set()

T["collect_targets"]["returns nil for empty selection"] = function()
	local ms = require("smart-motion.core.multi_selection")
	local motion_state = { assigned_hint_labels = {} }
	local result = ms._collect_targets({}, motion_state)
	expect.equality(result, nil)
end

T["collect_targets"]["returns reverse-sorted targets"] = function()
	local ms = require("smart-motion.core.multi_selection")
	local target_a = { start_pos = { row = 0, col = 5 }, end_pos = { row = 0, col = 10 } }
	local target_b = { start_pos = { row = 2, col = 0 }, end_pos = { row = 2, col = 5 } }
	local target_c = { start_pos = { row = 0, col = 0 }, end_pos = { row = 0, col = 3 } }

	local motion_state = {
		assigned_hint_labels = {
			f = { target = target_a, is_single_prefix = true },
			j = { target = target_b, is_single_prefix = true },
			d = { target = target_c, is_single_prefix = true },
		},
	}

	local result = ms._collect_targets({ f = true, j = true, d = true }, motion_state)
	expect.equality(#result, 3)
	-- Reverse sorted: row 2 first, then row 0 col 5, then row 0 col 0
	expect.equality(result[1].start_pos.row, 2)
	expect.equality(result[2].start_pos.col, 5)
	expect.equality(result[3].start_pos.col, 0)
end

T["collect_targets"]["skips labels without targets"] = function()
	local ms = require("smart-motion.core.multi_selection")
	local target_a = { start_pos = { row = 0, col = 0 }, end_pos = { row = 0, col = 3 } }

	local motion_state = {
		assigned_hint_labels = {
			f = { target = target_a, is_single_prefix = true },
			j = { is_double_prefix = true }, -- no target
		},
	}

	local result = ms._collect_targets({ f = true, j = true }, motion_state)
	expect.equality(#result, 1)
	expect.equality(result[1], target_a)
end

return T
