local setup = require("smart-motion.core.engine.setup")
local handle_exit = require("smart-motion.core.engine.exit")
local flow_state = require("smart-motion.core.flow_state")
local pipeline = require("smart-motion.core.engine.pipeline")
local consts = require("smart-motion.consts")
local highlight = require("smart-motion.core.highlight")
local loop = require("smart-motion.core.engine.loop")
local infer = require("smart-motion.core.engine.infer")
local selection = require("smart-motion.core.selection")
local operator_pending = require("smart-motion.core.operator_pending")
local utils = require("smart-motion.utils")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@return string? next_step One of consts.EXIT_TYPE
local function find_targets(ctx, cfg, motion_state)
	-- Flow picks the closest target. A count asks for a specific one, and a search needs its text first.
	local in_flow = flow_state.evaluate_flow_at_motion_start()
	-- A list has to be seen. An operator changes text, so it never picks a target on its own.
	local wants_labels = motion_state.count_select
		or motion_state.motion.infer
		or operator_pending.is_waiting(ctx)
		or motion_state.multi_select_budget
		or motion_state.is_searching_mode
		or motion_state.is_list
	if in_flow and not wants_labels then
		local next_step = pipeline.run(ctx, cfg, motion_state)
		if next_step then
			return next_step
		end
		if motion_state.selected_jump_target then
			selection.select_without_label(ctx, cfg, motion_state)
			return EXIT_TYPE.AUTO_SELECT
		end
	end

	-- Dimming makes labels stand out. Without labels there is only something to see while searching.
	if selection.uses_labels(motion_state) or motion_state.is_searching_mode then
		highlight.dim_background(ctx, cfg, motion_state)
	end

	return loop.run(ctx, cfg, motion_state)
end

---@param ctx? SmartMotionContext
---@param cfg? SmartMotionValidConfig
---@param motion_state? SmartMotionMotionState Nil when there is nothing to run
local function run(ctx, cfg, motion_state)
	if not ctx or not cfg or not motion_state then
		return
	end

	if motion_state.motion.infer then
		-- Nil when the user cancelled, or when Vim takes over
		local with_target = infer.run(ctx, cfg, motion_state)
		if not with_target then
			return utils.reset_motion(ctx, cfg, motion_state)
		end
		motion_state = with_target
	end

	handle_exit.run(ctx, cfg, motion_state, find_targets(ctx, cfg, motion_state))
	if operator_pending.is_waiting(ctx) and not motion_state.selected_jump_target then
		operator_pending.cancel()
	end
	utils.reset_motion(ctx, cfg, motion_state)
end

--- @param trigger_key string
--- @param opts? { count?: integer, multi_select_budget?: number }
function M.run(trigger_key, opts)
	run(setup.run(trigger_key, opts))
end

--- Run the engine with a textobject config directly (no registry lookup).
--- Used by i/a keymaps in visual and operator-pending modes.
--- @param textobject SmartMotionTextobjectEntry
--- @param textobject_key string "inside" or "around"
--- @param count? integer
function M.run_textobject(textobject, textobject_key, count)
	run(setup.run_with_textobject(textobject, textobject_key, count))
end

return M
