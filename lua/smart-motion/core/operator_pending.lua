--- For motions that run while an operator of Vim, like gU or >, waits for them.
local M = {}

---@param ctx SmartMotionContext
---@return boolean
function M.is_waiting(ctx)
	return ctx.mode ~= nil and ctx.mode:find("^no") ~= nil
end

--- Cancel the operator. When a motion just stops, Vim runs the operator without any movement:
--- `>` indents the line, and `c` starts to insert.
function M.cancel()
	-- Running no keys makes Vim keep waiting for a motion when this one ends, and Esc then cancels
	-- like it does for the user. The keys already typed have to stay out of that run.
	vim.fn.inputsave()
	vim.api.nvim_feedkeys("", "x", false)
	vim.fn.inputrestore()
	vim.api.nvim_feedkeys("\27", "in", false)
end

return M
