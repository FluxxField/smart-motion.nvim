---@class SmartMotion.actions.Restore: SmartMotionActionModuleEntry
local M = { restores_cursor = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	require("smart-motion.actions.utils").restore_cursor(ctx)
end

return M
