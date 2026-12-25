--- `gS`: select the smallest syntax node at the cursor, then grow it like every other selection.
local M = {}

function M.run()
	local cfg = require("smart-motion.config").validated
	if not cfg then
		return
	end
	if vim.fn.mode():match("[vV\22]") then
		vim.cmd("normal! \27")
	end

	local visual_select = require("smart-motion.actions.visual_select")
	local ctx = require("smart-motion.core.context").get()
	local at_cursor = { row = ctx.cursor_line, col = ctx.cursor_col }
	local node = require("smart-motion.utils.syntax").enclosing(ctx.bufnr, at_cursor, at_cursor)
	if not node then
		vim.notify("SmartMotion: no treesitter syntax at the cursor", vim.log.levels.WARN)
		return
	end

	local state = require("smart-motion.core.state")
	local motion_state = state.create_motion_state({ expansion_enabled = true })
	-- The words are for the labels, and for + and -
	motion_state.jump_targets = visual_select._collect_word_targets(ctx)
	state.finalize_motion_state(ctx, cfg, motion_state)
	motion_state.selected_jump_target = {
		start_pos = node.start_pos,
		end_pos = node.end_pos,
		type = "treesitter",
		metadata = { bufnr = ctx.bufnr, winid = ctx.winid },
	}

	visual_select.grow(ctx, cfg, motion_state)
end

return M
