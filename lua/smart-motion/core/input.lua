--- The only place that reads keys.
local M = {}

M.ESC = "\027"
M.ENTER = "\r"

--- Wait for a key.
---@return string? key Nil after Ctrl-C
function M.read()
	local ok, key = pcall(vim.fn.getcharstr)
	return ok and key or nil
end

--- Wait for a key, but not forever.
---@param timeout_ms? number Nil waits like M.read
---@return string? key
---@return boolean timed_out False with no key means Ctrl-C
function M.read_within(timeout_ms)
	if not timeout_ms then
		return M.read(), false
	end

	local interrupted = false
	local ready, reason = vim.wait(timeout_ms, function()
		-- Ctrl-C is an error when it comes during this check, and the reason -2 at any other moment
		local ok, key = pcall(vim.fn.getchar, 1)
		interrupted = not ok
		return interrupted or key ~= 0
	end, 10)
	if interrupted or not ready then
		return nil, not interrupted and reason == -1
	end

	return M.read(), false
end

--- Put a key back, in front of what the user has typed since.
---@param key string
---@param opts? { remap?: boolean } With remap, when it can be a mapping of the user
function M.put_back(key, opts)
	-- Special keys such as <BS> start with byte 0x80 and are already in the form Vim uses internally
	local is_special = key:byte() == 0x80
	vim.api.nvim_feedkeys(key, opts and opts.remap and "it" or "in", not is_special)
end

---@param key string
---@return boolean
function M.is_backspace(key)
	return key == "\b" or vim.fn.keytrans(key) == "<BS>"
end

return M
