local utils = require("smart-motion.actions.utils")

---@class SmartMotion.actions.YankLine: SmartMotionActionModuleEntry
local M = {}

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	vim.cmd("normal! yy")

	utils.flash_yank(vim.api.nvim_get_current_buf(), true)
end

return M
