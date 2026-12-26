local TARGET_TYPES = require("smart-motion.consts").TARGET_TYPES
local operator_pending = require("smart-motion.core.operator_pending")
local visual = require("smart-motion.utils.visual")

---@class SmartMotion.actions.TextobjectSelect: SmartMotionActionModuleEntry
local M = {}

--- Selects the target, whole lines when that is what it is. This replaces a selection the user has,
--- and an operator that waits for a motion works on it.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	-- The inside of a tag can end with a line break
	local opts = { linewise = target.type == TARGET_TYPES.LINES, inclusive = target.type == "pairs" }

	operator_pending.select(function()
		if not visual.select(target.start_pos, target.end_pos, opts) then
			vim.api.nvim_win_set_cursor(0, { target.start_pos.row + 1, target.start_pos.col })
		end
	end)
end

return M
