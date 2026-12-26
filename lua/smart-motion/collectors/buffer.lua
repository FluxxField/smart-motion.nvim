---@class SmartMotion.collectors.Buffer: SmartMotionCollectorModuleEntry
local M = {}

--- Collects the whole buffer as one target.
--- @return thread A coroutine generator yielding one target
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, -1, false)
		local first, last = 1, #lines

		if motion_state.object_scope == "inside" then
			while first <= last and not lines[first]:find("%S") do
				first = first + 1
			end
			while last > first and not lines[last]:find("%S") do
				last = last - 1
			end
		end
		if first > last then
			return
		end

		coroutine.yield({
			text = table.concat(lines, "\n", first, last),
			start_pos = { row = first - 1, col = 0 },
			end_pos = { row = last - 1, col = #lines[last] },
			type = "lines",
		})
	end)
end

M.metadata = {
	label = "Buffer Collector",
	description = "Collects the whole buffer as one target. Inside leaves out blank lines at the start and end",
}

return M
