--- Multi-action dispatcher: executes actions across multiple selected targets.
--- Routes motion_state.selected_jump_targets to appropriate handling based on action type.
local consts = require("smart-motion.consts")
local log = require("smart-motion.core.log")

local M = {}

-- Action categories for dispatch
local SINGLE_TARGET_ACTIONS = {
	jump = true,
	jump_centered = true,
	textobject_select = true,
}

-- Change actions that support live-mirroring (type once, replicate everywhere)
local LIVE_MIRROR_CHANGE_ACTIONS = {
	change = true,
	change_jump = true,
}

-- All change actions (live-mirror falls back to simple for change_line or cross-buffer)
local CHANGE_ACTIONS = {
	change = true,
	change_jump = true,
	change_line = true,
}

local YANK_ACTIONS = {
	yank = true,
	yank_jump = true,
	yank_line = true,
}

-- Actions that handle multi-target internally (prompt once, iterate in reverse).
-- multi_action calls them once — they check selected_jump_targets themselves.
local SELF_MANAGED_ACTIONS = {
	surround = true,
	surround_add = true,
	surround_paste = true,
}

--- Sort targets in forward document order (top-left first).
---@param targets table[]
---@return table[]
local function sort_forward(targets)
	local sorted = {}
	for i, t in ipairs(targets) do
		sorted[i] = t
	end
	table.sort(sorted, function(a, b)
		if a.start_pos.row ~= b.start_pos.row then
			return a.start_pos.row < b.start_pos.row
		end
		return a.start_pos.col < b.start_pos.col
	end)
	return sorted
end

