---@class SmartMotion.actions.ChangeLine: SmartMotionActionModuleEntry
local M = { changes_text = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	vim.cmd("normal! cc")
	vim.cmd("startinsert")
end

return M
