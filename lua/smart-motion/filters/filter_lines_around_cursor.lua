local log = require("smart-motion.core.log")

---@class SmartMotion.filters.FilterLinesAroundCursor: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	local cursor_row = ctx.cursor_line

	if target.start_pos.row ~= cursor_row then
		return target
	end
end

return M
