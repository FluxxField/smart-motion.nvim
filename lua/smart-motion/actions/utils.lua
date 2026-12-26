local edit = require("smart-motion.utils.edit")
local registers = require("smart-motion.utils.registers")

local CURSOR_NS = vim.api.nvim_create_namespace("smart_motion_cursor")

local M = {}

--- Merges multiple action modules into one
--- @param actions SmartMotionActionModuleEntry[]
--- @return SmartMotionActionModuleEntry
function M.merge(actions)
	local function any(field)
		return vim.iter(actions):any(function(action)
			return action[field] == true
		end)
	end
	local changes_text, restores_cursor = any("changes_text"), any("restores_cursor")

	return function(ctx, cfg, motion_state)
		-- Before anything else, so that the cursor and the registers stay as they are too
		if changes_text and not edit.is_allowed(motion_state.selected_jump_target.metadata.bufnr) then
			return
		end

		local function run()
			for _, action in ipairs(actions) do
				action.run(ctx, cfg, motion_state)
			end
		end
		if restores_cursor then
			M.with_cursor_mark(ctx, run)
		else
			run()
		end
	end
end

--- Where the cursor was, in text that can have moved since. Only while the function of with_cursor_mark runs.
--- @type integer?
local cursor_mark = nil

--- @param ctx SmartMotionContext
--- @param run fun()
function M.with_cursor_mark(ctx, run)
	cursor_mark = vim.api.nvim_buf_set_extmark(ctx.bufnr, CURSOR_NS, ctx.cursor_line, ctx.cursor_col, { strict = false })
	local ok, err = pcall(run)
	vim.api.nvim_buf_del_extmark(ctx.bufnr, CURSOR_NS, cursor_mark)
	cursor_mark = nil
	if not ok then
		error(err, 0)
	end
end

--- Put the cursor back where it was before the action.
--- @param ctx SmartMotionContext
function M.restore_cursor(ctx)
	local row, col = ctx.cursor_line, ctx.cursor_col
	if cursor_mark then
		row, col = unpack(vim.api.nvim_buf_get_extmark_by_id(ctx.bufnr, CURSOR_NS, cursor_mark, {}))
	end
	vim.api.nvim_set_current_win(ctx.winid)
	vim.api.nvim_win_set_cursor(ctx.winid, { math.min(row + 1, vim.api.nvim_buf_line_count(ctx.bufnr)), col })
end

--- Resolves what an action covers, using the motion's range module.
--- @param ctx SmartMotionContext
--- @param motion_state SmartMotionMotionState
--- @return integer start_row, integer start_col, integer end_row, integer end_col, boolean linewise
function M.resolve_range(ctx, motion_state)
	local range = require("smart-motion.ranges").resolve(ctx, motion_state)
	return range.start_pos.row, range.start_pos.col, range.end_pos.row, range.end_pos.col, range.linewise
end

--- Sets register with proper clipboard sync, marks, and TextYankPost firing.
--- This ensures native-like behavior for yank/delete/change operations.
--- @param bufnr integer Buffer number
--- @param start_row integer 0-indexed start row
--- @param start_col integer 0-indexed start column
--- @param end_row integer 0-indexed end row
--- @param end_col integer 0-indexed end column
--- @param text string The text to put in the register
--- @param regtype string Register type: "l" for linewise, "c" for characterwise
--- @param operator string The operator: "y", "d", or "c"
--- @param register? string The register the user typed, see ctx.register
function M.set_register(bufnr, start_row, start_col, end_row, end_col, text, regtype, operator, register)
	-- As a list, because setreg takes a newline at the end of linewise text as the end of the
	-- last line, which would lose a blank line there
	local contents = vim.split(text, "\n")

	registers.store(contents, regtype, operator, register)

	-- Set change marks (needed for vim.hl.on_yank to know the region)
	-- Note: nvim_buf_set_mark only works for a-z/A-Z marks, not special marks like '[ and ']
	-- Must use setpos() for these special marks
	vim.fn.setpos("'[", { bufnr, start_row + 1, start_col + 1, 0 })
	vim.fn.setpos("']", { bufnr, end_row + 1, end_col, 0 })

	-- Convert regtype for v:event (setreg uses "l"/"c", v:event uses "V"/"v")
	local event_regtype = regtype == "l" and "V" or "v"

	-- Fire TextYankPost for user autocmds that don't rely on vim.v.event
	-- Note: nvim_exec_autocmds does NOT populate vim.v.event, so autocmds
	-- that call vim.hl.on_yank() won't work. We call it directly below.
	vim.api.nvim_exec_autocmds("TextYankPost", {
		pattern = "*",
		data = {
			operator = operator,
			regtype = event_regtype,
			regcontents = contents,
			regname = register or "",
		},
	})

	-- Highlight the yanked region directly
	-- Note: vim.highlight.on_yank() checks vim.v.event internally and returns early
	-- if it's empty, so we must create the highlight ourselves using the marks
	if operator == "y" then
		local ns = vim.api.nvim_create_namespace("smart_motion_yank")
		local pos1 = vim.fn.getpos("'[")
		local pos2 = vim.fn.getpos("']")
		-- getpos returns [bufnum, lnum, col, off] with 1-indexed line and col
		local start_line = pos1[2] - 1
		local start_col = pos1[3] - 1
		local end_line = pos2[2] - 1
		local end_col = pos2[3] -- exclusive end, so no -1

		-- Handle linewise vs characterwise
		if regtype == "l" then
			-- Linewise: highlight full lines
			for line = start_line, end_line do
				vim.api.nvim_buf_add_highlight(bufnr, ns, "IncSearch", line, 0, -1)
			end
		else
			-- Characterwise
			if start_line == end_line then
				vim.api.nvim_buf_add_highlight(bufnr, ns, "IncSearch", start_line, start_col, end_col)
			else
				-- Multi-line characterwise
				vim.api.nvim_buf_add_highlight(bufnr, ns, "IncSearch", start_line, start_col, -1)
				for line = start_line + 1, end_line - 1 do
					vim.api.nvim_buf_add_highlight(bufnr, ns, "IncSearch", line, 0, -1)
				end
				vim.api.nvim_buf_add_highlight(bufnr, ns, "IncSearch", end_line, 0, end_col)
			end
		end

		-- Clear after timeout
		local config = require("smart-motion.config")
		local duration = config.validated and config.validated.yank_highlight_duration or 150
		vim.defer_fn(function()
			if vim.api.nvim_buf_is_valid(bufnr) then
				vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
			end
		end, duration)
	end
end

return M
