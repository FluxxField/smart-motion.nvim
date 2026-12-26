--- Visual selections. An operator that waits for a motion works on them too.
local M = {}

--- Leave visual mode, so that a new selection replaces the old one.
function M.leave()
	if vim.fn.mode():find("^[vV\22]") then
		vim.cmd("normal! \27")
	end
end

--- Select a range of the current buffer, whatever the user's 'selection' is.
---@param start_pos { row: integer, col: integer }
---@param end_pos { row: integer, col: integer } Exclusive
---@param opts? { linewise?: boolean }
---@return boolean selected False when there is nothing in the range
function M.select(start_pos, end_pos, opts)
	local linewise = opts and opts.linewise
	local is_empty = start_pos.row == end_pos.row and start_pos.col == end_pos.col
	if is_empty and not linewise and vim.fn.getline(start_pos.row + 1) ~= "" then
		return false
	end

	M.leave()
	vim.api.nvim_win_set_cursor(0, { start_pos.row + 1, start_pos.col })
	vim.cmd("normal! " .. (linewise and "V" or "v"))
	if linewise then
		vim.api.nvim_win_set_cursor(0, { end_pos.row + 1, 0 })
		return true
	end

	local row, col = end_pos.row, end_pos.col
	-- Treesitter ends a node with a line break at the start of the next line
	if col == 0 and row > start_pos.row then
		row = row - 1
		col = #vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
	end
	if vim.o.selection ~= "exclusive" then
		col = math.max(col - 1, 0)
	end
	vim.api.nvim_win_set_cursor(0, { row + 1, col })
	return true
end

return M
