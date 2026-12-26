local pair_defs = require("smart-motion.utils.pair_defs")
local action_utils = require("smart-motion.actions.utils")
local consts = require("smart-motion.consts")
local highlight_mod = require("smart-motion.core.highlight")
local edit = require("smart-motion.utils.edit")
local log = require("smart-motion.core.log")

---@class SmartMotion.actions.Surround: SmartMotionActionModuleEntry
local M = {}

--- Put other text in place of the delimiters of one or more pairs.
--- When the user typed an opening char (e.g. ds( ), the padding inside goes too.
--- @param motion_state SmartMotionMotionState
--- @param targets SmartMotionTarget[]
--- @param open_text string
--- @param close_text string
local function _replace_delimiters(motion_state, targets, open_text, close_text)
	local typed = motion_state.motion_key and pair_defs.get_pair(motion_state.motion_key)
	local strip_padding = typed and typed.pad

	-- Pairs can be in each other, so sort all their delimiters before any of them moves
	local edits_by_buffer = {}
	for _, target in ipairs(targets) do
		local bufnr = target.metadata.bufnr
		local open, close = vim.deepcopy(target.metadata.open_pos), vim.deepcopy(target.metadata.close_pos)

		local function is_space(row, col)
			local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1]
			return line:sub(col + 1, col + 1) == " "
		end
		if strip_padding and is_space(open["end"].row, open["end"].col) then
			open["end"].col = open["end"].col + 1
		end
		-- With one space in the pair, it is already gone
		local has_more = edit.is_before(open["end"], close.start)
		if strip_padding and has_more and is_space(close.start.row, close.start.col - 1) then
			close.start.col = close.start.col - 1
		end

		local edits = edits_by_buffer[bufnr] or {}
		edits_by_buffer[bufnr] = edits
		table.insert(edits, { start_pos = open.start, end_pos = open["end"], text = open_text })
		table.insert(edits, { start_pos = close.start, end_pos = close["end"], text = close_text })
	end

	for bufnr, edits in pairs(edits_by_buffer) do
		edit.replace(bufnr, edits)
	end
end

