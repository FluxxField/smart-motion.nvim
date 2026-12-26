local entries = require("smart-motion.visualizers.entries")
local EXIT_TYPE = require("smart-motion.consts").EXIT_TYPE

---@class SmartMotion.visualizers.Quickfix: SmartMotionVisualizerModuleEntry
local M = {}

--- Put the targets in the quickfix list, or the location list with use_loclist, and open it
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local items = vim.tbl_map(function(entry)
		return { bufnr = entry.bufnr, lnum = entry.lnum, col = entry.col + 1, text = entry.text }
	end, entries.get(ctx, motion_state))

	if #items > 0 then
		local what = { title = entries.title(motion_state), items = items }
		if motion_state.use_loclist then
			vim.fn.setloclist(ctx.winid, {}, " ", what)
			vim.cmd("lopen")
		else
			vim.fn.setqflist({}, " ", what)
			vim.cmd("copen")
		end
	end

	-- The user goes on with :cnext and :cprev
	return EXIT_TYPE.EARLY_EXIT
end

M.metadata = {
	label = "Quickfix Visualizer",
	description = "Populates quickfix list with targets for navigation",
	motion_state = {
		dim_background = false,
		is_list = true,
	},
}

return M
