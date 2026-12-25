local pair_defs = require("smart-motion.utils.pair_defs")
local surround_add = require("smart-motion.actions.surround_add")
local log = require("smart-motion.core.log")

---@type SmartMotionActionModuleEntry
local M = {}

--- Wrap a target with the pair that `ds` last removed.
--- Mapped to `gzp` in normal mode. Supports multi-target.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	if not target then
		log.debug("surround_paste: no selected target")
		return
	end

	local pair = pair_defs.last_removed
	if not pair then
		log.debug("surround_paste: no pair removed yet (use ds( first)")
		return
	end

	-- Several targets are in reverse order, so wrapping one does not move the next
	local selected = motion_state.selected_jump_targets
	for _, each in ipairs(selected and #selected > 0 and selected or { target }) do
		surround_add.wrap(each.metadata.bufnr, { start_pos = each.start_pos, end_pos = each.end_pos }, pair)
	end
end

return M
