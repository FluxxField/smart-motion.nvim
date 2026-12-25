local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({
				presets = { words = true, delete = true, yank = true, change = true },
			})
		end,
		post_case = helpers.cleanup,
	},
})

-- =============================================================================
-- Module loading
-- =============================================================================

T["multi_action"] = MiniTest.new_set()

T["multi_action"]["module loads"] = function()
	local ma = require("smart-motion.core.multi_action")
	expect.equality(type(ma.run), "function")
end

-- =============================================================================
-- Single-target actions (jump, jump_centered, textobject_select)
-- =============================================================================

T["single_target"] = MiniTest.new_set()

T["single_target"]["jump uses first doc-order target"] = function()
	local ma = require("smart-motion.core.multi_action")

	local bufnr = helpers.create_buf({ "alpha beta gamma" })
	helpers.set_cursor(1, 0)

	local target_beta = {
		start_pos = { row = 0, col = 6 },
		end_pos = { row = 0, col = 10 },
		metadata = { bufnr = bufnr, winid = vim.api.nvim_get_current_win() },
	}
	local target_gamma = {
		start_pos = { row = 0, col = 11 },
		end_pos = { row = 0, col = 16 },
		metadata = { bufnr = bufnr, winid = vim.api.nvim_get_current_win() },
	}

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local motion_state = {
		-- Reverse sorted: gamma first, then beta
		selected_jump_targets = { target_gamma, target_beta },
		selected_jump_target = target_beta,
		resolved_action_name = "jump",
		motion = { action = "jump" },
	}

	local jumped_to = nil
	local mock_action = {
		run = function(_, _, ms)
			jumped_to = ms.selected_jump_target
		end,
	}

	ma.run(ctx, cfg, motion_state, mock_action)

	-- Should have set selected_jump_target to first doc-order (beta)
	expect.equality(jumped_to.start_pos.col, 6)
end

-- =============================================================================
-- Yank actions
-- =============================================================================

T["yank"] = MiniTest.new_set()

T["yank"]["collects all texts forward and sets register"] = function()
	local ma = require("smart-motion.core.multi_action")

	local bufnr = helpers.create_buf({ "alpha beta gamma delta" })
	helpers.set_cursor(1, 0)

	local target_beta = {
		start_pos = { row = 0, col = 6 },
		end_pos = { row = 0, col = 10 },
		metadata = { bufnr = bufnr },
	}
	local target_delta = {
		start_pos = { row = 0, col = 17 },
		end_pos = { row = 0, col = 22 },
		metadata = { bufnr = bufnr },
	}

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local motion_state = {
		selected_jump_targets = { target_delta, target_beta },
		selected_jump_target = target_beta,
		resolved_action_name = "yank",
		motion = { action = "yank" },
	}

	ma.run(ctx, cfg, motion_state, nil)

	-- Check register has both texts joined
	local reg = vim.fn.getreg('"')
	expect.equality(reg, "beta\ndelta")
end

-- =============================================================================
-- Default action (delete/iterate)
-- =============================================================================

T["default_action"] = MiniTest.new_set()

T["default_action"]["iterates in reverse calling action per target"] = function()
	local ma = require("smart-motion.core.multi_action")

	local bufnr = helpers.create_buf({ "alpha beta gamma" })
	helpers.set_cursor(1, 0)

	local target_beta = {
		start_pos = { row = 0, col = 6 },
		end_pos = { row = 0, col = 10 },
		metadata = { bufnr = bufnr },
	}
	local target_gamma = {
		start_pos = { row = 0, col = 11 },
		end_pos = { row = 0, col = 16 },
		metadata = { bufnr = bufnr },
	}

	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated
	local motion_state = {
		selected_jump_targets = { target_gamma, target_beta },
		selected_jump_target = target_beta,
		resolved_action_name = "some_unknown_action",
		motion = { action = "some_unknown_action" },
	}

	local calls = {}
	local mock_action = {
		run = function(_, _, ms)
			table.insert(calls, {
				row = ms.selected_jump_target.start_pos.row,
				col = ms.selected_jump_target.start_pos.col,
			})
		end,
	}

	ma.run(ctx, cfg, motion_state, mock_action)

	-- Should have been called twice, gamma first (reverse order)
	expect.equality(#calls, 2)
	expect.equality(calls[1].col, 11) -- gamma
	expect.equality(calls[2].col, 6) -- beta
end

T["default_action"]["does nothing with empty targets"] = function()
	local ma = require("smart-motion.core.multi_action")
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local motion_state = {
		selected_jump_targets = {},
		resolved_action_name = "delete_jump",
	}

	-- Should not error
	ma.run(ctx, cfg, motion_state, { run = function() end })
end

T["default_action"]["does nothing with nil targets"] = function()
	local ma = require("smart-motion.core.multi_action")
	local ctx = helpers.build_ctx()
	local cfg = require("smart-motion.config").validated

	local motion_state = {
		selected_jump_targets = nil,
		resolved_action_name = "delete_jump",
	}

	ma.run(ctx, cfg, motion_state, { run = function() end })
end

return T
