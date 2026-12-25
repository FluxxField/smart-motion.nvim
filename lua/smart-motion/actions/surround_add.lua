local pair_defs = require("smart-motion.utils.pair_defs")
local consts = require("smart-motion.consts")
local highlight = require("smart-motion.core.highlight")
local log = require("smart-motion.core.log")

---@type SmartMotionActionModuleEntry
local M = {}

--- Wrap a single target with open/close text.
---@param bufnr integer
---@param target table
---@param open_text string
---@param close_text string
local function _wrap_target(bufnr, target, open_text, close_text)
	local sr = target.start_pos.row
	local sc = target.start_pos.col
	local er = target.end_pos.row
	local ec = target.end_pos.col

	-- Insert close delimiter first (preserves start positions)
	vim.api.nvim_buf_set_text(bufnr, er, ec, er, ec, { close_text })

	vim.cmd("undojoin")

	-- Insert open delimiter
	vim.api.nvim_buf_set_text(bufnr, sr, sc, sr, sc, { open_text })
end

--- Surround add: after target is selected, prompt for delimiter and wrap.
--- Used by both `gza` (standalone) and `ys` (infer operator) flows.
--- Supports multi-target via motion_state.selected_jump_targets.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	if not target then
		log.debug("surround_add: no selected target")
		return
	end

	local bufnr = target.metadata.bufnr
	local sr = target.start_pos.row
	local sc = target.start_pos.col
	local er = target.end_pos.row
	local ec = target.end_pos.col

	-- Clear hint labels before showing the selected target
	highlight.clear(ctx, cfg, motion_state)

	-- Highlight the target so the user sees what will be wrapped
	local hl_id = vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, sr, sc, {
		end_row = er,
		end_col = ec,
		hl_group = "SmartMotionSelected",
	})
	vim.cmd("redraw")

	-- Prompt for delimiter character
	local ok, raw = pcall(vim.fn.getchar)

	-- Clean up highlight regardless of outcome
	vim.api.nvim_buf_del_extmark(bufnr, consts.ns_id, hl_id)

	if not ok then
		return
	end
	local char = type(raw) == "number" and vim.fn.nr2char(raw) or raw
	if char == "\027" then
		return
	end -- ESC cancels

	local pair = pair_defs.get_pair(char)
	if not pair then
		log.debug("surround_add: invalid pair character '" .. char .. "'")
		return
	end

	-- Special pairs (tag, function) need a name prompt
	if pair.special then
		local name = vim.fn.input(pair.prompt)
		pair = pair_defs.build_special_pair(pair.special, name)
		if not pair then
			return
		end
	end

	local open_text = pair.pad and (pair.open .. " ") or pair.open
	local close_text = pair.pad and (" " .. pair.close) or pair.close

	-- Multi-target: wrap all targets in reverse order (single undo block)
	local targets = motion_state.selected_jump_targets
	if targets and #targets > 0 then
		pcall(vim.cmd, "undojoin")
		for i, t in ipairs(targets) do
			if i > 1 then
				vim.cmd("undojoin")
			end
			local t_bufnr = (t.metadata and t.metadata.bufnr) or bufnr
			_wrap_target(t_bufnr, t, open_text, close_text)
		end
		log.debug(string.format("surround_add: wrapped %d targets with '%s%s'", #targets, open_text, close_text))
		return
	end

	-- Single target
	pcall(vim.cmd, "undojoin")
	_wrap_target(bufnr, target, open_text, close_text)

	log.debug(string.format("surround_add: wrapped with '%s%s'", open_text, close_text))
end

return M
