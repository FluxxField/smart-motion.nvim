local EXIT_TYPE = require("smart-motion.consts").EXIT_TYPE

---@class SmartMotion.filters.FirstTarget: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	motion_state.selected_jump_target = target
	return target, EXIT_TYPE.AUTO_SELECT
end

M.metadata = {
	label = "First Target Only",
	description = "Yields the first target and exits immediately.",
}

return M
