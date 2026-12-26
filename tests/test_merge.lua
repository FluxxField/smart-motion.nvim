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
-- merge_actions
-- =============================================================================

T["merge_actions"] = MiniTest.new_set()

T["merge_actions"]["merges registered actions into chain"] = function()
	local merge = require("smart-motion.merge")

	-- jump and restore are both registered actions
	local merged = merge.merge_actions({ "jump", "restore" })

	expect.no_equality(merged, nil)
	expect.no_equality(merged.run, nil)
	expect.no_equality(merged.metadata, nil)
	expect.equality(merged.metadata.merged, true)
end

T["merge_actions"]["executes actions in correct order"] = function()
	local merge = require("smart-motion.merge")

	-- Test with jump + restore: should jump then restore cursor
	local bufnr = helpers.create_buf({ "hello world", "foo bar" })
	local winid = vim.api.nvim_get_current_win()
	helpers.set_cursor(1, 0)

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local motion_state = {
		selected_jump_target = {
			start_pos = { row = 1, col = 4 },
			end_pos = { row = 1, col = 7 },
			text = "bar",
			metadata = { bufnr = bufnr, winid = winid },
		},
		hint_position = "start",
	}

	local merged = merge.merge_actions({ "jump", "restore" })
	merged.run(ctx, cfg, motion_state)

	-- Cursor should be restored to original position
	local row, col = helpers.get_cursor()
	expect.equality(row, 1)
	expect.equality(col, 0)
end

T["merge_actions"]["errors on unknown action"] = function()
	local merge = require("smart-motion.merge")

	expect.error(function()
		merge.merge_actions({ "nonexistent_action_xyz" })
	end)
end

T["merge_actions"]["metadata includes module names"] = function()
	local merge = require("smart-motion.merge")

	local merged = merge.merge_actions({ "jump", "restore" })
	expect.no_equality(merged.metadata.module_names, nil)
	expect.equality(#merged.metadata.module_names, 2)
	expect.equality(merged.metadata.module_names[1], "jump")
	expect.equality(merged.metadata.module_names[2], "restore")
end

-- =============================================================================
-- merge_filters
-- =============================================================================

T["merge_filters"] = MiniTest.new_set()

T["merge_filters"]["merges registered filters"] = function()
	local merge = require("smart-motion.merge")

	local merged = merge.merge_filters({ "filter_lines_after_cursor", "filter_visible" })

	expect.no_equality(merged, nil)
	expect.no_equality(merged.run, nil)
	expect.equality(merged.metadata.merged, true)
end

--- Where the labels are of a motion over all words with these filters.
---@param names string[]
---@return integer[] cols
local function cols_with(names)
	helpers.create_buf({ "aa bb cc dd" })
	helpers.set_cursor(1, 3)
	local filter = require("smart-motion.merge").merge_filters(names)
	local words = coroutine.create(function()
		for _, col in ipairs({ 0, 3, 6, 9 }) do
			coroutine.yield({ text = "aa", start_pos = { row = 0, col = col }, end_pos = { row = 0, col = col + 2 } })
		end
	end)
	local generator, cols = filter.run(words), {}
	local state = require("smart-motion.core.state").create_motion_state(filter.metadata.motion_state)
	while true do
		local ok, target, next_step = coroutine.resume(generator, helpers.build_ctx(), {}, state)
		assert(ok, target)
		if not target then
			return cols
		end
		table.insert(cols, target.start_pos.col)
		if next_step then
			return cols
		end
	end
end

T["merge_filters"]["keeps what all filters keep"] = function()
	expect.equality(cols_with({ "filter_visible", "filter_words_after_cursor" }), { 6, 9 })
	expect.equality(cols_with({ "filter_words_after_cursor", "filter_words_before_cursor" }), {})
end

T["merge_filters"]["stops where a filter says so"] = function()
	expect.equality(cols_with({ "filter_words_after_cursor", "first_target" }), { 6 })
	expect.equality(cols_with({ "first_target", "filter_visible" }), { 0 })
end

T["merge_filters"]["errors on unknown filter"] = function()
	local merge = require("smart-motion.merge")

	expect.error(function()
		merge.merge_filters({ "nonexistent_filter_xyz" })
	end)
end

return T
