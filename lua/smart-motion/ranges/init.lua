--- Ranges: how much an operator covers once a target is selected.
--- A motion names one with `range = "..."`. Operators like delete, yank and change all use it.
local consts = require("smart-motion.consts")

local DIRECTION = consts.DIRECTION

---@class SmartMotionRange
---@field start_pos SmartMotionPosition
---@field end_pos SmartMotionPosition Exclusive
---@field linewise boolean Whether it covers whole lines
---@field inclusive? boolean Whether the motion ends on its last character, like e, and not before it, like w
---@field ends_on_line_before? boolean Whether Vim's rule for motions that end at the start of a line applied

---@class SmartMotionRanges: SmartMotionRangeRegistry
local ranges = require("smart-motion.core.registry")("ranges")

---@param bufnr integer
---@param row integer
---@return string
local function get_line(bufnr, row)
	return vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""
end

---@param ctx SmartMotionContext
---@return SmartMotionPosition
local function cursor_pos(ctx)
	return { row = ctx.cursor_line, col = ctx.cursor_col }
end

---@param a SmartMotionPosition
---@param b SmartMotionPosition
---@return boolean
local function is_before(a, b)
	return a.row < b.row or (a.row == b.row and a.col < b.col)
end

--- Where `w` ends for an operator. The last word a count passes never takes the operator into
--- the next line: Vim stops at the end of the line that word is on.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionPosition
local function word_motion_end(ctx, motion_state)
	local target, cursor = motion_state.selected_jump_target, cursor_pos(ctx)
	local word = target.start_pos
	local at_buffer_end = target.type == "buffer_end"

	-- With fewer words than the count, no word was the last one
	local out_of_words = at_buffer_end and motion_state.count_select > #motion_state.jump_targets + 1
	local follows_a_word = not at_buffer_end and get_line(ctx.bufnr, word.row):sub(1, word.col):find("%S")
	if word.row == cursor.row or out_of_words or follows_a_word then
		return word
	end

	-- Find the line of the word before the target. Only lines of blanks can be in between.
	local row = at_buffer_end and word.row or word.row - 1
	while row > cursor.row and get_line(ctx.bufnr, row):find("^%s+$") do
		row = row - 1
	end

	-- An empty line is a word of its own, and passing it does lead to the next line
	local line = get_line(ctx.bufnr, row)
	if line == "" and row < word.row then
		return { row = row + 1, col = 0 }
	end
	return { row = row, col = #line }
end

---@type table<string, SmartMotionRangeModuleEntry>
local range_entries = {
	target = {
		run = function(ctx, cfg, motion_state)
			local target = motion_state.selected_jump_target
			return {
				start_pos = target.start_pos,
				end_pos = target.end_pos,
				linewise = target.type == "lines",
				inclusive = true,
			}
		end,
		metadata = {
			label = "Target",
			description = "The target itself, wherever the cursor is",
		},
	},

	until_target = {
		run = function(ctx, cfg, motion_state)
			local target, cursor = motion_state.selected_jump_target, cursor_pos(ctx)
			if is_before(cursor, target.start_pos) then
				return { start_pos = cursor, end_pos = target.start_pos, linewise = false }
			end
			return { start_pos = target.end_pos, end_pos = cursor, linewise = false }
		end,
		metadata = {
			label = "Until Target",
			description = "From the cursor up to the target, without the target",
		},
	},

	through_target = {
		run = function(ctx, cfg, motion_state)
			local target, cursor = motion_state.selected_jump_target, cursor_pos(ctx)
			local linewise = target.type == "lines"
			if motion_state.direction == DIRECTION.AFTER_CURSOR or is_before(cursor, target.start_pos) then
				return { start_pos = cursor, end_pos = target.end_pos, linewise = linewise, inclusive = true }
			end
			return { start_pos = target.start_pos, end_pos = cursor, linewise = linewise }
		end,
		metadata = {
			label = "Through Target",
			description = "From the cursor to the far side of the target",
		},
	},

	until_word = {
		run = function(ctx, cfg, motion_state)
			return {
				start_pos = cursor_pos(ctx),
				end_pos = word_motion_end(ctx, motion_state),
				linewise = false,
			}
		end,
		metadata = {
			label = "Until Word",
			description = "From the cursor up to a later word, stopping at the end of a line like Vim's w",
		},
	},

	lines_to_target = {
		run = function(ctx, cfg, motion_state)
			local row = motion_state.selected_jump_target.start_pos.row
			local first, last = math.min(row, ctx.cursor_line), math.max(row, ctx.cursor_line)

			-- A closed fold is one line to Vim, so take all of it
			local fold_start, fold_end = vim.fn.foldclosed(first + 1), vim.fn.foldclosedend(last + 1)
			first = fold_start ~= -1 and fold_start - 1 or first
			last = fold_end ~= -1 and fold_end - 1 or last

			return {
				start_pos = { row = first, col = 0 },
				end_pos = { row = last, col = #get_line(ctx.bufnr, last) },
				linewise = true,
			}
		end,
		metadata = {
			label = "Lines To Target",
			description = "Whole lines, from the cursor line through the target's line",
		},
	},
}

ranges.register_many(range_entries)

--- Whether only blanks come before a position on its line.
---@param bufnr integer
---@param pos SmartMotionPosition
---@return boolean
function ranges.starts_line(bufnr, pos)
	return pos.col <= #get_line(bufnr, pos.row):match("^%s*")
end

--- The screen column Vim keeps the cursor in when it changes lines.
---@param ctx SmartMotionContext
---@return integer
function ranges.wanted_column(ctx)
	local columns = vim.fn.virtcol({ ctx.cursor_line + 1, ctx.cursor_col + 1 }, true) --[[@as integer[] ]]
	local first, last = columns[1], columns[2]
	local line = vim.api.nvim_buf_get_lines(ctx.bufnr, ctx.cursor_line, ctx.cursor_line + 1, false)[1]
	return line:sub(ctx.cursor_col + 1, ctx.cursor_col + 1) == "\t" and last or first
end

--- Vim's d takes whole lines when only blanks are left before and after the text it deletes.
---@param bufnr integer
---@param range SmartMotionRange
---@return boolean
function ranges.leaves_only_blanks(bufnr, range)
	return range.end_pos.row > range.start_pos.row
		and ranges.starts_line(bufnr, range.start_pos)
		and get_line(bufnr, range.end_pos.row):find("^%s*$", range.end_pos.col + 1) ~= nil
end

--- The rule Vim has for every exclusive motion that ends at the start of a line (:help exclusive-linewise):
--- it ends on the line before, and covers whole lines when it also starts at the start of one.
---@param bufnr integer
---@param range SmartMotionRange
---@return SmartMotionRange
local function end_on_line_before(bufnr, range)
	if range.linewise or range.inclusive or range.end_pos.col > 0 or range.end_pos.row <= range.start_pos.row then
		return range
	end

	local row = range.end_pos.row - 1
	return {
		start_pos = range.start_pos,
		end_pos = { row = row, col = #get_line(bufnr, row) },
		linewise = ranges.starts_line(bufnr, range.start_pos),
		ends_on_line_before = true,
	}
end

--- Going forwards, Vim takes a closed fold as a whole when an operator starts or ends in it.
---@param ctx SmartMotionContext
---@param range SmartMotionRange
---@return SmartMotionRange
local function with_whole_folds(ctx, range)
	local start_pos, end_pos = range.start_pos, range.end_pos
	if range.linewise or is_before(start_pos, cursor_pos(ctx)) then
		return range
	end

	local first, last = vim.fn.foldclosed(start_pos.row + 1), vim.fn.foldclosedend(end_pos.row + 1)
	if first ~= -1 then
		start_pos = { row = first - 1, col = 0 }
	end
	if last ~= -1 and (end_pos.col > 0 or range.inclusive) then
		end_pos = { row = last - 1, col = #vim.fn.getline(last) }
	end
	return vim.tbl_extend("force", range, { start_pos = start_pos, end_pos = end_pos })
end

--- The name of the range a motion uses. `exclude_target` and `cursor_to_target` are the
--- motion_state spelling of two of them, for modules and modes that set one.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return string
local function range_name(ctx, motion_state)
	-- A range grown by hand is exactly what was picked
	if motion_state.is_expanded_range then
		return "target"
	end

	-- The cursor's position means nothing in another file, so nothing can go from it to the target
	local metadata = motion_state.selected_jump_target.metadata
	if metadata and metadata.bufnr and metadata.bufnr ~= ctx.bufnr then
		return "target"
	end

	return (motion_state.motion and motion_state.motion.range)
		or (motion_state.exclude_target and "until_target")
		or (motion_state.cursor_to_target and "through_target")
		or "target"
end

--- What an operator covers for the selected target.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionRange
function ranges.resolve(ctx, motion_state)
	local name = range_name(ctx, motion_state)
	local entry = ranges.get_by_name(name)
	if not entry then
		require("smart-motion.core.log").error("Unknown range '" .. name .. "'")
		entry = ranges.get_by_name("target") --[[@as SmartMotionRangeModuleEntry]]
	end

	local range = entry.run(ctx, require("smart-motion.config").validated, motion_state)
	return motion_state.count_select and end_on_line_before(ctx.bufnr, with_whole_folds(ctx, range)) or range
end

return ranges
