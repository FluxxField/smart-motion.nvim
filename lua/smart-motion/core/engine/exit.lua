local consts = require("smart-motion.consts")
local selection = require("smart-motion.core.selection")
local operator_pending = require("smart-motion.core.operator_pending")
local module_loader = require("smart-motion.utils.module_loader")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

--- Resolve the action name for multi_action dispatch.
--- Checks the action registry to find the name matching the resolved action module.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param action_module table|nil
---@return string|nil
local function _resolve_action_name(ctx, cfg, motion_state, action_module)
	-- Explicit action on the motion (e.g. "surround", "surround_add")
	local motion = motion_state.motion
	if motion and motion.action and motion.action ~= "default" then
		return motion.action
	end

	-- For infer motions, look up by action_key in the action registry
	if motion and motion.infer and motion.action_key then
		local registries = require("smart-motion.core.registries"):get()
		local entry = registries.actions.get_by_key(motion.action_key)
		if entry then
			-- Find the name by scanning by_name
			for name, e in pairs(registries.actions.by_name) do
				if e == entry then
					return name
				end
			end
		end
	end

	return nil
end

--- Run the action of the motion on the selected target.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.act(ctx, cfg, motion_state)
	local action = module_loader.get_module(ctx, cfg, motion_state, "action")
	if operator_pending.is_waiting(ctx) and not motion_state.is_textobject then
		require("smart-motion.actions.jump").run(ctx, cfg, motion_state)
	elseif action and action.run then
		require("smart-motion.core.dot_repeat").run_action(ctx, cfg, motion_state, action)
	end
end

function M.run(ctx, cfg, motion_state, exit_type)
	if exit_type == EXIT_TYPE.EARLY_EXIT then
		return
	end

	local modules = module_loader.get_modules(ctx, cfg, motion_state, { "visualizer", "action" })

	-- Multi-selection path (count-based): skip hint selection, go straight to multi-select
	if exit_type == EXIT_TYPE.CONTINUE_TO_MULTI_SELECTION then
		motion_state.is_searching_mode = false

		-- Render labels if not already assigned
		if vim.tbl_isempty(motion_state.assigned_hint_labels) then
			if not modules.visualizer or not modules.visualizer.run then
				return
			end
			modules.visualizer.run(ctx, cfg, motion_state)
		end

		local multi_selection = require("smart-motion.core.multi_selection")
		local selected_targets = multi_selection.wait_for_multi_selection(ctx, cfg, motion_state)

		if not selected_targets or #selected_targets == 0 then
			return
		end

		motion_state.selected_jump_targets = selected_targets
		-- Set first doc-order target for compatibility
		local forward_first = selected_targets[#selected_targets] -- reverse-sorted, so last = first in doc order
		motion_state.selected_jump_target = forward_first

		-- Resolve action name for multi_action dispatch
		motion_state.resolved_action_name = _resolve_action_name(ctx, cfg, motion_state, modules.action)

		-- Dispatch via multi_action
		local multi_action = require("smart-motion.core.multi_action")
		multi_action.run(ctx, cfg, motion_state, modules.action)
		return
	end

	if exit_type == EXIT_TYPE.CONTINUE_TO_SELECTION then
		motion_state.is_searching_mode = false
		selection.run(ctx, cfg, motion_state)
	end

	-- Expansion phase: after target selected, allow growing/shrinking the range
	-- (several targets were picked with `*`, which grows them too)
	if motion_state.selected_jump_target and not motion_state.selected_jump_targets then
		local key = require("smart-motion.core.expansion").run(ctx, cfg, motion_state)
		if key then
			require("smart-motion.core.input").put_back(key)
		end
	end

	-- Multi-target dispatch (from expansion-based multi-select)
	if motion_state.selected_jump_targets then
		motion_state.resolved_action_name = _resolve_action_name(ctx, cfg, motion_state, modules.action)
		local multi_action = require("smart-motion.core.multi_action")
		multi_action.run(ctx, cfg, motion_state, modules.action)
		return
	end

	if motion_state.selected_jump_target then
		M.act(ctx, cfg, motion_state)
	end
end

return M
