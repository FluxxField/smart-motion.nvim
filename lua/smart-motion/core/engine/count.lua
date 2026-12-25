--- Turns a count into the parts of a motion: which target, and how much to cover.
local M = {}

--- Make the motion select its Nth target instead of showing labels.
--- The motion's `with_count` says what else a count changes, such as the range.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param entry SmartMotionMotionEntry The motion the count belongs to
function M.apply(ctx, motion_state, entry)
	if not motion_state.count or not entry.count_passthrough then
		return
	end

	local with_count = entry.with_count or {}
	if type(with_count) == "function" then
		with_count = with_count(ctx, motion_state) or {}
	end

	motion_state.count_select = motion_state.count
	motion_state.multi_window = false
	motion_state.motion.selection = with_count.selection
	motion_state.motion.range = with_count.range or motion_state.motion.range

	-- The Nth target can be off screen
	if motion_state.scope ~= "cursor_line" then
		motion_state.scope = "max_lines"
	end

	-- Start with as many lines as the count. select_nth looks further when that is not enough.
	if not motion_state.search_text then
		motion_state.max_lines = motion_state.count
	end

	for k, v in pairs(with_count.motion_state or {}) do
		motion_state[k] = v
	end
end

return M
