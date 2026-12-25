--- Set mark at target location
--- Standalone action that shows labels on word targets, lets user pick one,
--- then prompts for a mark name (a-z for local, A-Z for global).

local context = require("smart-motion.core.context")
local state = require("smart-motion.core.state")
local highlight = require("smart-motion.core.highlight")
local hints = require("smart-motion.visualizers.hints")
local selection = require("smart-motion.core.selection")
local log = require("smart-motion.core.log")

local M = {}

--- Run the set mark action
function M.run()
	local cfg = require("smart-motion.config").validated
	if not cfg then
		return
	end

	local ctx = context.get()
	local targets = require("smart-motion.actions.visual_select")._collect_word_targets(ctx)
	if #targets == 0 then
		log.debug("set_mark: no targets found")
		return
	end

	local motion_state = state.create_motion_state({ multi_window = true })
	motion_state.jump_targets = targets
	state.finalize_motion_state(ctx, cfg, motion_state)

	hints.run(ctx, cfg, motion_state)
	selection.wait_for_hint_selection(ctx, cfg, motion_state)

	highlight.clear(ctx, cfg, motion_state)
	vim.cmd("redraw")

	local target = motion_state.selected_jump_target
	if not target then
		return
	end

	-- Prompt for mark name
	vim.api.nvim_echo({ { "Mark name (a-z local, A-Z global): ", "Question" } }, false, {})
	local char = require("smart-motion.core.input").read() or ""

	-- Validate mark name
	if not char:match("^[a-zA-Z]$") then
		vim.api.nvim_echo({ { "Invalid mark name: " .. char, "ErrorMsg" } }, false, {})
		return
	end

	-- Set the mark at target location
	local mark_bufnr = target.metadata.bufnr
	local lnum = target.start_pos.row + 1
	local col = target.start_pos.col

	-- Switch to target buffer/window if needed
	local target_winid = target.metadata.winid
	local current_winid = vim.api.nvim_get_current_win()

	if target_winid and target_winid ~= current_winid then
		vim.api.nvim_set_current_win(target_winid)
	end

	-- Save cursor, set mark, restore cursor
	local saved_cursor = vim.api.nvim_win_get_cursor(0)
	vim.api.nvim_win_set_cursor(0, { lnum, col })
	vim.cmd("normal! m" .. char)
	vim.api.nvim_win_set_cursor(0, saved_cursor)

	-- Switch back to original window
	if target_winid and target_winid ~= current_winid then
		vim.api.nvim_set_current_win(current_winid)
	end

	vim.api.nvim_echo({ { "Mark '" .. char .. "' set at line " .. lnum, "Normal" } }, false, {})
end

return M
