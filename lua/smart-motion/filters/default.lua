---@class SmartMotion.filters.Default: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	return target
end

return M
