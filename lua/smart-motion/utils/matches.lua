--- Loops over every match of a pattern in a line: `for text, start_col, end_col in matches(line, pattern)`.
--- Columns are byte offsets and end_col is exclusive. An invalid pattern matches nothing.
---@param line string
---@param pattern string Vim regex
---@return fun(): string?, integer?, integer?
return function(line, pattern)
	local col = 0

	return function()
		local ok, match = pcall(vim.fn.matchstrpos, line, pattern, col)
		if not ok or match[2] == -1 then
			return nil
		end

		local text, start_col, end_col = match[1], match[2], match[3]
		-- Matches can touch, so continue right where this one ends. Only an empty match needs a step.
		col = end_col > start_col and end_col or end_col + 1

		return text, start_col, end_col
	end
end
