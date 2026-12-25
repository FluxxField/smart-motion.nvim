local consts = require("smart-motion.consts")
local module_loader = require("smart-motion.utils.module_loader")
local targets = require("smart-motion.core.targets")
local flow_state = require("smart-motion.core.flow_state")
local key_resolver = require("smart-motion.core.key_resolver")
local resolve = require("smart-motion.core.engine.resolve")
local state = require("smart-motion.core.state")

local RESOLVE_TYPE = key_resolver.RESOLVE_TYPE

local M = {}

--- Hand the operator, count and motion to Vim.
--- Both are inserted ahead of keys the user has already typed, motion first,
--- so Vim reads: operator, count, motion, then the rest of the typing.
--- @param count? integer
--- @param operator string
--- @param motion_key string
--- @param remap boolean Whether mappings apply to motion_key (user/plugin "o" mode keymaps)
local function feed_to_vim(count, operator, motion_key, remap)
	local keys = vim.api.nvim_replace_termcodes(operator, true, false, true) .. (count or "")
	vim.api.nvim_feedkeys(motion_key, remap and "mi" or "ni", false)
	vim.api.nvim_feedkeys(keys, "ni", false)
end

--- Decide what a count means for the motion after an operator.
---   multi_select on               -> pick that many labels
---   count_behavior = "native"     -> let Vim do it, for operators Vim has too
---   when.count                    -> select the Nth target, no labels (d3w, d2t))
---   none of these                 -> the count is ignored and labels are shown
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
--- @param input SmartMotionInput
--- @return boolean handled Vim does the rest
local function decide_count(cfg, motion_state, input)
	local composable = input.borrowed.composable
	if not input.count or not composable then
		return false
	end

	local multi_select = motion_state.multi_select or cfg.multi_select
	if multi_select and multi_select.enabled then
		input.multi_select_budget = input.count
		return false
	end

	local operator = motion_state.motion.action_key
	if cfg.count_behavior == "native" and composable.when.count and consts.VIM_OPERATORS[operator] then
		feed_to_vim(input.count, operator, composable.trigger_key, false)
		return true
	end
	return false
end

--- Handle the fallback case when no extractor was resolved.
--- Checks for line actions (dd, yy), treesitter search (R),
--- and feeds remaining keys back to vim for native handling.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
local function handle_no_extractor(ctx, cfg, motion_state)
	local motion_key = motion_state.motion_key

	-- Line action: operator key repeated (dd, yy, cc)
	if motion_key == motion_state.motion.action_key then
		state.set_rules(motion_state, { target_type = "lines" })

		local action = module_loader.get_module(ctx, cfg, motion_state, "action")
		local action_name = action.name:gsub("_jump$", "")
		local line_action =
			module_loader.get_module_by_name(ctx, cfg, motion_state, "actions", action_name .. "_line")

		if line_action and line_action.run then
			motion_state.selected_jump_target = targets.get_target_under_cursor(ctx, cfg, motion_state)

			if motion_state.selected_jump_target then
				line_action.run(ctx, cfg, motion_state)
				return
			end
		end
	end

	-- Special case: R (treesitter search) called from operator context (yR, dR, cR).
	if motion_key == "R" then
		require("smart-motion.actions.treesitter_search").run(nil, motion_state.motion.action_key)
		return
	end

	feed_to_vim(motion_state.count, motion_state.motion.trigger_key, motion_key, true)
end

--- Let Vim find what a motion covers that SmartMotion does not have.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param operator_state SmartMotionMotionState
--- @param result table What key_resolver found
--- @param count? integer
local function leave_to_vim(ctx, cfg, operator_state, result, count)
	local action = module_loader.get_module(ctx, cfg, operator_state, "action")

	-- An operator that Vim does not have, like ys, is Vim's g@ with the function of its action
	if action and action.start_operator then
		local keys = action.start_operator(result.is_line and (count or 1) or nil)
		feed_to_vim(not result.is_line and count or nil, "g@", keys or result.motion_key, true)
		return
	end

	feed_to_vim(count, operator_state.motion.trigger_key, result.motion_key, true)
end

--- Read what follows an operator, and resolve both together.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param operator_state SmartMotionMotionState The operator on its own
--- @return SmartMotionMotionState? Nil when there is nothing left to do: cancelled, done, or left to Vim
function M.run(ctx, cfg, operator_state)
	local operator = operator_state.input

	local result = key_resolver.resolve(operator_state)
	if not result then
		flow_state.reset()
		return
	end

	-- Counts on both sides of the operator multiply, like in Vim (2d3w = 6 words)
	local count = operator.count
	if result.count then
		count = (count or 1) * result.count
	end

	if result.type == RESOLVE_TYPE.FALLBACK then
		leave_to_vim(ctx, cfg, operator_state, result, count)
		return
	end

	local input = {
		motion = operator.motion,
		motion_key = result.motion_key,
		borrowed = result,
		count = count,
		multi_select_budget = operator.multi_select_budget,
	}
	if decide_count(cfg, operator_state, input) then
		return
	end

	local motion_state = resolve.run(ctx, cfg, input)
	if not motion_state.motion.extractor then
		handle_no_extractor(ctx, cfg, motion_state)
		return
	end

	return motion_state
end

return M
