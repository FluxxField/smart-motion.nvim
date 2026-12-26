local consts = require("smart-motion.consts")
local log = require("smart-motion.core.log")
local operator_pending = require("smart-motion.core.operator_pending")
local visual = require("smart-motion.utils.visual")

local DIRECTION = consts.DIRECTION
local HINT_POSITION = consts.HINT_POSITION

---@class SmartMotion.actions.Jump: SmartMotionActionModuleEntry
local M = {}

--- Where the cursor goes: on the target, or next to it for t and T.
---@param target SmartMotionTarget
---@param motion_state SmartMotionMotionState
---@return SmartMotionPosition
local function landing_pos(target, motion_state)
	local start_pos, end_pos = target.start_pos, target.end_pos
	if motion_state.hint_position == HINT_POSITION.END then
		return { row = end_pos.row, col = math.max(end_pos.col - 1, 0) }
	end
	if motion_state.exclude_target and motion_state.direction == DIRECTION.BEFORE_CURSOR then
		return end_pos
	end
	if motion_state.exclude_target and motion_state.direction == DIRECTION.AFTER_CURSOR then
		return { row = start_pos.row, col = math.max(start_pos.col - 1, 0) }
	end
	return start_pos
end

--- Executes the actual cursor movement to the given target.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	-- d3w works from the cursor, so there is nowhere to go. Going there would scroll and open folds.
	if motion_state.count_select and motion_state.motion.infer and motion_state.motion.range then
		return
	end

	local target = motion_state.selected_jump_target
	if type(target) ~= "table" or not target.start_pos or not target.end_pos then
		log.error("jump called with an invalid target: " .. vim.inspect(target))
		return
	end

	-- Motions like j and k stay out of the jumplist, as in Vim
	if cfg.save_to_jumplist and not motion_state.skip_jumplist then
		vim.cmd("normal! m'")
	end

	if operator_pending.is_waiting(ctx) then
		operator_pending.cover(ctx, motion_state)
		return
	end

	local winid = target.metadata.winid
	if winid and winid ~= vim.api.nvim_get_current_win() then
		vim.api.nvim_set_current_win(winid)
	end

	local pos = landing_pos(target, motion_state)
	if motion_state.hint_position == HINT_POSITION.END and visual.excludes_cursor(pos) then
		pos = target.end_pos
	end
	local success, err = pcall(vim.api.nvim_win_set_cursor, winid or 0, { pos.row + 1, pos.col })
	if not success then
		log.error("Failed to move cursor: " .. tostring(err))
		return
	end

	-- Open any folds at the target position
	if cfg.open_folds_on_jump then
		vim.cmd("normal! zv")
	end

	log.debug(string.format("Cursor moved to line %d, col %d", pos.row, pos.col))
end

return M
