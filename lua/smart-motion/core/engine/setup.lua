local exit = require("smart-motion.core.events.exit")
local utils = require("smart-motion.utils")
local consts = require("smart-motion.consts")
local resolve = require("smart-motion.core.engine.resolve")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

---@param request SmartMotionRequest
---@return SmartMotionContext, SmartMotionConfig, SmartMotionMotionState
local function prepare(request)
	local ctx, cfg = utils.prepare_motion()
	exit.throw_if(not ctx or not cfg, EXIT_TYPE.EARLY_EXIT)

	return ctx, cfg, resolve.run(ctx, cfg, request)
end

---@param trigger_key string
---@param opts? { count?: integer, multi_select_budget?: number }
function M.run(trigger_key, opts)
	local motion = require("smart-motion.motions").get_by_key(trigger_key)
	exit.throw_if(not motion, EXIT_TYPE.EARLY_EXIT)

	return prepare(vim.tbl_extend("force", { motion = motion, motion_key = trigger_key }, opts or {}))
end

--- Set up a textobject on its own, for i/a in visual and operator-pending modes.
--- @param textobject SmartMotionTextobjectEntry
--- @param textobject_key string "inside" or "around"
function M.run_with_textobject(textobject, textobject_key)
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
			metadata = textobject.metadata,
		},
		motion_key = trigger_key,
		borrowed = { textobject = textobject, textobject_key = textobject_key, motion_key = trigger_key },
	})
end

return M
