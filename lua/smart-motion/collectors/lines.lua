local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local line_window = require("smart-motion.utils.line_window")

local EXIT_TYPE = consts.EXIT_TYPE

---@class SmartMotionLineData
---@field line_number integer
---@field text string

---@type SmartMotionCollectorModuleEntry
local M = {}

--- Collects the lines a motion looks at.
--- @return thread A coroutine generator yielding SmartMotionLineData objects
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		exit.throw_if(not vim.api.nvim_buf_is_valid(ctx.bufnr), EXIT_TYPE.EARLY_EXIT)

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
