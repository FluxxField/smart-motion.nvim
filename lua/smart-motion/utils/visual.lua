--- Visual selections. An operator that waits for a motion works on them too.
local M = {}

--- Leave visual mode, so that a new selection replaces the old one.
function M.leave()
	if vim.fn.mode():find("^[vV\22]") then
		vim.cmd("normal! \27")
	end
end

--- Whether a selection that is going on would not contain the character at its new end.
---@param pos { row: integer, col: integer } Where the cursor goes
---@return boolean
function M.excludes_cursor(pos)
	if vim.o.selection ~= "exclusive" or not vim.fn.mode():find("^[v\22]") then
		return false
	end
	local other_end = vim.fn.getpos("v")
	return pos.row + 1 > other_end[2] or (pos.row + 1 == other_end[2] and pos.col + 1 >= other_end[3])
end

--- Select a range of the current buffer, whatever the user's 'selection' is.
---@param start_pos { row: integer, col: integer }
---@param end_pos { row: integer, col: integer } Exclusive
---@param opts? { linewise?: boolean, inclusive?: boolean } With inclusive, an empty line at the end is a part of it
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
	-- Only visual mode can have the cursor on a line break, so the start gets there from the other end
	if start_pos.col > 0 and start_pos.col >= #vim.api.nvim_get_current_line() then
		vim.api.nvim_win_set_cursor(0, { start_pos.row + 1, start_pos.col })
		vim.cmd("normal! o")
	end

	local row, col = end_pos.row, end_pos.col
	local inclusive, exclusive_selection = opts and opts.inclusive, vim.o.selection == "exclusive"
	local ends_at_line_start = col == 0 and row > start_pos.row
	if ends_at_line_start and not inclusive then
		-- Treesitter ends a node with a line break at the start of the next line
		row = row - 1
		col = #vim.fn.getline(row + 1) - (exclusive_selection and 0 or 1)
	elseif ends_at_line_start and not exclusive_selection and vim.fn.getline(row + 1) ~= "" then
		-- Up to and with the line break
		row = row - 1
		col = #vim.fn.getline(row + 1)
	elseif not exclusive_selection then
		col = col - 1
	end
	col = math.max(col, 0)
	vim.api.nvim_win_set_cursor(0, { row + 1, col })
	return true
end

return M
