local utils = require("smart-motion.utils")
local resolve = require("smart-motion.core.engine.resolve")

local M = {}

---@param input SmartMotionInput
---@return SmartMotionContext?, SmartMotionValidConfig?, SmartMotionMotionState?
local function prepare(input)
	local ctx, cfg = utils.prepare_motion()
	if not ctx or not cfg then
		return
	end

	return ctx, cfg, resolve.run(ctx, cfg, input)
end

---@param trigger_key string
---@param opts? { count?: integer, multi_select_budget?: number }
function M.run(trigger_key, opts)
	local motion = require("smart-motion.motions").get_by_key(trigger_key)
	if not motion then
		return
	end

	return prepare(vim.tbl_extend("force", { motion = motion, motion_key = trigger_key }, opts or {}))
end

--- Set up a textobject on its own, for i/a in visual and operator-pending modes.
--- @param textobject SmartMotionTextobjectEntry
--- @param textobject_key string "inside" or "around"
--- @param count? integer
function M.run_with_textobject(textobject, textobject_key, count)
	local key = textobject.key or "textobject"
	local trigger_key = textobject_key .. (textobject.key or "")

	return prepare({
		motion = {
			name = textobject_key .. "_" .. key,
			trigger_key = trigger_key,
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = textobject.action or "textobject_select",
			-- The key again is the closest one, as in vi((
			options = { allow_quick_action = true },
			when = {},
		},
		motion_key = textobject.key or trigger_key,
		count = count,
		borrowed = { textobject = textobject, textobject_key = textobject_key, motion_key = trigger_key },
	})
end

return M
