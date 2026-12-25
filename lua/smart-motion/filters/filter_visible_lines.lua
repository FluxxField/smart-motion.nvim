local log = require("smart-motion.core.log")

---@type SmartMotionFilterModuleEntry
local M = {}

function M.run(ctx, cfg, motion_state, target)
	-- A label has to be seen to be picked, a count does not
	if motion_state and motion_state.scope == "max_lines" then
		return target
	end

	local winid = (target.metadata and target.metadata.winid) or ctx.winid
	local top_line = vim.fn.line("w0", winid) - 1
	local bottom_line = vim.fn.line("w$", winid) - 1
	local row = target.start_pos.row

	if row >= top_line and row <= bottom_line then
		return target
	end
end

M.metadata = {
	label = "Visible Only",
	description = "Filters to targets visible in the current window.",
}

return M
