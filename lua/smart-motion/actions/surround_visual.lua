local edit = require("smart-motion.utils.edit")
local surround_add = require("smart-motion.actions.surround_add")

---@class SmartMotion.actions.SurroundVisual: SmartMotionActionModuleEntry
local M = {}

--- What a block selection covers of each line. Lines that end before the block have nothing in it.
---@param bufnr integer
---@return SmartMotionSurroundRange[]
local function block_ranges(bufnr)
	local first_col, last_col = vim.fn.virtcol("'<", true), vim.fn.virtcol("'>", true)
	local left = math.min(first_col[1], last_col[1])
	local right = math.max(first_col[2], last_col[2])
	if vim.o.selection == "exclusive" then
		right = math.max(math.max(first_col[1], last_col[1]) - 1, math.min(first_col[2], last_col[2]))
	end
	local to_line_end = vim.fn.winsaveview().curswant == vim.v.maxcol
	local first, last = vim.fn.line("'<"), vim.fn.line("'>")

	local ranges = {}
	for i, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, first - 1, last, false)) do
		local lnum = first + i - 1
		if vim.fn.virtcol({ lnum, "$" }) > left then
			local start_col = vim.fn.virtcol2col(0, lnum, left) - 1
			local end_byte = vim.fn.virtcol2col(0, lnum, right)
			table.insert(ranges, {
				start_pos = { row = lnum - 1, col = start_col },
				end_pos = {
					row = lnum - 1,
					col = to_line_end and #line or end_byte + vim.str_utf_end(line, end_byte),
				},
			})
		end
	end
	return ranges
end

--- Visual surround: wrap visual selection with prompted delimiter.
--- Mapped to `S` in visual mode.
function M.run()
	-- Exit visual mode to set marks, then read them
	vim.cmd("normal! \27")

	local bufnr = vim.api.nvim_get_current_buf()
	if not edit.is_allowed(bufnr) then
		return
	end
	local mode = vim.fn.visualmode()
	local ranges = mode == "\22" and block_ranges(bufnr)
		or { surround_add.range_between_marks(bufnr, "<", ">", mode == "V") }

	local pair = surround_add.ask(bufnr, ranges)
	if not pair then
		return
	end
	for _, range in ipairs(ranges) do
		surround_add.wrap(bufnr, range, pair)
	end
end

return M