--- Deletes delimiter characters from the buffer.
--- @param motion_state SmartMotionMotionState
--- @param targets SmartMotionTarget[]
local function _delete_delimiters(motion_state, targets)
	_replace_delimiters(motion_state, targets, "", "")

	-- For gzp
	local meta = targets[#targets].metadata
	pair_defs.last_removed = { open = meta.pair_open, close = meta.pair_close, pad = false }

	log.debug(string.format("surround delete: removed %d pairs", #targets))
end

--- Yanks delimiter characters to the register.
--- @param ctx SmartMotionContext
--- @param motion_state SmartMotionMotionState
local function _yank_delimiters(ctx, motion_state)
	local target = motion_state.selected_jump_target
	local meta = target.metadata
	local bufnr = target.metadata.bufnr

	local text = meta.pair_open .. meta.pair_close

	action_utils.set_register(
		bufnr,
		meta.open_pos.start.row,
		meta.open_pos.start.col,
		meta.close_pos["end"].row,
		meta.close_pos["end"].col,
		text,
		"c",
		"y",
		ctx.register
	)

	-- For gzp
	pair_defs.last_removed = { open = meta.pair_open, close = meta.pair_close, pad = false }

	log.debug(string.format("surround yank: yanked '%s'", text))
end

--- Highlights the open and close delimiters with SmartMotionSelected.
--- Returns extmark IDs for cleanup.
--- @param bufnr number
--- @param open_pos table
--- @param close_pos table
--- @return number[] extmark_ids
local function _highlight_delimiters(bufnr, open_pos, close_pos)
	local ids = {}
	ids[#ids + 1] = vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, open_pos.start.row, open_pos.start.col, {
		end_row = open_pos["end"].row,
		end_col = open_pos["end"].col,
		hl_group = "SmartMotionSelected",
	})
	ids[#ids + 1] = vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, close_pos.start.row, close_pos.start.col, {
		end_row = close_pos["end"].row,
		end_col = close_pos["end"].col,
		hl_group = "SmartMotionSelected",
	})
	return ids
end

--- Clears extmarks created by _highlight_delimiters.
--- @param bufnr number
--- @param ids number[]
local function _clear_delimiter_highlights(bufnr, ids)
	for _, id in ipairs(ids) do
		vim.api.nvim_buf_del_extmark(bufnr, consts.ns_id, id)
	end
end

--- Changes delimiter characters by prompting for a replacement, once for all pairs.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
--- @param targets SmartMotionTarget[]
local function _change_delimiters(ctx, cfg, motion_state, targets)
	-- Clear hint labels before showing the selected delimiters
	highlight_mod.clear(ctx, cfg, motion_state)

	-- Highlight the selected delimiters so the user sees what they're changing
	local highlighted = {}
	for _, target in ipairs(targets) do
		local meta = target.metadata
		highlighted[target] = _highlight_delimiters(meta.bufnr, meta.open_pos, meta.close_pos)
	end
	vim.cmd("redraw")

	local new_pair = pair_defs.ask(motion_state)

	-- Clean up highlights regardless of outcome
	for target, ids in pairs(highlighted) do
		_clear_delimiter_highlights(target.metadata.bufnr, ids)
	end

	if not new_pair then
		return
	end

	-- An opening char as the replacement adds padding
	_replace_delimiters(motion_state, targets, pair_defs.texts(new_pair))
	log.debug(string.format("surround change: %d pairs to '%s%s'", #targets, new_pair.open, new_pair.close))
end

--- Changes the name of a tag or function call. The user types the new one, and `.` uses it again.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
--- @param places SmartMotionPlace[] Where the name is
--- @param pattern? string What of the typed text is the name
local function _change_name(ctx, cfg, motion_state, places, pattern)
	local meta = motion_state.selected_jump_target.metadata
	highlight_mod.clear(ctx, cfg, motion_state)

	if motion_state.is_repeating and motion_state.typed_name then
		edit.replace(
			meta.bufnr,
			vim.tbl_map(function(place)
				return vim.tbl_extend("error", { text = motion_state.typed_name }, place)
			end, places)
		)
		return
	end

	edit.type_in_all(meta.winid, places, {
		pattern = pattern,
		on_leave = function(name)
			motion_state.typed_name = name
			require("smart-motion.core.dot_repeat").register_after_insert(ctx, motion_state)
		end,
	})
end

--- @param pos SmartMotionPosition
--- @param offset integer
--- @param length integer
--- @return SmartMotionPlace
local function _place_after(pos, offset, length)
	return {
		start_pos = { row = pos.row, col = pos.col + offset },
		end_pos = { row = pos.row, col = pos.col + offset + length },
	}
end

--- Dispatching action for surround operations.
--- Checks motion_state.motion.action_key to determine operation.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local action_key = motion_state.motion.action_key
	local target = motion_state.selected_jump_target

	if action_key == "y" then
		_yank_delimiters(ctx, motion_state)
		return
	elseif action_key ~= "d" and action_key ~= "c" then
		log.debug("surround: unsupported action_key '" .. tostring(action_key) .. "'")
		return
	end

	-- Several targets come from picking more of them with `*`
	local targets = motion_state.selected_jump_targets
	local is_single = not targets or #targets == 0
	if is_single then
		targets = { target }
	end
	for _, each in ipairs(targets) do
		if not edit.is_allowed(each.metadata.bufnr) then
			return
		end
	end

	local meta = target.metadata
	if action_key == "d" then
		_delete_delimiters(motion_state, targets)
	elseif is_single and meta.tag_name then
		-- After "<" and "</"
		_change_name(ctx, cfg, motion_state, {
			_place_after(meta.open_pos.start, 1, #meta.tag_name),
			_place_after(meta.close_pos.start, 2, #meta.tag_name),
		}, "^[%w_%-%.%:]*")
	elseif is_single and meta.func_name then
		-- The open delimiter is the name with its "("
		local open = meta.open_pos
		_change_name(ctx, cfg, motion_state, {
			_place_after(open.start, 0, open["end"].col - 1 - open.start.col),
		})
	else
		_change_delimiters(ctx, cfg, motion_state, targets)
	end
end

return M
