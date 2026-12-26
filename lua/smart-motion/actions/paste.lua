local log = require("smart-motion.core.log")
local registers = require("smart-motion.utils.registers")
local targets = require("smart-motion.core.targets")

---@class SmartMotion.actions.Paste: SmartMotionActionModuleEntry
local M = { changes_text = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local before = motion_state.paste_mode == "before"

	-- pt and pT stop on the near side of the target. Whole lines have no such side.
	if motion_state.exclude_target and vim.fn.getregtype(ctx.register or '"') ~= "V" then
		before = not targets.is_before_cursor(ctx, target)
	end

	local pos = target.start_pos
	if not before then
		pos = { row = target.end_pos.row, col = math.max(0, target.end_pos.col - 1) }
	end

	local ok, err = pcall(vim.api.nvim_win_call, target.metadata.winid or 0, function()
		vim.api.nvim_win_set_cursor(0, { pos.row + 1, pos.col })
		vim.cmd("normal! " .. registers.prefix(ctx.register) .. (before and "P" or "p"))
	end)

	if not ok then
		log.error("Action Paste: " .. tostring(err))
	end
end

return M
