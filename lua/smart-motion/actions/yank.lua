local utils = require("smart-motion.actions.utils")

---@class SmartMotion.actions.Yank: SmartMotionActionModuleEntry
local M = {}

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local bufnr = target.metadata.bufnr
	local start_row, start_col, end_row, end_col, linewise = utils.resolve_range(ctx, motion_state)

	local text, regtype
	if linewise then
		local lines = vim.api.nvim_buf_get_lines(bufnr, start_row, end_row + 1, false)
		text = table.concat(lines, "\n")
		regtype = "l"
	else
		local lines = vim.api.nvim_buf_get_text(bufnr, start_row, start_col, end_row, end_col, {})
		text = table.concat(lines, "\n")
		regtype = "c"
	end

	utils.set_register(bufnr, start_row, start_col, end_row, end_col, text, regtype, "y", ctx.register)
end

return M
