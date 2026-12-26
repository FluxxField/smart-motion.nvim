local line_window = require("smart-motion.utils.line_window")

---@class SmartMotionLineData
---@field line_number integer
---@field text string
---@field metadata? table

---@class SmartMotion.collectors.Lines: SmartMotionCollectorModuleEntry
local M = {}

--- Collects the lines a motion looks at.
--- @return thread A coroutine generator yielding SmartMotionLineData objects
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		if not vim.api.nvim_buf_is_valid(ctx.bufnr) then
			return
		end

		local first, last = line_window(ctx, motion_state)

		for line_number = first, last do
			local line = vim.api.nvim_buf_get_lines(ctx.bufnr, line_number, line_number + 1, false)[1]

			if line then
				coroutine.yield({
					line_number = line_number,
					text = line,
				})
			end
		end
	end)
end

M.metadata = {
	label = "Line Collector",
	description = "Collects full lines, as far as the motion's scope reaches",
}

return M
