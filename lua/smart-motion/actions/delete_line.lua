---@class SmartMotion.actions.DeleteLine: SmartMotionActionModuleEntry
local M = { changes_text = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	vim.cmd("normal! dd")
end

return M
