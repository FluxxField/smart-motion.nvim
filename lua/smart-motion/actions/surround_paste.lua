local log = require("smart-motion.core.log")

---@type SmartMotionActionModuleEntry
local M = {}

--- Wrap a single target with open/close chars.
---@param bufnr integer
---@param target table
---@param open_char string
---@param close_char string
local function _wrap_target(bufnr, target, open_char, close_char)
	local sr = target.start_pos.row
	local sc = target.start_pos.col
	local er = target.end_pos.row
	local ec = target.end_pos.col

	-- Insert close delimiter first (preserves start positions)
	vim.api.nvim_buf_set_text(bufnr, er, ec, er, ec, { close_char })

	vim.cmd("undojoin")

	-- Insert open delimiter
	vim.api.nvim_buf_set_text(bufnr, sr, sc, sr, sc, { open_char })
end

--- Standalone surround paste: wrap target with previously yanked pair.
--- Reads pair from vim.g.smart_motion_surround_pair (set by ysi( etc.).
--- Mapped to `gzp` in normal mode. Supports multi-target.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local target = motion_state.selected_jump_target
	if not target then
		log.debug("surround_paste: no selected target")
		return
	end

	local stored = vim.g.smart_motion_surround_pair
	if not stored or #stored < 2 then
		log.debug("surround_paste: no stored surround pair (use ysi( first)")
		return
	end

	local bufnr = target.metadata.bufnr

	-- Extract open and close from stored pair string
	local open_char = stored:sub(1, 1)
	local close_char = stored:sub(2, 2)

	-- Multi-target: wrap all in reverse order (single undo block)
	local targets = motion_state.selected_jump_targets
	if targets and #targets > 0 then
		pcall(vim.cmd, "undojoin")
		for i, t in ipairs(targets) do
			if i > 1 then
				vim.cmd("undojoin")
			end
			local t_bufnr = (t.metadata and t.metadata.bufnr) or bufnr
			_wrap_target(t_bufnr, t, open_char, close_char)
		end
		log.debug(string.format("surround_paste: wrapped %d targets with '%s%s'", #targets, open_char, close_char))
		return
	end

	-- Single target
	pcall(vim.cmd, "undojoin")
	_wrap_target(bufnr, target, open_char, close_char)

	log.debug(string.format("surround_paste: wrapped with '%s%s'", open_char, close_char))
end

return M
