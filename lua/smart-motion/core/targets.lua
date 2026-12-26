local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local log = require("smart-motion.core.log")
local state = require("smart-motion.core.state")

local TARGET_TYPES = consts.TARGET_TYPES
local DIRECTION = consts.DIRECTION
local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

--- @class Target
--- @field bufnr integer
--- @field winid integer
--- @field text? string
--- @field start_pos { row: integer, col: integer }
--- @field end_pos { row: integer, col: integer }
--- @field type string
--- @field filetype string
--- @field metadata? table

--- Formats a target to ensure consistent structure.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param raw_data table
---@return Target
function M.format_target(ctx, cfg, motion_state, raw_data)
	local target_bufnr = (raw_data.metadata and raw_data.metadata.bufnr) or ctx.bufnr
	local metadata = vim.tbl_deep_extend("force", {
		bufnr = ctx.bufnr,
		winid = ctx.winid,
		filetype = vim.bo[target_bufnr].filetype,
	}, raw_data.metadata or {})

	return vim.tbl_extend("force", {}, raw_data, {
		type = raw_data.type or "unknown",
		metadata = metadata,
	})
end

--- Extracts and formats jump targets using the provided extractor.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param generator thread
---@return string? next_step When a module decided it, instead of the engine
function M.get_targets(ctx, cfg, motion_state, generator)
	local targets = {}
	-- A buffer in several windows gives every target again. The current window comes first.
	local seen = {}

	while true do
		local ok, data_or_error, next_step = exit.safe(coroutine.resume(generator, ctx, cfg, motion_state))
		if not ok then
			log.error("Error in motion '" .. (motion_state.motion.name or "") .. "': " .. tostring(data_or_error))
			return EXIT_TYPE.EARLY_EXIT
		end

		if not data_or_error then
			log.debug("get_targets: no data, breaking out of loop")
			break
		end

		local target = M.format_target(ctx, cfg, motion_state, data_or_error)
		local is_repeated = false
		if motion_state.multi_window and target.start_pos and target.end_pos then
			local start_pos, end_pos = target.start_pos, target.end_pos
			local place =
				table.concat({ target.metadata.bufnr, start_pos.row, start_pos.col, end_pos.row, end_pos.col }, ":")
			is_repeated = seen[place] ~= nil and seen[place] ~= target.metadata.winid
			seen[place] = seen[place] or target.metadata.winid
		end
		if not is_repeated then
			table.insert(targets, target)
		end

		if next_step then
			motion_state.jump_targets = targets
			motion_state.selected_jump_target = targets[#targets]
			return next_step
		end
	end

	if motion_state.direction == DIRECTION.BEFORE_CURSOR then
		targets = vim.fn.reverse(targets)
	end

	motion_state.jump_targets = targets
	motion_state.selected_jump_target = targets[1]
end

--- Sorts targets by position. Operators order them by distance for labels, which mixes lines.
---@param list Target[]
---@param backwards boolean
---@return Target[]
local function sort_by_position(list, backwards)
	local sorted = vim.list_extend({}, list)

	table.sort(sorted, function(a, b)
		if backwards then
			a, b = b, a
		end
		if a.start_pos.row ~= b.start_pos.row then
			return a.start_pos.row < b.start_pos.row
		end
		return a.start_pos.col < b.start_pos.col
	end)

	return sorted
end

--- Where an operator ends when there are fewer targets than the count. Follows Vim:
--- w and e go on to the end of the buffer, b to its start.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param last? Target The furthest target there is
---@return Target?
local function overflow_target(ctx, motion_state, last)
	local overflow = motion_state.count_overflow
	if overflow == "last" then
		-- From inside a closed fold, Vim's k can still go to the top of it
		local goes_up = motion_state.direction == DIRECTION.BEFORE_CURSOR and ctx.cursor_line > 0
		if not last and goes_up and vim.fn.foldclosed(ctx.cursor_line + 1) ~= -1 then
			return M.get_target_under_cursor(ctx, nil, motion_state)
		end
		return last
	end

	local pos
	if overflow == "buffer_start" then
		pos = { row = 0, col = 0 }
		-- Nothing is before it, and Vim refuses to go back from an empty first line. ge does too when
		-- it already got to the first character, as the end of a word.
		local at_start = ctx.cursor_line == 0 and ctx.cursor_col == 0
		local is_end = motion_state.hint_position == consts.HINT_POSITION.END
		local ends_at_start = last
			and last.start_pos.row == 0
			and last.start_pos.col == 0
			and vim.fn.strchars(last.text) <= (is_end and 1 or 0)
		if at_start or ends_at_start then
			return nil
		end
	elseif overflow == "buffer_end" then
		local row = ctx.last_line - 1
		pos = { row = row, col = #vim.api.nvim_buf_get_lines(ctx.bufnr, row, row + 1, false)[1] }
	else
		return nil
	end

	return M.format_target(ctx, nil, motion_state, { text = "", start_pos = pos, end_pos = pos, type = overflow })
end

--- Doubles the lines a motion looks at, unless that adds nothing in its direction.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return boolean widened
local function widen(ctx, motion_state)
	if motion_state.scope == "cursor_line" then
		return false
	end

	local more_above = ctx.cursor_line - motion_state.max_lines > 0
	local more_below = ctx.cursor_line + motion_state.max_lines < ctx.last_line - 1
	local more = (more_above and motion_state.direction ~= DIRECTION.AFTER_CURSOR)
		or (more_below and motion_state.direction ~= DIRECTION.BEFORE_CURSOR)

	if more then
		state.set_rules(motion_state, { max_lines = motion_state.max_lines * 2 })
	end
	return more
end

--- To Vim a closed fold is one line for j and k, and one word for w, b and e, but not for ge.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param sorted Target[] Going away from the cursor
---@return Target[]
local function one_per_fold(ctx, motion_state, sorted)
	local is_ge = motion_state.direction == DIRECTION.BEFORE_CURSOR
		and motion_state.hint_position == consts.HINT_POSITION.END
	local is_word_or_line = motion_state.target_type == TARGET_TYPES.WORDS
		or motion_state.target_type == TARGET_TYPES.LINES
	if not is_word_or_line or is_ge then
		return sorted
	end

	local seen = { [vim.fn.foldclosed(ctx.cursor_line + 1)] = true }
	return vim.tbl_filter(function(target)
		local fold = vim.fn.foldclosed(target.start_pos.row + 1)
		local is_new = fold == -1 or not seen[fold]
		seen[fold] = true
		return is_new
	end, sorted)
end

--- Selects the target a count asks for, counting away from the cursor.
--- With too few targets, `count_overflow` says what to do. Without it a jump goes to the last one,
--- but an operator selects nothing, so a miscount never changes text.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return "rerun"|nil when there are more lines to look at first
function M.select_by_count(ctx, motion_state)
	local sorted = sort_by_position(motion_state.jump_targets or {}, motion_state.direction == DIRECTION.BEFORE_CURSOR)
	sorted = one_per_fold(ctx, motion_state, sorted)
	local target = sorted[motion_state.count_select]

	-- A search only looks where it showed matches
	if not target and not motion_state.search_text and widen(ctx, motion_state) then
		return "rerun"
	end

	if not target then
		local last = sorted[#sorted]
		target = overflow_target(ctx, motion_state, last)
		-- A jump that cannot go all the way still goes as far as it can
		if not motion_state.motion.infer and not require("smart-motion.core.operator_pending").is_waiting(ctx) then
			target = target or last
		end
	end

	motion_state.selected_jump_target = target
end

--- Lists the targets of the current window on one side of the cursor, nearest first.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param before_cursor boolean
---@return Target[]
function M.on_side(ctx, motion_state, before_cursor)
	local on_side = vim.tbl_filter(function(target)
		return target.metadata.winid == ctx.winid and M.is_before_cursor(ctx, target) == before_cursor
	end, motion_state.jump_targets or {})

	return sort_by_position(on_side, before_cursor)
end

---@param ctx SmartMotionContext
---@param target Target
---@return boolean
function M.is_before_cursor(ctx, target)
	local pos = target.start_pos
	return pos.row < ctx.cursor_line or (pos.row == ctx.cursor_line and pos.col < ctx.cursor_col)
end

--- Lists the targets that contain the cursor, the smallest first.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return Target[]
local function targets_around_cursor(ctx, motion_state)
	-- Targets around the cursor are nested, so the one that starts last is the smallest
	return vim.tbl_filter(function(target)
		local start_pos, end_pos = target.start_pos, target.end_pos
		-- On a delimiter, the cursor is in the pair, also when the target is only the inside
		if target.metadata.open_pos and target.metadata.close_pos then
			start_pos, end_pos = target.metadata.open_pos.start, target.metadata.close_pos["end"]
		end
		local starts_before = start_pos.row < ctx.cursor_line
			or (start_pos.row == ctx.cursor_line and start_pos.col <= ctx.cursor_col)
		local ends_after = end_pos.row > ctx.cursor_line
			or (end_pos.row == ctx.cursor_line and end_pos.col > ctx.cursor_col)

		return starts_before and ends_after
	end, sort_by_position(motion_state.jump_targets or {}, true))
end

--- Returns the smallest target that contains the cursor.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return Target|nil
function M.get_target_around_cursor(ctx, motion_state)
	return targets_around_cursor(ctx, motion_state)[1]
end

--- Selects the target that a count asks for, going out from the cursor. With too few there is none, as in Vim.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
function M.select_enclosing(ctx, motion_state)
	motion_state.selected_jump_target = targets_around_cursor(ctx, motion_state)[motion_state.count_select]
end

--- Returns the target the cursor is in, or else the next one, or else the one before it.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return Target|nil
function M.get_closest_target(ctx, motion_state)
	return M.get_target_around_cursor(ctx, motion_state)
		or M.on_side(ctx, motion_state, false)[1]
		or M.on_side(ctx, motion_state, true)[1]
end

--- Returns what the user means without picking a target: from the cursor to the end of the word for
--- dw and ysw, like in Vim, and the closest target for everything else.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@return Target|nil
function M.get_target_at_cursor(ctx, cfg, motion_state)
	local from_cursor = motion_state.motion and motion_state.motion.infer and not motion_state.textobject_key
	return from_cursor and M.get_target_under_cursor(ctx, cfg, motion_state)
		or M.get_closest_target(ctx, motion_state)
end

--- Gets a synthetic jump target directly under the cursor.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@return Target|nil
function M.get_target_under_cursor(ctx, cfg, motion_state)
	local bufnr = ctx.bufnr
	local cursor_line, cursor_col = ctx.cursor_line, ctx.cursor_col
	local line_content = vim.api.nvim_buf_get_lines(bufnr, cursor_line, cursor_line + 1, false)[1]

	if not line_content then
		return nil
	end

	if motion_state.target_type == TARGET_TYPES.LINES then
		return M.format_target(ctx, cfg, motion_state, {
			start_pos = { row = cursor_line, col = 0 },
			end_pos = { row = cursor_line, col = #line_content },
			text = line_content,
			type = motion_state.target_type,
		})
	elseif motion_state.target_type == TARGET_TYPES.WORDS then
		local words_in = require("smart-motion.extractors.words").words_in
		for _, word in ipairs(words_in(line_content, motion_state.word_pattern)) do
			if cursor_col >= word.start_pos and cursor_col < word.end_pos then
				-- Use cursor position as start (not word start) to mirror native vim
				-- dw behavior: delete from cursor to end of word, not the full word.
				-- Full word deletion is covered by native daw/diw.
				return M.format_target(ctx, cfg, motion_state, {
					start_pos = { row = cursor_line, col = cursor_col },
					end_pos = { row = cursor_line, col = word.end_pos },
					text = word.text:sub(cursor_col - word.start_pos + 1),
					type = motion_state.target_type,
				})
			end
		end
	end

	return nil
end

--- Whether the motion key again means what is at the cursor. After a search it is about what was found,
--- so there the key is a label like any other.
---@param motion_state SmartMotionMotionState
---@return boolean
function M.has_quick_action(motion_state)
	return motion_state.allow_quick_action == true and (motion_state.search_text or "") == ""
end

--- What pressing the motion key again takes, as in dww. Nil when that means nothing for the motion.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@return Target|nil
function M.get_quick_target(ctx, cfg, motion_state)
	if not M.has_quick_action(motion_state) then
		return nil
	elseif motion_state.is_textobject then
		return M.get_closest_target(ctx, motion_state)
	end
	return M.get_target_under_cursor(ctx, cfg, motion_state)
end

return M
