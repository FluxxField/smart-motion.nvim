---@type SmartMotionActionModuleEntry
local M = { restores_cursor = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	require("smart-motion.actions.utils").restore_cursor(ctx)
end

return M
