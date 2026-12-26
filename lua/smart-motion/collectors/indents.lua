local line_window = require("smart-motion.utils.line_window")

---@class SmartMotion.collectors.Indents: SmartMotionCollectorModuleEntry
local M = {}

local CLOSING_WORDS = {
	["end"] = true, endif = true, endfor = true, endwhile = true, endfunction = true, endtry = true,
	fi = true, done = true, esac = true,
}

--- Whether a line does nothing but close a block, like `})` or `end`. `} else {` also opens one.
---@param line string
---@return boolean
local function only_closes(line)
	local word = line:match("^%s*(%a+)[%)%]},;%s]*$")
	return CLOSING_WORDS[word] or line:find("^%s*[%)%]}>][%)%]},;%s]*$") ~= nil or line:find("^%s*</[^<]*$") ~= nil
end

---@param line string
---@param tabstop integer
---@return integer? width Nil for a blank line
local function indent_of(line, tabstop)
	local blanks = line:match("^(%s*)%S")
	if not blanks then
		return nil
	end

	local width = 0
	for char in blanks:gmatch(".") do
		width = char == "\t" and width + tabstop - width % tabstop or width + 1
	end
	return width
end

--- The column in a line where its indentation reaches a width.
---@param line string
---@param width integer
---@param tabstop integer
---@return integer
local function column_at(line, width, tabstop)
	for col = 0, #line do
		if indent_of(line:sub(1, col) .. "x", tabstop) >= width then
			return col
		end
	end
	return 0
end

--- Collects every block of indented lines that starts in view. Blocks inside others count too.
--- @return thread A coroutine generator yielding targets that cover whole lines
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, -1, false)
		local tabstop = vim.bo[ctx.bufnr].tabstop
		local first, last = line_window(ctx, motion_state)

		---@param row integer
		---@param step 1|-1
		---@return integer? row The next line that is not blank
		---@return integer width
		local function next_line(row, step)
			repeat
				row = row + step
			until not lines[row] or lines[row]:find("%S")
			return lines[row] and row, lines[row] and indent_of(lines[row], tabstop) or 0
		end

		--- Rows count from 1 in here, like in `lines`
		local function yield_block(from, to, width)
			local col = column_at(lines[from], width, tabstop)

			if motion_state.object_scope == "around" then
				local opening, opening_width = next_line(from, -1)
				local closing, closing_width = next_line(to, 1)
				if opening then
					from, col = opening, #lines[opening]:match("^%s*")
				end
				if opening and closing and closing_width == opening_width and only_closes(lines[closing]) then
					to = closing
				end
			end

			coroutine.yield({
				text = table.concat(lines, "\n", from, to),
				start_pos = { row = from - 1, col = col },
				end_pos = { row = to - 1, col = #lines[to] },
				type = "lines",
			})
		end

		for row = first + 1, last + 1 do
			local width = indent_of(lines[row], tabstop)
			local _, outside = next_line(row, -1)

			-- More than one block starts here when a later line is indented less, but not back outside
			local to = row
			while width and width > outside do
				local below, below_width = next_line(to, 1)
				if below and below_width >= width then
					to = below
				else
					yield_block(row, to, width)
					width = below_width
				end
			end
		end
	end)
end

M.metadata = {
	label = "Indent Collector",
	description = "Collects blocks of indented lines. Around adds the lines that open and close them",
}

return M