--- Live-mirror multi-cursor change: delete all targets, enter insert at the first,
--- and mirror every keystroke to the other positions in real-time.
--- Uses extmarks with gravity to track positions as the buffer changes.
---@param forward table[] Targets sorted in forward doc order
---@param reverse table[] Targets sorted in reverse doc order (for safe deletion)
---@param bufnr integer Buffer number (all targets must be in same buffer)
local function _live_mirror_change(forward, reverse, bufnr)
	local ns = vim.api.nvim_create_namespace("smart_motion_multi_change")
	local action_utils = require("smart-motion.actions.utils")

	-- Collect all texts for register before any deletions
	local texts = {}
	for _, target in ipairs(forward) do
		local sr, sc = target.start_pos.row, target.start_pos.col
		local er, ec = target.end_pos.row, target.end_pos.col
		local lines = vim.api.nvim_buf_get_text(bufnr, sr, sc, er, ec, {})
		table.insert(texts, table.concat(lines, "\n"))
	end
	local text = table.concat(texts, "\n")
	local first = forward[1]
	action_utils.set_register(
		bufnr,
		first.start_pos.row, first.start_pos.col,
		first.end_pos.row, first.end_pos.col,
		text, "c", "c"
	)

	-- Place extmark pairs at each target position BEFORE any deletions.
	-- start_mark (right_gravity=false): stays at insertion point
	-- end_mark (right_gravity=true): tracks end of inserted text
	local marks = {}
	for _, target in ipairs(forward) do
		local sr, sc = target.start_pos.row, target.start_pos.col
		local er, ec = target.end_pos.row, target.end_pos.col
		local start_id = vim.api.nvim_buf_set_extmark(bufnr, ns, sr, sc, {
			right_gravity = false,
		})
		local end_id = vim.api.nvim_buf_set_extmark(bufnr, ns, er, ec, {
			right_gravity = true,
		})
		table.insert(marks, { start_id = start_id, end_id = end_id })
	end

	-- Delete all targets in reverse order (extmarks adjust automatically)
	pcall(vim.cmd, "undojoin")
	for i, target in ipairs(reverse) do
		if i > 1 then
			vim.cmd("undojoin")
		end
		local sr, sc = target.start_pos.row, target.start_pos.col
		local er, ec = target.end_pos.row, target.end_pos.col
		vim.api.nvim_buf_set_text(bufnr, sr, sc, er, ec, { "" })
	end

	-- After deletion: all mark pairs are collapsed (start == end at each position).
	-- marks[1] = primary (where user types), marks[2..n] = mirrors (replicated).
	local primary = marks[1]
	local mirrors = {}
	for i = 2, #marks do
		table.insert(mirrors, marks[i])
	end

	-- Track what we've synced so mirrors don't re-trigger
	local last_synced = ""

	-- Highlight extmark IDs for mirrors (updated on each sync)
	local mirror_hl_ids = {}

	-- Position cursor at primary
	local p_start = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, primary.start_id, {})
	local winid = first.metadata.winid or 0
	vim.api.nvim_win_set_cursor(winid, { p_start[1] + 1, p_start[2] })

	-- Set up live sync: mirror every keystroke to all other positions
	local augroup = vim.api.nvim_create_augroup("SmartMotionMultiChange", { clear = true })

	vim.api.nvim_create_autocmd({ "TextChangedI", "TextChangedP" }, {
		group = augroup,
		buffer = bufnr,
		callback = function()
			-- Read primary text (between start and end marks)
			local ps = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, primary.start_id, {})
			local pe = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, primary.end_id, {})

			local ok, new_lines = pcall(
				vim.api.nvim_buf_get_text,
				bufnr, ps[1], ps[2], pe[1], pe[2], {}
			)
			if not ok then
				return
			end
			local new_text = table.concat(new_lines, "\n")

			if new_text == last_synced then
				return
			end

			-- Update last_synced BEFORE writing mirrors to prevent re-entry
			last_synced = new_text

			-- Clear old mirror highlights
			for _, hl_id in ipairs(mirror_hl_ids) do
				pcall(vim.api.nvim_buf_del_extmark, bufnr, ns, hl_id)
			end
			mirror_hl_ids = {}

			-- Update mirrors in reverse order (preserve earlier positions)
			for i = #mirrors, 1, -1 do
				local mirror = mirrors[i]
				local ms = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, mirror.start_id, {})
				local me = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, mirror.end_id, {})

				pcall(vim.cmd, "undojoin")
				pcall(
					vim.api.nvim_buf_set_text,
					bufnr, ms[1], ms[2], me[1], me[2], new_lines
				)
			end

			-- Add highlights on mirror positions
			for _, mirror in ipairs(mirrors) do
				local ms = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, mirror.start_id, {})
				local me = vim.api.nvim_buf_get_extmark_by_id(bufnr, ns, mirror.end_id, {})
				local hl_id = vim.api.nvim_buf_set_extmark(bufnr, ns, ms[1], ms[2], {
					end_row = me[1],
					end_col = me[2],
					hl_group = "SmartMotionSelected",
				})
				table.insert(mirror_hl_ids, hl_id)
			end
		end,
	})

	-- Clean up on InsertLeave
	vim.api.nvim_create_autocmd("InsertLeave", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			vim.api.nvim_del_augroup_by_id(augroup)
			vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
			log.debug(string.format(
				"multi_action live-mirror change: synced '%s' to %d mirrors",
				last_synced, #mirrors
			))
		end,
	})

	vim.cmd("startinsert")
	log.debug(string.format("multi_action live-mirror change: %d targets, entering insert", #forward))
end

--- Simple multi-change fallback: delete all targets, enter insert at first position.
--- Used for change_line or cross-buffer targets where live mirroring isn't possible.
---@param forward table[] Targets sorted in forward doc order
---@param reverse table[] Targets sorted in reverse doc order
local function _simple_change(forward, reverse)
	local first_target = forward[1]
	local action_utils = require("smart-motion.actions.utils")

	-- Collect all texts for register
	local texts = {}
	for _, target in ipairs(forward) do
		local bufnr = target.metadata.bufnr
		local sr, sc = target.start_pos.row, target.start_pos.col
		local er, ec = target.end_pos.row, target.end_pos.col
		local lines = vim.api.nvim_buf_get_text(bufnr, sr, sc, er, ec, {})
		table.insert(texts, table.concat(lines, "\n"))
	end
	local text = table.concat(texts, "\n")
	action_utils.set_register(
		first_target.metadata.bufnr,
		first_target.start_pos.row, first_target.start_pos.col,
		first_target.end_pos.row, first_target.end_pos.col,
		text, "c", "c"
	)

	-- Delete in reverse order
	pcall(vim.cmd, "undojoin")
	for i, target in ipairs(reverse) do
		if i > 1 then
			vim.cmd("undojoin")
		end
		local bufnr = target.metadata.bufnr
		local sr, sc = target.start_pos.row, target.start_pos.col
		local er, ec = target.end_pos.row, target.end_pos.col
		vim.api.nvim_buf_set_text(bufnr, sr, sc, er, ec, { "" })
	end

	-- Position cursor at first target and enter insert mode
	local winid = first_target.metadata.winid or 0
	vim.api.nvim_win_set_cursor(winid, {
		first_target.start_pos.row + 1,
		first_target.start_pos.col,
	})
	vim.cmd("startinsert")

	log.debug(string.format("multi_action simple change: deleted %d targets, insert at first", #reverse))
end

--- Run multi-target action dispatch.
--- Expects motion_state.selected_jump_targets to be set (reverse-sorted).
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param action_module table The action module with a .run function
function M.run(ctx, cfg, motion_state, action_module)
	local targets = motion_state.selected_jump_targets
	if not targets or #targets == 0 then
		return
	end

	local action_name = motion_state.resolved_action_name or ""

	-- Single-target actions: use first in document order
	if SINGLE_TARGET_ACTIONS[action_name] then
		local forward = sort_forward(targets)
		motion_state.selected_jump_target = forward[1]
		if action_module and action_module.run then
			action_module.run(ctx, cfg, motion_state)
		end
		return
	end

	-- Yank actions: collect all texts forward, set register once
	if YANK_ACTIONS[action_name] then
		local forward = sort_forward(targets)
		local action_utils = require("smart-motion.actions.utils")
		local texts = {}

		for _, target in ipairs(forward) do
			local bufnr = target.metadata.bufnr
			local sr, sc = target.start_pos.row, target.start_pos.col
			local er, ec = target.end_pos.row, target.end_pos.col

			local lines
			if target.type == "lines" then
				lines = vim.api.nvim_buf_get_lines(bufnr, sr, er + 1, false)
			else
				lines = vim.api.nvim_buf_get_text(bufnr, sr, sc, er, ec, {})
			end
			table.insert(texts, table.concat(lines, "\n"))
		end

		local text = table.concat(texts, "\n")
		local first = forward[1]
		local last = forward[#forward]
		local regtype = (first.type == "lines") and "l" or "c"
		action_utils.set_register(
			first.metadata.bufnr,
			first.start_pos.row, first.start_pos.col,
			last.end_pos.row, last.end_pos.col,
			text, regtype, "y"
		)

		log.debug(string.format("multi_action yank: collected %d targets", #forward))
		return
	end

	-- Actions that handle multi-target internally (prompt once, iterate themselves).
-- Call them once — they check selected_jump_targets and loop in reverse.
	if SELF_MANAGED_ACTIONS[action_name] then
		if action_module and action_module.run then
			action_module.run(ctx, cfg, motion_state)
		end
		return
	end

	-- Change actions: live-mirror where possible, simple fallback otherwise
	if CHANGE_ACTIONS[action_name] then
		local forward = sort_forward(targets)

		-- Check if live mirroring is possible:
		-- 1. Action type supports it (not change_line)
		-- 2. All targets in same buffer
		if LIVE_MIRROR_CHANGE_ACTIONS[action_name] and #forward > 1 then
			local bufnr = forward[1].metadata.bufnr
			local all_same_buf = true
			for _, t in ipairs(forward) do
				if (t.metadata and t.metadata.bufnr) ~= bufnr then
					all_same_buf = false
					break
				end
			end

			if all_same_buf then
				_live_mirror_change(forward, targets, bufnr)
				return
			end
		end

		-- Fallback: simple delete-all + insert
		_simple_change(forward, targets)
		return
	end

	-- Default: iterate in reverse, run action per target (delete, paste, surround, etc.)
	pcall(vim.cmd, "undojoin")
	for i, target in ipairs(targets) do
		if i > 1 then
			vim.cmd("undojoin")
		end
		motion_state.selected_jump_target = target
		if action_module and action_module.run then
			action_module.run(ctx, cfg, motion_state)
		end
	end

	log.debug(string.format("multi_action default: ran action on %d targets in reverse", #targets))
end

return M
