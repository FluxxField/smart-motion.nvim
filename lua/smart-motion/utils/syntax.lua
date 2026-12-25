--- Ranges of the syntax tree.
local M = {}

---@param a { row: integer, col: integer }
---@param b { row: integer, col: integer }
---@return boolean
local function is_before(a, b)
	return a.row < b.row or (a.row == b.row and a.col < b.col)
end

--- The text of a node, without a line break at its end.
---@param bufnr integer
---@param node TSNode
---@return { row: integer, col: integer } start_pos
---@return { row: integer, col: integer } end_pos
local function node_range(bufnr, node)
	local start_row, start_col, end_row, end_col = node:range()
	if end_col == 0 and end_row > start_row then
		end_row = end_row - 1
		end_col = #vim.api.nvim_buf_get_lines(bufnr, end_row, end_row + 1, false)[1]
	end
	return { row = start_row, col = start_col }, { row = end_row, col = end_col }
end

--- The smallest named node that contains a range and is larger than it.
---@param bufnr integer
---@param start_pos { row: integer, col: integer }
---@param end_pos { row: integer, col: integer }
---@return { start_pos: { row: integer, col: integer }, end_pos: { row: integer, col: integer } }|nil
function M.enclosing(bufnr, start_pos, end_pos)
	local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
	if not ok or not parser then
		return nil
	end
	parser:parse({ start_pos.row, end_pos.row + 1 })

	local range = { start_pos.row, start_pos.col, end_pos.row, end_pos.col }
	local smallest

	-- Every language here has its own tree, like the CSS in an HTML file
	parser:for_each_tree(function(tree)
		if not vim.treesitter.node_contains(tree:root(), range) then
			return
		end

		local node = tree:root():named_descendant_for_range(unpack(range))
		while node do
			local node_start, node_end = node_range(bufnr, node)
			local contains = not is_before(start_pos, node_start) and not is_before(node_end, end_pos)
			local is_larger = is_before(node_start, start_pos) or is_before(end_pos, node_end)

			if contains and is_larger then
				local is_smallest = not smallest
					or is_before(smallest.start_pos, node_start)
					or is_before(node_end, smallest.end_pos)
				if is_smallest then
					smallest = { start_pos = node_start, end_pos = node_end }
				end
				return
			end
			node = node:parent()
		end
	end)

	return smallest
end

return M
