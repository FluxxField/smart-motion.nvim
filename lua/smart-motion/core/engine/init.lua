local exit_event = require("smart-motion.core.events.exit")
local setup = require("smart-motion.core.engine.setup")
local handle_exit = require("smart-motion.core.engine.exit")
local flow_state = require("smart-motion.core.flow_state")
local pipeline = require("smart-motion.core.engine.pipeline")
local consts = require("smart-motion.consts")
local highlight = require("smart-motion.core.highlight")
local loop = require("smart-motion.core.engine.loop")
local log = require("smart-motion.core.log")
local infer = require("smart-motion.core.engine.infer")
local selection = require("smart-motion.core.selection")
local utils = require("smart-motion.utils")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

--- @param trigger_key string
--- @param opts? { count?: integer, multi_select_budget?: number }
function M.run(trigger_key, opts)
	local ctx, cfg, motion_state

	local exit_type = exit_event.wrap(function()
		ctx, cfg, motion_state = setup.run(trigger_key, opts)
		if motion_state.motion.infer then
			motion_state = infer.run(ctx, cfg, motion_state)
		end

		-- Flow picks the first target. A count asks for a specific one, so it wins.
		local in_flow = flow_state.evaluate_flow_at_motion_start()
		if in_flow and not motion_state.count_select and not motion_state.multi_select_budget then
			pipeline.run(ctx, cfg, motion_state)
			exit_event.throw_if(motion_state.selected_jump_target, EXIT_TYPE.AUTO_SELECT)
		end

		-- Dimming makes labels stand out. Without labels there is only something to see while searching.
		if selection.uses_labels(motion_state) or motion_state.is_searching_mode then
			highlight.dim_background(ctx, cfg, motion_state)
		end

		loop.run(ctx, cfg, motion_state)
	end)

	handle_exit.run(ctx, cfg, motion_state, exit_type)
	utils.reset_motion(ctx, cfg, motion_state)
end

--- Run the engine with a textobject config directly (no registry lookup).
--- Used by i/a keymaps in visual and operator-pending modes.
--- @param textobject SmartMotionTextobjectEntry
--- @param textobject_key string "inside" or "around"
function M.run_textobject(textobject, textobject_key)
	local ctx, cfg, motion_state

	local exit_type = exit_event.wrap(function()
		ctx, cfg, motion_state = setup.run_with_textobject(textobject, textobject_key)

		if flow_state.evaluate_flow_at_motion_start() then
			pipeline.run(ctx, cfg, motion_state)
			exit_event.throw_if(motion_state.selected_jump_target, EXIT_TYPE.AUTO_SELECT)
		end

		highlight.dim_background(ctx, cfg, motion_state)

		loop.run(ctx, cfg, motion_state)
	end)

	handle_exit.run(ctx, cfg, motion_state, exit_type)
	utils.reset_motion(ctx, cfg, motion_state)
end

return M
