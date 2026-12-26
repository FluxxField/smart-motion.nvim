---@class SmartMotion.actions.Change: SmartMotionActionModuleEntry
local M = { changes_text = true }

--- Changes text with Vim's own `c`. Vim only repeats typed text (`.`) when its own operator made the change.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	require("smart-motion.core.dot_repeat").feed_change(ctx, motion_state)
end

return M
