--- Turns targets into lines for a list: the quickfix list or a picker.
local M = {}

---@class SmartMotionListEntry
---@field target SmartMotionTarget
---@field text string One line that says what the target is
---@field bufnr integer
---@field path string Full path, "" for a buffer without a file
---@field name string Short name to show
---@field lnum integer 1-indexed
---@field col integer 0-indexed
---@field end_lnum integer 1-indexed
---@field end_col integer 0-indexed, not part of the target

--- A piece of code is easier to recognize by its line than by its own text, which can be many lines.
---@param target SmartMotionTarget
---@param line string
---@return string
local function describe(target, line)
	local text = target.text or ""
	local is_message = target.type == "diagnostic" or target.type == "quickfix"
	if text == "" or not is_message and (target.type == "treesitter" or text:find("\n", 1, true)) then
		text = line
	end
	return vim.trim((text:gsub("%s*[\r\n]%s*", " ")))
end

---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionListEntry[]
function M.get(ctx, motion_state)
	return vim.tbl_map(function(target)
		local bufnr = target.metadata and target.metadata.bufnr or ctx.bufnr
		local path = vim.api.nvim_buf_get_name(bufnr)
		local row = target.start_pos.row
		return {
			target = target,
			text = describe(target, vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""),
			bufnr = bufnr,
			path = path,
			name = path ~= "" and vim.fn.fnamemodify(path, ":t") or "[No Name]",
			lnum = row + 1,
			col = target.start_pos.col,
			end_lnum = target.end_pos.row + 1,
			end_col = target.end_pos.col,
		}
	end, motion_state.jump_targets or {})
end

--- What the list is about: the label of the motion.
---@param motion_state SmartMotionMotionState
---@return string
function M.title(motion_state)
	local motion = motion_state.motion or {}
	return motion.metadata and motion.metadata.label or "SmartMotion"
end

return M
