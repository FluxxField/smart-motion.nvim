local log = require("smart-motion.core.log")
local pair_defs = require("smart-motion.utils.pair_defs")

---@class SmartMotion.collectors.Pairs: SmartMotionCollectorModuleEntry
local M = {}

--- @param bufnr integer
--- @param open SmartMotionPosition
--- @param close SmartMotionPosition
--- @param open_char string
--- @param close_char string
--- @return table Pair data object
local function pair_data(bufnr, open, close, open_char, close_char)
	local content_lines = vim.api.nvim_buf_get_text(bufnr, open.row, open.col + #open_char, close.row, close.col, {})
	local content = table.concat(content_lines, "\n")

	return {
		open_pos = { start = open, ["end"] = { row = open.row, col = open.col + #open_char } },
		close_pos = { start = close, ["end"] = { row = close.row, col = close.col + #close_char } },
		pair_open = open_char,
		pair_close = close_char,
		content_text = content,
		full_text = open_char .. content .. close_char,
	}
end

--- Whether the character after these many bytes of the line has a backslash of its own.
--- @param line string
--- @param col integer
--- @return boolean
local function is_escaped(line, col)
	-- Backslashes can escape each other
	return #line:sub(1, col):match("\\*$") % 2 == 1
end

--- Where the strings of a line are, read from its quotes.
--- @param line string
--- @return table<integer, integer> strings Per column inside a string, the column of its opening quote
function M.strings_in(line)
	local strings = {}
	local from = 1
	while true do
		local first = line:find("[\"'`]", from)
		if not first then
			return strings
		end

		local quote = line:sub(first, first)
		local last = first ---@type integer?
		repeat
			last = line:find(quote, last + 1, true)
		until not last or not is_escaped(line, last - 1)

		-- A quote without a second one, like an apostrophe, starts no string
		if last then
			for col = first, last - 2 do
				strings[col] = first - 1
			end
		end
		from = (last or first) + 1
	end
end

--- Finds pairs by reading the text. Quotes only pair up within a line.
--- @param bufnr integer
--- @param start_line integer 0-indexed
--- @param end_line integer 0-indexed (inclusive)
--- @param open_char string
--- @param close_char string
--- @param group_at? fun(row: integer, col: integer): any Only delimiters in the same group make a pair, and those without a group make none
--- @return table[] List of pair data objects
local function scan_pairs(bufnr, start_line, end_line, open_char, close_char, group_at)
	local results = {}
	local is_symmetric = open_char == close_char
	local open_by_group = {}

	for i, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, start_line, end_line + 1, false)) do
		local row = start_line + i - 1
		if is_symmetric then
			open_by_group = {}
		end

		for col = 0, #line - 1 do
			local char = line:sub(col + 1, col + 1)
			local is_delimiter = char == open_char or char == close_char
			if is_symmetric and is_escaped(line, col) then
				is_delimiter = false
			end

			local group = is_delimiter and (not group_at or group_at(row, col))
			if group then
				local stack = open_by_group[group] or {}
				open_by_group[group] = stack

				if char == close_char and #stack > 0 then
					local open = table.remove(stack)
					table.insert(results, pair_data(bufnr, open, { row = row, col = col }, open_char, close_char))
				elseif char == open_char then
					table.insert(stack, { row = row, col = col })
				end
			end
		end
	end

	return results
end

M.scan = scan_pairs

--- The pairs around the cursor that are partly outside the window.
--- @param ctx SmartMotionContext
--- @param start_line integer
--- @param end_line integer
--- @param open_char string
--- @param close_char string
--- @param levels integer How many pairs around the cursor to look at, going out
--- @return table[] List of pair data objects
local function pairs_beyond_window(ctx, start_line, end_line, open_char, close_char, levels)
	if open_char == close_char then
		return {}
	end

	return vim.api.nvim_win_call(ctx.winid or 0, function()
		local results = {}
		local view = vim.fn.winsaveview()
		local col = vim.api.nvim_win_get_cursor(0)[2]
		local char = vim.api.nvim_get_current_line():sub(col + 1, col + 1)

		for level = 1, levels do
			local function search(flags, own_char)
				flags = flags .. (level == 1 and char == own_char and "c" or "")
				local pos = vim.fn.searchpairpos("\\V" .. open_char, "", "\\V" .. close_char, flags, "", 0, 50)
				return pos[1] > 0 and { row = pos[1] - 1, col = pos[2] - 1 } or nil
			end

			local open, close = search("bnW", open_char), search("nW", close_char)
			if not open or not close then
				break
			end
			if open.row < start_line or close.row > end_line then
				table.insert(results, pair_data(ctx.bufnr, open, close, open_char, close_char))
			end
			vim.api.nvim_win_set_cursor(0, { open.row + 1, open.col })
		end
		vim.fn.winrestview(view)
		return results
	end)
end

--- Finds pairs with treesitter, and then the ones it knows nothing about, like in comments and strings.
--- @param ctx SmartMotionContext
--- @param start_line integer
--- @param end_line integer
--- @param open_char string
--- @param close_char string
--- @return table[]? Nil without a tree to trust, which is common while editing
local function parsed_pairs(ctx, start_line, end_line, open_char, close_char)
	local ok, parser = pcall(vim.treesitter.get_parser, ctx.bufnr)
	local trees = ok and parser and parser:parse()
	local root = trees and trees[1] and trees[1]:root()
	if not root or root:has_error() then
		return nil
	end

	local results = {}
	M._collect_ts_pairs(root, ctx.bufnr, open_char, close_char, start_line, end_line, results, ctx.cursor_line)

	local taken = {}
	for _, pair in ipairs(results) do
		for _, pos in ipairs({ pair.open_pos.start, pair.close_pos.start }) do
			taken[pos.row .. ":" .. pos.col] = true
		end
	end

	local rest = scan_pairs(ctx.bufnr, start_line, end_line, open_char, close_char, function(row, col)
		local node = not taken[row .. ":" .. col] and root:named_descendant_for_range(row, col, row, col + 1)
		return node and node:id()
	end)
	vim.list_extend(results, rest)

	return #results > 0 and results or nil
end

--- Collects matching delimiter pairs in the visible buffer, and the ones around the cursor.
--- Reads motion_state.pair_chars to know which pair to find.
--- @return thread A coroutine generator yielding pair data objects
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local pair_chars = motion_state.pair_chars

		if not pair_chars or #pair_chars == 0 then
			log.debug("Pairs collector: no pair_chars specified in motion_state")
			return
		end

		-- Determine visible range
		local winid = ctx.winid or 0
		local start_line = vim.fn.line("w0", winid) - 1 -- 0-indexed
		local end_line = vim.fn.line("w$", winid) - 1

		for _, pair in ipairs(pair_chars) do
			local results = parsed_pairs(ctx, start_line, end_line, pair[1], pair[2])

			if not results then
				results = scan_pairs(ctx.bufnr, start_line, end_line, pair[1], pair[2])
				local levels = motion_state.count_select or 1
				vim.list_extend(results, pairs_beyond_window(ctx, start_line, end_line, pair[1], pair[2], levels))
			end

			for _, result in ipairs(results) do
				coroutine.yield(result)
			end
		end
	end)
end

--- Recursively collects delimiter pairs from treesitter nodes.
--- Looks for nodes whose first/last children match the delimiter chars.
--- @param node TSNode
--- @param bufnr integer
--- @param open_char string
--- @param close_char string
--- @param start_line integer
--- @param end_line integer
--- @param results table[]
--- @param cursor_line? integer Pairs around this line count when they are partly outside the range
function M._collect_ts_pairs(node, bufnr, open_char, close_char, start_line, end_line, results, cursor_line)
	local child_count = node:child_count()

	if child_count >= 2 then
		local first = node:child(0)
		local last = node:child(child_count - 1)

		if first and last then
			local first_text = vim.treesitter.get_node_text(first, bufnr)
			local last_text = vim.treesitter.get_node_text(last, bufnr)

			if first_text == open_char and last_text == close_char then
				local fsr, fsc, fer, fec = first:range()
				local lsr, lsc, ler, lec = last:range()

				-- Only include if within visible range
				local is_around_cursor = cursor_line and fsr <= cursor_line and ler >= cursor_line
				if is_around_cursor or (fsr >= start_line and ler <= end_line) then
					-- Get content between delimiters
					local content_lines = vim.api.nvim_buf_get_text(bufnr, fer, fec, lsr, lsc, {})
					local content = table.concat(content_lines, "\n")

					table.insert(results, {
						open_pos = {
							start = { row = fsr, col = fsc },
							["end"] = { row = fer, col = fec },
						},
						close_pos = {
							start = { row = lsr, col = lsc },
							["end"] = { row = ler, col = lec },
						},
						pair_open = open_char,
						pair_close = close_char,
						content_text = content,
						full_text = open_char .. content .. close_char,
					})
				end
			end
		end
	end

	-- Recurse into children
	for child in node:iter_children() do
		local first_row, _, last_row = child:range()
		if last_row >= start_line and first_row <= end_line then
			M._collect_ts_pairs(child, bufnr, open_char, close_char, start_line, end_line, results, cursor_line)
		end
	end
end

M.metadata = {
	label = "Pairs Collector",
	description = "Collects matching delimiter pairs from the visible buffer",
}

return M
