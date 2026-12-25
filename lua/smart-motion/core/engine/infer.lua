local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local module_loader = require("smart-motion.utils.module_loader")
local targets = require("smart-motion.core.targets")
local key_resolver = require("smart-motion.core.key_resolver")
local resolve = require("smart-motion.core.engine.resolve")
local log = require("smart-motion.core.log")

local EXIT_TYPE = consts.EXIT_TYPE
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
	exit.throw(EXIT_TYPE.EARLY_EXIT)
end

--- Decide what a count means for the motion after an operator.
---   multi_select on               -> pick that many labels
---   count_behavior = "native"     -> let Vim do it, for operators Vim has too
---   count_passthrough             -> select the Nth target, no labels (d3w, d2t))
---   none of these                 -> the count is ignored and labels are shown
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
--- @param request SmartMotionRequest
local function decide_count(cfg, motion_state, request)
	local composable = request.borrowed.composable
	if not request.count or not composable then
		return
	end

	local multi_select = motion_state.multi_select or cfg.multi_select
	if multi_select and multi_select.enabled then
		request.multi_select_budget = request.count
		return
	end

	local operator = motion_state.motion.action_key
	if cfg.count_behavior == "native" and composable.count_passthrough and consts.VIM_OPERATORS[operator] then
		feed_to_vim(request.count, operator, composable.trigger_key, false)
	end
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
		motion_state.target_type = "lines"

		local action = module_loader.get_module(ctx, cfg, motion_state, "action")
		local action_name = action.name:gsub("_jump$", "")
		local line_action =
			module_loader.get_module_by_name(ctx, cfg, motion_state, "actions", action_name .. "_line")

		if line_action and line_action.run then
			motion_state.selected_jump_target = targets.get_target_under_cursor(ctx, cfg, motion_state)

			if motion_state.selected_jump_target then
				line_action.run(ctx, cfg, motion_state)
				exit.throw(EXIT_TYPE.EARLY_EXIT)
			end
		end
	end

	-- Special case: R (treesitter search) called from operator context (yR, dR, cR).
	if motion_key == "R" then
		require("smart-motion.actions.treesitter_search").run(nil, motion_state.motion.action_key)
		exit.throw(EXIT_TYPE.EARLY_EXIT)
	end

	feed_to_vim(motion_state.count, motion_state.motion.trigger_key, motion_key, true)
end

--- Read what follows an operator, and resolve both together.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param operator_state SmartMotionMotionState The operator on its own
--- @return SmartMotionMotionState
function M.run(ctx, cfg, operator_state)
	local operator = operator_state.request

	local result = key_resolver.resolve(operator_state)
	exit.throw_if(not result, EXIT_TYPE.EARLY_EXIT)

	-- Counts on both sides of the operator multiply, like in Vim (2d3w = 6 words)
	local count = operator.count
	if result.count then
		count = (count or 1) * result.count
	end

	if result.type == RESOLVE_TYPE.FALLBACK then
		feed_to_vim(count, operator.motion.trigger_key, result.motion_key, true)
	end

	local request = {
		motion = operator.motion,
		motion_key = result.motion_key,
		borrowed = result,
		count = count,
		multi_select_budget = operator.multi_select_budget,
	}
	decide_count(cfg, operator_state, request)

	local motion_state = resolve.run(ctx, cfg, request)
	if not motion_state.motion.extractor then
		handle_no_extractor(ctx, cfg, motion_state)
	end

	return motion_state
end

return M
