--- Turns a count into the parts of a motion: which target, and how much to cover.
local M = {}

--- What a count changes about a motion, written like a motion with only what differs.
---@param ctx SmartMotionContext
---@param motion SmartMotionMotionEntry The motion so far, with the action of an operator before it
---@param entry SmartMotionMotionEntry|SmartMotionTextobjectEntry What the count belongs to
---@param number integer
---@return SmartMotionCase? Nil when the motion does not work with a count
function M.case(ctx, motion, entry, number)
	local case = entry.when.count
	if type(case) == "function" then
		case = case(ctx, motion, number)
	end
	if case == true then
		return {}
	end
	return case or nil --[[@as SmartMotionCase?]]
end

--- Make the motion select its Nth target instead of showing labels.
---@param rules table
---@param number integer
function M.apply(rules, number)
	rules.count_select = number
	rules.multi_window = false

	-- A textobject is around the cursor, and its collector already looks there
	if rules.is_textobject then
		return
	end

	-- The Nth target can be off screen
	if rules.scope ~= "cursor_line" then
		rules.scope = "max_lines"
	end

	-- Start with as many lines as the count. select_nth looks further when that is not enough.
	if not rules.search_text then
		rules.max_lines = number
	end
end

return M
