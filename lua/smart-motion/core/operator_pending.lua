--- For motions that run while an operator of Vim, like gU or >, waits for them.
local consts = require("smart-motion.consts")
local targets = require("smart-motion.core.targets")
local visual = require("smart-motion.utils.visual")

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

local SELECT_KEYS = "<Cmd>lua require('smart-motion.core.operator_pending').select_now()<CR>"
local SHIFTS = { [">"] = true, ["<"] = true }

---@type { run: fun(), is_motion: boolean }?
local waiting_selection = nil

--- What `.` shifts: as many lines as last time, from the cursor on
---@type { more_lines: integer, goes_up: boolean }?
local last_shift = nil

--- Select text for an operator that may be waiting. With a count, `>` and `<` would shift a selection
--- that many times, but in >3j the count is for the motion. So they start again without it.
---@param run fun() Selects the text
---@param is_motion? boolean Whether the text goes from the cursor to a target, up or down
function M.select(run, is_motion)
	local operator = vim.v.operator
	if not (SHIFTS[operator] and vim.v.count > 1 and vim.fn.mode(1):find("^no")) then
		run()
		return
	end
	waiting_selection = { run = run, is_motion = is_motion or false }
	vim.api.nvim_feedkeys(operator .. vim.api.nvim_replace_termcodes(SELECT_KEYS, true, false, true), "in", false)
	M.cancel()
end

--- The motion for that second `>`. Called by Vim for the change and for every `.`
function M.select_now()
	local selection = waiting_selection
	waiting_selection = nil
	local cursor = vim.fn.line(".")

	if selection then
		selection.run()
		local first, last = vim.fn.line("v"), vim.fn.line(".")
		first, last = math.min(first, last), math.max(first, last)
		last_shift = { more_lines = last - first, goes_up = selection.is_motion and first < cursor }
	elseif last_shift then
		-- A count before `.` replaces the one in the change
		local shift = last_shift
		shift.more_lines = vim.v.count > 0 and vim.v.count or shift.more_lines
		local first = math.max(shift.goes_up and cursor - shift.more_lines or cursor, 1)
		local last = math.min(shift.goes_up and cursor or cursor + shift.more_lines, vim.fn.line("$"))
		M.select(function()
			visual.select({ row = first - 1, col = 0 }, { row = last - 1, col = 0 }, { linewise = true })
		end, true)
	end
end

---@param pos SmartMotionPosition
---@return SmartMotionPosition # Right after the character at pos
local function after_char(pos)
	local line = vim.api.nvim_buf_get_lines(0, pos.row, pos.row + 1, false)[1]
	if pos.col >= #line then
		return { row = pos.row, col = #line }
	end
	return { row = pos.row, col = pos.col + 1 + vim.str_utf_end(line, pos.col + 1) }
end

--- What a motion covers from the cursor to its target.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionRange
local function range_of(ctx, motion_state)
	local ranges = require("smart-motion.ranges")
	local target = motion_state.selected_jump_target
	local cursor = { row = ctx.cursor_line, col = ctx.cursor_col }
	local is_before = targets.is_before_cursor(ctx, target)

	if motion_state.motion and motion_state.motion.range then
		return ranges.resolve(ctx, motion_state)
	elseif target.type == consts.TARGET_TYPES.LINES then
		return ranges.get_by_name("lines_to_target").run(ctx, require("smart-motion.config").validated, motion_state)
	elseif motion_state.hint_position == consts.HINT_POSITION.END then
		-- e and ge take the last character of the word, and ge also the one at the cursor
		if is_before then
			local last_char = { row = target.end_pos.row, col = math.max(target.end_pos.col - 1, 0) }
			local line = vim.fn.getline(last_char.row + 1)
			last_char.col = last_char.col + vim.str_utf_start(line .. " ", last_char.col + 1)
			return { start_pos = last_char, end_pos = after_char(cursor), linewise = false, inclusive = true }
		end
		return { start_pos = cursor, end_pos = target.end_pos, linewise = false }
	elseif motion_state.exclude_target or motion_state.cursor_to_target then
		return ranges.resolve(ctx, motion_state)
	elseif is_before then
		return { start_pos = target.start_pos, end_pos = cursor, linewise = false }
	end
	return { start_pos = cursor, end_pos = target.start_pos, linewise = false }
end

--- Select lines, with the cursor where Vim leaves it after such a motion.
---@param ctx SmartMotionContext
---@param range SmartMotionRange
---@param keep_col boolean Whether the motion stays in the column, like j and k
local function select_lines(ctx, range, keep_col)
	local wanted_col = require("smart-motion.ranges").wanted_column(ctx)
	local first = range.start_pos.row + 1
	local col = range.start_pos.col
	if keep_col then
		col = math.max(vim.fn.virtcol2col(0, first, wanted_col) - 1, 0)
	end
	M.select(function()
		visual.select(range.start_pos, range.end_pos, { linewise = true })
		vim.cmd("normal! o")
		vim.api.nvim_win_set_cursor(0, { first, col })
	end, true)
end

--- Give the operator what is between the cursor and the target.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
function M.cover(ctx, motion_state)
	local range = range_of(ctx, motion_state)
	local cursor = { row = ctx.cursor_line, col = ctx.cursor_col }
	local ends_line = range.end_pos.col > 0 and range.end_pos.col >= #vim.fn.getline(range.end_pos.row + 1)

	-- Moving the cursor is enough when that is one end, except to the end of a line, where it cannot go
	if range.ends_on_line_before then
		-- Vim has the same rule for a cursor that moves to the start of a line
		local goes_back = targets.is_before_cursor(ctx, motion_state.selected_jump_target)
		local pos = goes_back and range.start_pos or { row = range.end_pos.row + 1, col = 0 }
		vim.api.nvim_win_set_cursor(0, { pos.row + 1, pos.col })
	elseif range.linewise then
		select_lines(ctx, range, motion_state.selected_jump_target.type == consts.TARGET_TYPES.LINES)
	elseif vim.deep_equal(range.end_pos, cursor) and not range.inclusive then
		vim.api.nvim_win_set_cursor(0, { range.start_pos.row + 1, range.start_pos.col })
	elseif vim.deep_equal(range.start_pos, cursor) and not ends_line then
		vim.api.nvim_win_set_cursor(0, { range.end_pos.row + 1, range.end_pos.col })
	elseif vim.v.operator == "d" and require("smart-motion.ranges").leaves_only_blanks(ctx.bufnr, range) then
		select_lines(ctx, range, false)
	else
		M.select(function()
			if not visual.select(range.start_pos, range.end_pos) then
				M.cancel()
			elseif range.inclusive and range.end_pos.col == 0 then
				-- An empty line at the cursor has nothing to take, only the line break before it
				vim.cmd("normal! $")
			end
		end, true)
	end
end

return M
