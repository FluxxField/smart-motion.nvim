local log = require("smart-motion.core.log")

---@class SmartMotion.filters.FilterVisibleLines: SmartMotionStepModule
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

	-- A textobject around the cursor can start above the window
	local is_around_cursor = motion_state
		and motion_state.is_textobject
		and winid == ctx.winid
		and row <= ctx.cursor_line
		and target.end_pos.row >= ctx.cursor_line

	if is_around_cursor or row >= top_line and row <= bottom_line then
		return target
	end
end

M.metadata = {
	label = "Visible Only",
	description = "Filters to targets visible in the current window, and textobjects around the cursor.",
}

return M
