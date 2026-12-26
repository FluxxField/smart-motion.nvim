local DIRECTION = require("smart-motion.consts").DIRECTION
local after_cursor = require("smart-motion.filters.filter_words_after_cursor")
local before_cursor = require("smart-motion.filters.filter_words_before_cursor")

---@class SmartMotion.filters.FilterWordsInDirection: SmartMotionStepModule
local M = {}

function M.run(ctx, cfg, motion_state, target)
	local side = motion_state.direction == DIRECTION.BEFORE_CURSOR and before_cursor or after_cursor
	return side.run(ctx, cfg, motion_state, target)
end

return M
