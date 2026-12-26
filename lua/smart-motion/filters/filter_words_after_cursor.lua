local log = require("smart-motion.core.log")
local HINT_POSITION = require("smart-motion.consts").HINT_POSITION

---@class SmartMotion.filters.FilterWordsAfterCursor: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	if target.metadata and target.metadata.winid and target.metadata.winid ~= ctx.winid then
		return target
	end

	local hint_position = motion_state.hint_position
	local cursor_row, cursor_col = ctx.cursor_line, ctx.cursor_col

	if target.start_pos.row ~= cursor_row then
		if target.start_pos.row > cursor_row then
			return target
		end
	else
		if hint_position == HINT_POSITION.START then
			if target.start_pos.col > cursor_col then
				return target
			end
		elseif hint_position == HINT_POSITION.END then
			-- Start of the last character, which can be more than one byte
			local last_col = target.end_pos.col - 1 + vim.str_utf_start(target.text, #target.text)
			if last_col > cursor_col or (motion_state.include_word_under_cursor and last_col == cursor_col) then
				return target
			end
		end
	end
end

return M
