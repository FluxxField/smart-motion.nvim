local EXIT_TYPE = require("smart-motion.consts").EXIT_TYPE

---@class SmartMotion.visualizers.PassThrough: SmartMotionVisualizerModuleEntry
local M = {}

function M.run(ctx, cfg, motion_state)
	if not motion_state.selected_jump_target then
		local targets = motion_state.jump_targets or {}
		if #targets > 0 then
			motion_state.selected_jump_target = targets[1]
		else
			return EXIT_TYPE.EARLY_EXIT
		end
	end
	return EXIT_TYPE.AUTO_SELECT
end

M.metadata = {
	label = "Default Passthrough",
	description = "Returns no targets",
	motion_state = {
		dim_background = false,
	},
}

return M
