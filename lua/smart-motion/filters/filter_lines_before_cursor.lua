local log = require("smart-motion.core.log")

---@class SmartMotion.filters.FilterLinesBeforeCursor: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	if target.metadata and target.metadata.winid and target.metadata.winid ~= ctx.winid then
		return target
	end

	-- A closed fold counts as one line, like in Vim
	if motion_state and motion_state.count_select then
		local fold_start = vim.fn.foldclosed(target.start_pos.row + 1)
		if fold_start ~= -1 and fold_start ~= target.start_pos.row + 1 then
			return
		end
	end

	local cursor_row = ctx.cursor_line

	if target.start_pos.row < cursor_row then
		return target
	end
end

return M
