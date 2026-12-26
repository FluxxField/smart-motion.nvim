local utils = require("smart-motion.actions.utils")
local ranges = require("smart-motion.ranges")

---@class SmartMotion.actions.Delete: SmartMotionActionModuleEntry
local M = { changes_text = true }

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local bufnr = target.metadata.bufnr
	local range = ranges.resolve(ctx, motion_state)
	local start_row, start_col = range.start_pos.row, range.start_pos.col
	local end_row, end_col = range.end_pos.row, range.end_pos.col
	local linewise = range.linewise

	-- Nothing to work on, so leave the register alone
	if not linewise and start_row == end_row and start_col == end_col then
		return
	end

	local want_col = ranges.wanted_column(ctx)
	-- A count promises what Vim does
	if motion_state.count_select and not linewise then
		linewise = ranges.leaves_only_blanks(bufnr, range)
	end

	local text, regtype
	if linewise then
		local lines = vim.api.nvim_buf_get_lines(bufnr, start_row, end_row + 1, false)
		text = table.concat(lines, "\n")
		regtype = "l"
		utils.set_register(bufnr, start_row, start_col, end_row, end_col, text, regtype, "d", ctx.register)
		vim.api.nvim_buf_set_lines(bufnr, start_row, end_row + 1, false, {})
	else
		local lines = vim.api.nvim_buf_get_text(bufnr, start_row, start_col, end_row, end_col, {})
		text = table.concat(lines, "\n")
		regtype = "c"
		utils.set_register(bufnr, start_row, start_col, end_row, end_col, text, regtype, "d", ctx.register)
		vim.api.nvim_buf_set_text(bufnr, start_row, start_col, end_row, end_col, { "" })
	end

	-- A count covers text from the cursor on, so the cursor belongs where that text was
	if motion_state.count_select then
		local row = math.min(start_row, vim.api.nvim_buf_line_count(bufnr) - 1)
		if linewise and (vim.o.startofline or range.ends_on_line_before) then
			start_col = #vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1]:match("^%s*")
		elseif linewise then
			start_col = math.max(vim.fn.virtcol2col(0, row + 1, want_col) - 1, 0)
		end
		vim.api.nvim_win_set_cursor(0, { row + 1, start_col })
	end
end

return M
