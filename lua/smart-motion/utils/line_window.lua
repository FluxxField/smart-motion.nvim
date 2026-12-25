--- Which lines a collector should look at.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return integer first 0-indexed
---@return integer last 0-indexed, inclusive
return function(ctx, motion_state)
	local around = motion_state.max_lines or 100
	local first = math.max(0, ctx.cursor_line - around)
	local last = math.min(vim.api.nvim_buf_line_count(ctx.bufnr) - 1, ctx.cursor_line + around)

	-- The filter would drop anything else, so do not collect it in the first place
	if motion_state.scope == "visible" then
		first = math.max(first, vim.fn.line("w0", ctx.winid) - 1)
		last = math.min(last, vim.fn.line("w$", ctx.winid) - 1)
	elseif motion_state.scope == "cursor_line" then
		first, last = ctx.cursor_line, ctx.cursor_line
	end

	return first, last
end
