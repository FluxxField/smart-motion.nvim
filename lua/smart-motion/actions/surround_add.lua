local edit = require("smart-motion.utils.edit")
local pair_defs = require("smart-motion.utils.pair_defs")
local consts = require("smart-motion.consts")
local highlight = require("smart-motion.core.highlight")
local log = require("smart-motion.core.log")

local OPERATORFUNC = "v:lua.require'smart-motion.actions.surround_add'.operatorfunc"
local SELECT_LINES = "<Cmd>lua require('smart-motion.actions.surround_add').select_lines()<CR>"

---@type SmartMotionActionModuleEntry
local M = {}

---@class SmartMotionSurroundRange
---@field start_pos { row: integer, col: integer }
---@field end_pos { row: integer, col: integer } Exclusive, or anywhere on the last line when linewise
---@field linewise? boolean

--- The text between two marks.
---@param bufnr integer
---@param start_mark string
---@param end_mark string
---@param linewise boolean
---@return SmartMotionSurroundRange
function M.range_between_marks(bufnr, start_mark, end_mark, linewise)
	local first = vim.api.nvim_buf_get_mark(bufnr, start_mark)
	local last = vim.api.nvim_buf_get_mark(bufnr, end_mark)

	-- The end mark is on the first byte of the last character, or past the end of the line after `$`
	local line = vim.api.nvim_buf_get_lines(bufnr, last[1] - 1, last[1], false)[1]
	local end_col = #line
	local is_visual = end_mark == ">"
	if is_visual and vim.o.selection == "exclusive" and not vim.deep_equal(first, last) then
		end_col = math.min(last[2], #line)
	elseif last[2] < #line then
		end_col = last[2] + 1 + vim.str_utf_end(line, last[2] + 1)
	end

	return {
		start_pos = { row = first[1] - 1, col = first[2] },
		end_pos = { row = last[1] - 1, col = end_col },
		linewise = linewise,
	}
end

--- Whole lines get the pair on lines of its own, and one more indent inside brackets and tags.
---@param bufnr integer
---@param range SmartMotionSurroundRange
---@param pair { open: string, close: string }
local function wrap_lines(bufnr, range, pair)
	local first, last = range.start_pos.row, range.end_pos.row
	local lines = vim.api.nvim_buf_get_lines(bufnr, first, last + 1, false)
	local indent = lines[1]:match("^%s*")

	if pair.open ~= pair.close then
		local step = vim.bo[bufnr].expandtab and (" "):rep(vim.fn.shiftwidth()) or "\t"
		lines = vim.tbl_map(function(line)
			return line == "" and line or step .. line
		end, lines)
	end

	table.insert(lines, 1, indent .. pair.open)
	table.insert(lines, indent .. pair.close)
	vim.api.nvim_buf_set_lines(bufnr, first, last + 1, false, lines)
end

--- Put a pair around a range.
---@param bufnr integer
---@param range SmartMotionSurroundRange
---@param pair { open: string, close: string, pad: boolean }
function M.wrap(bufnr, range, pair)
	if range.linewise then
		wrap_lines(bufnr, range, pair)
		return
	end

	local open_text, close_text = pair_defs.texts(pair)
	local start_pos, end_pos = range.start_pos, range.end_pos

	-- The end first, because the start moves it
	vim.api.nvim_buf_set_text(bufnr, end_pos.row, end_pos.col, end_pos.row, end_pos.col, { close_text })
	vim.api.nvim_buf_set_text(bufnr, start_pos.row, start_pos.col, start_pos.row, start_pos.col, { open_text })
end

--- Show what will be wrapped while the user picks the pair.
---@param bufnr integer
---@param ranges SmartMotionSurroundRange[]
---@param motion_state? SmartMotionMotionState
---@return { open: string, close: string, pad: boolean }|nil
function M.ask(bufnr, ranges, motion_state)
	local ids = vim.tbl_map(function(range)
		return vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, range.start_pos.row, range.start_pos.col, {
			end_row = range.end_pos.row,
			end_col = range.end_pos.col,
			hl_group = "SmartMotionSelected",
		})
	end, ranges)
	vim.cmd("redraw")

	local pair = pair_defs.ask(motion_state)
	for _, id in ipairs(ids) do
		vim.api.nvim_buf_del_extmark(bufnr, consts.ns_id, id)
	end
	return pair
end

--- Put a pair around every selected target. A target of whole lines gets it on lines of its own.
---@param motion_state SmartMotionMotionState
---@param pair { open: string, close: string, pad: boolean }
function M.wrap_targets(motion_state, pair)
	-- Several targets are in reverse order, so wrapping one does not move the next
	local selected = motion_state.selected_jump_targets
	for _, each in ipairs(selected and #selected > 0 and selected or { motion_state.selected_jump_target }) do
		if not edit.is_allowed(each.metadata.bufnr) then
			return
		end
		local range = { start_pos = each.start_pos, end_pos = each.end_pos, linewise = each.type == "lines" }
		M.wrap(each.metadata.bufnr, range, pair)
	end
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

	-- Clear hint labels before showing the selected target
	highlight.clear(ctx, cfg, motion_state)

	if not edit.is_allowed(target.metadata.bufnr) then
		return
	end

	local pair = M.ask(target.metadata.bufnr, { target }, motion_state)
	if pair then
		M.wrap_targets(motion_state, pair)
	end
end

--- What `.` repeats after ys with one of Vim's motions
---@type { pair?: table, line_count?: integer, is_repeating: boolean }
local operation = { is_repeating = true }

--- Get ready for `g@`, with a motion that SmartMotion does not have or with whole lines.
---@param line_count? integer For yss
---@return string? keys The motion for these lines
function M.start_operator(line_count)
	vim.go.operatorfunc = OPERATORFUNC
	operation = { line_count = line_count, is_repeating = false }

	if line_count then
		return vim.api.nvim_replace_termcodes(SELECT_LINES, true, false, true)
	end
end

--- The motion of yss: the lines without the indent of the first one.
function M.select_lines()
	vim.cmd("normal! ^v" .. operation.line_count .. "g_")
end

--- Called by Vim after `ys` and a motion, and again for every `.`
---@param motion_type "line"|"char"|"block"
function M.operatorfunc(motion_type)
	local bufnr = vim.api.nvim_get_current_buf()
	if not edit.is_allowed(bufnr) then
		return
	end
	local range = M.range_between_marks(bufnr, "[", "]", motion_type == "line")

	if not operation.is_repeating then
		operation.is_repeating = true
		operation.pair = M.ask(bufnr, { range })
	end
	if operation.pair then
		M.wrap(bufnr, range, operation.pair)
	end
end

return M
