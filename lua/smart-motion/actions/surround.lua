local pair_defs = require("smart-motion.utils.pair_defs")
local action_utils = require("smart-motion.actions.utils")
local consts = require("smart-motion.consts")
local highlight_mod = require("smart-motion.core.highlight")
local log = require("smart-motion.core.log")

-- Not the namespace of the labels, because those are cleared when the motion ends
local TAG_NS = vim.api.nvim_create_namespace("smart_motion_tag_sync")

---@type SmartMotionActionModuleEntry
local M = {}

--- Deletes delimiter characters from the buffer.
--- Removes close delimiter first to preserve positions.
--- When the user typed an opening char (e.g. ds( ), also strips inner padding.
--- @param ctx SmartMotionContext
--- @param motion_state SmartMotionMotionState
local function _delete_delimiters(ctx, motion_state)
	local target = motion_state.selected_jump_target
	local meta = target.metadata
	local bufnr = target.metadata.bufnr

	local open_pos = meta.open_pos
	local close_pos = meta.close_pos

	-- Check if the user typed the opening char (pad-aware deletion)
	local pair_info = motion_state.motion_key and pair_defs.get_pair(motion_state.motion_key)
	local strip_padding = pair_info and pair_info.pad

	-- Compute close delete range (optionally strip leading space)
	local close_start_row, close_start_col = close_pos.start.row, close_pos.start.col
	if strip_padding and close_start_col > 0 then
		local line = vim.api.nvim_buf_get_lines(bufnr, close_start_row, close_start_row + 1, false)[1]
		if line and line:sub(close_start_col, close_start_col) == " " then
			close_start_col = close_start_col - 1
		end
	end

	-- Compute open delete range (optionally strip trailing space)
	local open_end_row, open_end_col = open_pos["end"].row, open_pos["end"].col
	if strip_padding then
		local line = vim.api.nvim_buf_get_lines(bufnr, open_end_row, open_end_row + 1, false)[1]
		if line and line:sub(open_end_col + 1, open_end_col + 1) == " " then
			open_end_col = open_end_col + 1
		end
	end

	-- Delete close delimiter first (preserves open positions)
	vim.api.nvim_buf_set_text(
		bufnr,
		close_start_row,
		close_start_col,
		close_pos["end"].row,
		close_pos["end"].col,
		{ "" }
	)

	-- Delete open delimiter
	vim.api.nvim_buf_set_text(
		bufnr,
		open_pos.start.row,
		open_pos.start.col,
		open_end_row,
		open_end_col,
		{ "" }
	)

	-- For gzp
	pair_defs.last_removed = { open = meta.pair_open, close = meta.pair_close, pad = false }

	log.debug(string.format(
		"surround delete: removed '%s' at %d:%d and '%s' at %d:%d",
		meta.pair_open,
		open_pos.start.row,
		open_pos.start.col,
		meta.pair_close,
		close_pos.start.row,
		close_pos.start.col
	))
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
	vim.cmd("redraw")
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

--- Changes delimiter characters by prompting for a replacement.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
local function _change_delimiters(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local meta = target.metadata
	local bufnr = target.metadata.bufnr

	-- Clear hint labels before showing the selected delimiters
	highlight_mod.clear(ctx, cfg, motion_state)

	-- Highlight the selected delimiters so the user sees what they're changing
	local hl_ids = _highlight_delimiters(bufnr, meta.open_pos, meta.close_pos)

	-- Prompt for replacement character
	local new_pair = pair_defs.ask(motion_state)

	-- Clean up highlights regardless of outcome
	_clear_delimiter_highlights(bufnr, hl_ids)

	if not new_pair then
		return
	end

	local open_pos = meta.open_pos
	local close_pos = meta.close_pos

	-- Check if the source char (what the user typed for cs) is pad-aware
	local source_info = motion_state.motion_key and pair_defs.get_pair(motion_state.motion_key)
	local strip_padding = source_info and not source_info.special and source_info.pad

	-- New replacement text (opening char of replacement adds padding)
	local open_text, close_text = pair_defs.texts(new_pair)

	-- Compute close replace range (optionally strip leading space from old delimiter)
	local close_start_row, close_start_col = close_pos.start.row, close_pos.start.col
	if strip_padding and close_start_col > 0 then
		local line = vim.api.nvim_buf_get_lines(bufnr, close_start_row, close_start_row + 1, false)[1]
		if line and line:sub(close_start_col, close_start_col) == " " then
			close_start_col = close_start_col - 1
		end
	end

	-- Compute open replace range (optionally strip trailing space from old delimiter)
	local open_end_row, open_end_col = open_pos["end"].row, open_pos["end"].col
	if strip_padding then
		local line = vim.api.nvim_buf_get_lines(bufnr, open_end_row, open_end_row + 1, false)[1]
		if line and line:sub(open_end_col + 1, open_end_col + 1) == " " then
			open_end_col = open_end_col + 1
		end
	end

	-- Replace close delimiter first (preserves open positions)
	vim.api.nvim_buf_set_text(
		bufnr,
		close_start_row,
		close_start_col,
		close_pos["end"].row,
		close_pos["end"].col,
		{ close_text }
	)

	-- Replace open delimiter
	vim.api.nvim_buf_set_text(
		bufnr,
		open_pos.start.row,
		open_pos.start.col,
		open_end_row,
		open_end_col,
		{ open_text }
	)

	log.debug(string.format(
		"surround change: replaced '%s%s' with '%s%s'",
		meta.pair_open,
		meta.pair_close,
		new_pair.open,
		new_pair.close
	))
end

--- Go on in insert mode, where one undo takes back what was deleted and what is typed.
--- @param bufnr number
local function start_insert(bufnr)
	local augroup = vim.api.nvim_create_augroup("SmartMotionInsertUndo", { clear = true })
	-- Vim starts a new undo step for the first character, so join it from there
	vim.api.nvim_create_autocmd("InsertCharPre", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			pcall(vim.cmd, "undojoin")
		end,
	})
	vim.api.nvim_create_autocmd("InsertLeave", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			vim.api.nvim_del_augroup_by_id(augroup)
		end,
	})
	vim.cmd("startinsert")
