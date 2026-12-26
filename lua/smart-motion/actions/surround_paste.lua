local pair_defs = require("smart-motion.utils.pair_defs")
local surround_add = require("smart-motion.actions.surround_add")
local log = require("smart-motion.core.log")

---@class SmartMotion.actions.SurroundPaste: SmartMotionActionModuleEntry
local M = {}

--- Wrap a target with the pair that `ds` last removed.
--- Mapped to `gzp` in normal mode. Supports multi-target.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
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

	surround_add.wrap_targets(motion_state, pair)
end

return M
