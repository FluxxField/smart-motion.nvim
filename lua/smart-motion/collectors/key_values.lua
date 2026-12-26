--- Finds keys and values by what is between them, so no language needs its own rules: a syntax node
--- with `=` or `:` in it has its key before that and its value after it.
local line_window = require("smart-motion.utils.line_window")

---@class SmartMotion.collectors.KeyValues: SmartMotionCollectorModuleEntry
local M = {}

local SEPARATORS = {}
for _, separator in ipairs({
	":", "=", ":=", "=>", "+=", "-=", "*=", "/=", "%=", "//=", "**=", "..=", ".=",
	"||=", "&&=", "??=", "|=", "&=", "^=", "<<=", ">>=",
}) do
	SEPARATORS[separator] = true
end

--- Nodes that have a separator between two other things
local NOT_PAIRS = {
	arrow_function = true,
	lambda_expression = true,
	labeled_statement = true,
	slice = true,
}

--- What grammars call the key, for nodes with more than that before the separator
local KEY_FIELDS = { "key", "name", "left", "pattern", "declarator", "property" }

---@class SmartMotionKeyValue
---@field key { [1]: integer, [2]: integer, [3]: integer, [4]: integer } Start row and column, end row and column
---@field value { [1]: integer, [2]: integer, [3]: integer, [4]: integer }

---@param node TSNode
---@return SmartMotionKeyValue?
local function read_node(node)
	if NOT_PAIRS[node:type()] then
		return nil
	end

	local key, value_start, value_end
	local after_separator, has_keyword = false, false
	for child in node:iter_children() do
		local kind, named = child:type(), child:named()
		if key and not named and SEPARATORS[kind] and not (kind == ":" and has_keyword) then
			-- The last one counts: `x: number = 5`
			after_separator, value_start, value_end = true, nil, nil
		elseif after_separator and kind ~= ";" and kind ~= "," then
			value_start, value_end = value_start or child, child
		elseif named then
			key = key or child
		else
			-- `if x:` and `a ? b : c` are not pairs, but `let x = 5` is
			has_keyword = true
		end
	end
	if not value_start or not value_end then
		return nil
	end

	for _, field in ipairs(KEY_FIELDS) do
		local named_key = node:field(field)[1]
		if named_key then
			key = named_key
			break
		end
	end

	local value_row, value_col = value_start:start()
	local end_row, end_col = value_end:end_()
	return { key = { key:range() }, value = { value_row, value_col, end_row, end_col } }
end

---@param node TSNode
---@param first integer
---@param last integer
---@param found SmartMotionKeyValue[]
local function walk(node, first, last, found)
	for child in node:iter_children() do
		local start_row, _, end_row = child:range()
		if child:named() and start_row <= last and end_row >= first then
			table.insert(found, read_node(child))
			walk(child, first, last, found)
		end
	end
end

--- For files without a parser: `key = value` or `key: value` on a line of its own.
---@param line string
---@param row integer
---@return SmartMotionKeyValue?
local function read_line(line, row)
	local key_start, key_end, value_start = line:match("^%s*()[%w_\"'][%w_%-%./\"' ]-()%s*:?=%s*()[^=%s]")
	if not key_start then
		key_start, key_end, value_start = line:match("^%s*()[%w_\"'][%w_%-%./\"' ]-()%s*:%s+()%S")
	end
	if not key_start then
		return nil
	end

	local value_end = #line:gsub("[,;]?%s*$", "")
	return { key = { row, key_start - 1, row, key_end - 1 }, value = { row, value_start - 1, row, value_end } }
end

---@param bufnr integer
---@param first integer
---@param last integer
---@return SmartMotionKeyValue[]
local function find(bufnr, first, last)
	local found = {}

	local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
	if ok and parser then
		-- Only the range, and with it the other languages in there, like JSON in Markdown
		parser:parse({ first, last + 1 })
		parser:for_each_tree(function(tree)
			walk(tree:root(), first, last, found)
		end)
		return found
	end

	for i, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, first, last + 1, false)) do
		table.insert(found, read_line(line, first + i - 1))
	end
	return found
end

--- What to select: `key_value_part` is "key" or "value", without it the whole pair.
---@param bufnr integer
---@param pair SmartMotionKeyValue
---@param motion_state SmartMotionMotionState
---@return integer, integer, integer, integer
local function range_of(bufnr, pair, motion_state)
	local part = motion_state.key_value_part
	local from, to = pair[part] or pair.key, pair[part] or pair.value
	local start_row, start_col, end_row, end_col = from[1], from[2], to[3], to[4]
	if motion_state.object_scope == "around" then
		if part == "key" then
			-- With the separator
			end_row, end_col = pair.value[1], pair.value[2]
		else
			-- With the comma or semicolon that ends it
			local line = vim.api.nvim_buf_get_lines(bufnr, end_row, end_row + 1, false)[1] or ""
			end_col = (line:match("^%s*[,;]()", end_col + 1) or end_col + 1) - 1
		end
	end
	return start_row, start_col, end_row, end_col
end

--- Collects the keys or the values in view, of assignments, settings, table fields and so on.
--- @return thread A coroutine generator yielding targets
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local first, last = line_window(ctx, motion_state)

		for _, pair in ipairs(find(ctx.bufnr, first, last)) do
			local start_row, start_col, end_row, end_col = range_of(ctx.bufnr, pair, motion_state)
			local text = vim.api.nvim_buf_get_text(ctx.bufnr, start_row, start_col, end_row, end_col, {})
			coroutine.yield({
				text = table.concat(text, "\n"),
				start_pos = { row = start_row, col = start_col },
				end_pos = { row = end_row, col = end_col },
				type = "key_value",
			})
		end
	end)
end

M.metadata = {
	label = "Key Value Collector",
	description = "Collects the keys or values of assignments, settings and table fields",
}

return M
