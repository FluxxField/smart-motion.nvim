local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local log = require("smart-motion.core.log")
local line_window = require("smart-motion.utils.line_window")

local EXIT_TYPE = consts.EXIT_TYPE

---@type SmartMotionCollectorModuleEntry
local M = {}

--- Collects targets by matching vim regex patterns against buffer lines.
--- @return thread A coroutine generator yielding pattern match targets
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		exit.throw_if(not vim.api.nvim_buf_is_valid(ctx.bufnr), EXIT_TYPE.EARLY_EXIT)

		local patterns = motion_state.patterns
		if not patterns or #patterns == 0 then
			log.debug("Patterns collector: no patterns configured")
		end
		exit.throw_if(not patterns or #patterns == 0, EXIT_TYPE.EARLY_EXIT)

		local first, last = line_window(ctx, motion_state)

		for line_number = first, last do
			local line = vim.api.nvim_buf_get_lines(ctx.bufnr, line_number, line_number + 1, false)[1]

			if line and #line > 0 then
				local matched_this_line = false

				for pattern_index, pattern in ipairs(patterns) do
					if matched_this_line and motion_state.patterns_whole_line then
						break
					end

					local search_start = 0

					while search_start < #line do
						local ok, match_data = pcall(vim.fn.matchstrpos, line, pattern, search_start)

						if not ok or match_data[2] == -1 then
							break
						end

						local match, match_start, match_end = match_data[1], match_data[2], match_data[3]

						if match == "" then
							break
						end

						if motion_state.patterns_whole_line then
							matched_this_line = true
							coroutine.yield({
								text = line,
								line_number = line_number,
								start_pos = { row = line_number, col = 0 },
								end_pos = { row = line_number, col = #line },
								type = "pattern",
								metadata = {
									pattern_index = pattern_index,
								},
							})
							break
						else
							coroutine.yield({
								text = match,
								line_number = line_number,
								start_pos = { row = line_number, col = match_start },
								end_pos = { row = line_number, col = match_end },
								type = "pattern",
								metadata = {
									pattern_index = pattern_index,
								},
							})
						end

						search_start = match_end
					end
				end
			end
		end
	end)
end

M.metadata = {
	label = "Pattern Collector",
	description = "Collects targets by matching vim regex patterns against buffer lines",
}

return M