end

--- Changes a function call name: deletes the name, keeps parens, enters insert mode.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
local function _change_function_name(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local meta = target.metadata
	local bufnr = target.metadata.bufnr
	local winid = target.metadata.winid or 0

	-- open_pos spans "funcname(" — we want to delete just "funcname" (not the paren)
	local open_pos = meta.open_pos
	local name_end_col = open_pos["end"].col - 1 -- exclude the "("

	-- Clear hint labels
	highlight_mod.clear(ctx, cfg, motion_state)

	-- Delete the function name (keep the paren)
	vim.api.nvim_buf_set_text(
		bufnr,
		open_pos.start.row,
		open_pos.start.col,
		open_pos.start.row,
		name_end_col,
		{ "" }
	)

	-- Position cursor at where the name was and enter insert mode
	vim.api.nvim_win_set_cursor(winid, { open_pos.start.row + 1, open_pos.start.col })
	start_insert(bufnr)

	log.debug("surround change function: removed name, entering insert mode")
end

--- Changes an HTML/XML tag name with live sync: as you type in the opening tag,
--- the closing tag mirrors it in real-time (multi-cursor style).
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionConfig
--- @param motion_state SmartMotionMotionState
local function _change_tag_name(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	local meta = target.metadata
	local bufnr = target.metadata.bufnr
	local winid = target.metadata.winid or 0
	local old_name = meta.tag_name

	local open_pos = meta.open_pos
	local close_pos = meta.close_pos

	-- Clear hint labels
	highlight_mod.clear(ctx, cfg, motion_state)

	local open_row = open_pos.start.row
	local open_name_start = open_pos.start.col + 1 -- after "<"
	local open_name_end = open_name_start + #old_name
	local close_row = close_pos.start.row

	-- Delete close tag name first (preserves open tag positions)
	local close_name_start = close_pos.start.col + 2 -- after "</"
	local close_name_end = close_name_start + #old_name
	vim.api.nvim_buf_set_text(bufnr, close_row, close_name_start, close_row, close_name_end, { "" })

	-- Delete open tag name
	vim.api.nvim_buf_set_text(bufnr, open_row, open_name_start, open_row, open_name_end, { "" })

	-- Marks keep both names, also when they are on the same line
	local function mark_name(row, col)
		local from = vim.api.nvim_buf_set_extmark(bufnr, TAG_NS, row, col, { right_gravity = false })
		local to = vim.api.nvim_buf_set_extmark(bufnr, TAG_NS, row, col, {
			virt_text = row ~= open_row and { { "|", "SmartMotionSelected" } } or nil,
			virt_text_pos = "inline",
		})
		return from, to
	end

	local function mark_pos(id)
		return unpack(vim.api.nvim_buf_get_extmark_by_id(bufnr, TAG_NS, id, {}))
	end

	-- Deleting the open name moved the close tag when it is on the same line
	close_name_start = close_name_start - (close_row == open_row and #old_name or 0)
	local open_from = mark_name(open_row, open_name_start)
	local close_from, close_to = mark_name(close_row, close_name_start)
	local highlight_id
	local synced = ""

	--- Copy the name in the open tag to the close tag.
	local function sync()
		local row, col = mark_pos(open_from)
		local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""
		local name = line:sub(col + 1):match("^([%w_%-%.%:]*)")
		if name == synced then
			return
		end

		local from_row, from_col = mark_pos(close_from)
		local to_row, to_col = mark_pos(close_to)
		pcall(vim.cmd, "undojoin")
		vim.api.nvim_buf_set_text(bufnr, from_row, from_col, to_row, to_col, { name })
		synced = name

		highlight_id = vim.api.nvim_buf_set_extmark(bufnr, TAG_NS, from_row, from_col, {
			id = highlight_id,
			end_col = from_col + #name,
			hl_group = "SmartMotionSelected",
		})
	end

	local augroup = vim.api.nvim_create_augroup("SmartMotionTagSync", { clear = true })
	vim.api.nvim_create_autocmd({ "TextChangedI", "TextChangedP" }, {
		group = augroup,
		buffer = bufnr,
		callback = sync,
	})
	vim.api.nvim_create_autocmd("InsertLeave", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			-- Vim skips TextChangedI for keys that come in fast
			sync()
			vim.api.nvim_del_augroup_by_id(augroup)
			vim.api.nvim_buf_clear_namespace(bufnr, TAG_NS, 0, -1)
			log.debug(string.format("surround change tag: '%s' → '%s'", old_name, synced))
		end,
	})

	-- Position cursor and enter insert mode
	vim.api.nvim_win_set_cursor(winid, { open_row + 1, open_name_start })
	start_insert(bufnr)
end

--- Multi-target delete: iterate targets in reverse, delete each pair.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param targets table[]
local function _multi_delete_delimiters(ctx, motion_state, targets)
	for _, target in ipairs(targets) do
		local saved = motion_state.selected_jump_target
		motion_state.selected_jump_target = target
		_delete_delimiters(ctx, motion_state)
		motion_state.selected_jump_target = saved
	end
	log.debug(string.format("surround multi-delete: removed %d pairs", #targets))
end

--- Multi-target change: prompt once, then change all pairs in reverse.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param targets table[]
local function _multi_change_delimiters(ctx, cfg, motion_state, targets)
	-- Clear hint labels
	highlight_mod.clear(ctx, cfg, motion_state)

	-- Prompt for replacement character (once)
	local new_pair = pair_defs.ask(motion_state)
	if not new_pair then
		return
	end

	local open_text, close_text = pair_defs.texts(new_pair)

	local source_info = motion_state.motion_key and pair_defs.get_pair(motion_state.motion_key)
	local strip_padding = source_info and not source_info.special and source_info.pad

	for _, target in ipairs(targets) do
		local meta = target.metadata
		local bufnr = meta.bufnr
		local open_pos = meta.open_pos
		local close_pos = meta.close_pos

		-- Compute close replace range
		local close_start_row, close_start_col = close_pos.start.row, close_pos.start.col
		if strip_padding and close_start_col > 0 then
			local line = vim.api.nvim_buf_get_lines(bufnr, close_start_row, close_start_row + 1, false)[1]
			if line and line:sub(close_start_col, close_start_col) == " " then
				close_start_col = close_start_col - 1
			end
		end

		-- Compute open replace range
		local open_end_row, open_end_col = open_pos["end"].row, open_pos["end"].col
		if strip_padding then
			local line = vim.api.nvim_buf_get_lines(bufnr, open_end_row, open_end_row + 1, false)[1]
			if line and line:sub(open_end_col + 1, open_end_col + 1) == " " then
				open_end_col = open_end_col + 1
			end
		end

		-- Replace close first
		vim.api.nvim_buf_set_text(
			bufnr,
			close_start_row, close_start_col,
			close_pos["end"].row, close_pos["end"].col,
			{ close_text }
		)
		-- Replace open
		vim.api.nvim_buf_set_text(
			bufnr,
			open_pos.start.row, open_pos.start.col,
			open_end_row, open_end_col,
			{ open_text }
		)
	end

	log.debug(string.format("surround multi-change: changed %d pairs to '%s%s'",
		#targets, new_pair.open, new_pair.close))
end

--- Dispatching action for surround operations.
--- Checks motion_state.motion.action_key to determine operation.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local action_key = motion_state.motion.action_key
	local meta = motion_state.selected_jump_target and motion_state.selected_jump_target.metadata

	-- Multi-target surround (from expansion-based multi-select)
	local targets = motion_state.selected_jump_targets
	if targets and #targets > 0 then
		-- Tag/function name changes are single-target only (too interactive)
		if action_key == "d" then
			_multi_delete_delimiters(ctx, motion_state, targets)
		elseif action_key == "c" then
			_multi_change_delimiters(ctx, cfg, motion_state, targets)
		else
			log.debug("surround multi: unsupported action_key '" .. tostring(action_key) .. "'")
		end
		return
	end

	-- Tag special handling
	if meta and meta.tag_name then
		if action_key == "c" then
			_change_tag_name(ctx, cfg, motion_state)
			return
		end
		-- dst falls through to normal _delete_delimiters (removes both tags)
	end

	-- Function call special handling
	if meta and meta.func_name then
		if action_key == "c" then
			_change_function_name(ctx, cfg, motion_state)
			return
		end
		-- dsf falls through to normal _delete_delimiters (removes name+parens)
	end

	if action_key == "d" then
		_delete_delimiters(ctx, motion_state)
	elseif action_key == "y" then
		_yank_delimiters(ctx, motion_state)
	elseif action_key == "c" then
		_change_delimiters(ctx, cfg, motion_state)
	else
		log.debug("surround: unsupported action_key '" .. tostring(action_key) .. "'")
	end
end

return M
