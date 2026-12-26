--- The search of the last f, F, t or T again, for ; and ,
local consts = require("smart-motion.consts")
local exit = require("smart-motion.core.events.exit")
local state = require("smart-motion.core.state")
local text_search = require("smart-motion.extractors.text_search")

local DIRECTION = consts.DIRECTION
local OTHER_DIRECTION = {
	[DIRECTION.AFTER_CURSOR] = DIRECTION.BEFORE_CURSOR,
	[DIRECTION.BEFORE_CURSOR] = DIRECTION.AFTER_CURSOR,
}

---@class SmartMotion.extractors.RepeatChar: SmartMotionStepModule
local M = {}

--- Take over what was searched, before the first line is looked at.
---@param motion_state SmartMotionMotionState
function M.before_input_loop(_, _, motion_state)
	local last = require("smart-motion.search.char_state").get()
	if not last then
		return exit.throw(consts.EXIT_TYPE.EARLY_EXIT)
	end

	motion_state.search_text = last.search_text
	-- As a change, so that `.` keeps it when another character has been searched since
	state.change(motion_state, {
		direction = motion_state.reverse_search and OTHER_DIRECTION[last.direction] or last.direction,
		exclude_target = last.exclude_target,
		cursor_to_target = not last.exclude_target,
	})
end

--- Whether t would leave the cursor where it is, right next to the match. Vim's ; goes on to the next one then.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param target SmartMotionTarget
---@return boolean
local function is_next_to_cursor(ctx, motion_state, target)
	if not motion_state.exclude_target or target.metadata.winid ~= ctx.winid then
		return false
	elseif motion_state.direction == DIRECTION.BEFORE_CURSOR then
		return target.end_pos.row == ctx.cursor_line and target.end_pos.col == ctx.cursor_col
	end

	local line = vim.fn.getline(ctx.cursor_line + 1)
	local after_cursor = ctx.cursor_col + 1 + vim.str_utf_end(line .. " ", ctx.cursor_col + 1)
	return target.start_pos.row == ctx.cursor_line and target.start_pos.col == after_cursor
end

---@return thread Coroutine yielding targets
function M.run(ctx, cfg, motion_state, data)
	local found = text_search.run(ctx, cfg, motion_state, data)
	return coroutine.create(function()
		while true do
			local target = exit.protect(coroutine.resume(found))
			if not target then
				return
			end
			target.metadata = target.metadata or {}
			target.metadata.winid = target.metadata.winid or ctx.winid
			if not is_next_to_cursor(ctx, motion_state, target) then
				coroutine.yield(target)
			end
		end
	end)
end

M.metadata = {
	label = "Repeat Character Search Extractor",
	description = "Searches again for the text of the last f, F, t or T",
	motion_state = {
		search_text = "",
		target_type = "words",
	},
}

return M
