local log = require("smart-motion.core.log")

---@class SmartMotion.extractors.Pairs: SmartMotionStepModule
local M = {}

---@param bufnr integer
---@param row integer
---@return string
local function get_line(bufnr, row)
	return vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1]
end

--- What is in a pair, as Vim sees it: not the line break after the opening delimiter, and not the one before
--- the closing delimiter with its indent. When both are there, the inside is whole lines.
---@param ctx SmartMotionContext
---@param data table
---@return SmartMotionPosition start_pos
---@return SmartMotionPosition end_pos
---@return "lines"|"pairs" type
local function inside(ctx, data)
	local first, last = data.open_pos["end"], data.close_pos.start
	-- Vim leaves out nothing for tags
	if first.row == last.row or data.tag_name then
		return first, last, "pairs"
	end

	local bufnr = ctx.bufnr
	local opens_line_end = first.col == #get_line(bufnr, first.row)
	local closes_on_own_line = get_line(bufnr, last.row):sub(1, last.col):find("^%s*$") ~= nil
	if opens_line_end then
		first = { row = first.row + 1, col = 0 }
	end
	if closes_on_own_line and opens_line_end and first.row == last.row then
		return first, first, "pairs"
	end
	if closes_on_own_line then
		last = { row = last.row - 1, col = #get_line(bufnr, last.row - 1) }
	end
	return first, last, opens_line_end and closes_on_own_line and "lines" or "pairs"
end

--- Transforms pair data into SmartMotionTargets based on pair_scope and is_surround.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
--- @param data table Pair data from the pairs collector
--- @return table|nil SmartMotionTarget object
function M.run(ctx, cfg, motion_state, data)
	local start_pos, end_pos, target_type = data.open_pos.start, data.close_pos["end"], "pairs"
	local text = data.full_text
	if not motion_state.is_surround and (motion_state.pair_scope or "inside") == "inside" then
		start_pos, end_pos, target_type = inside(ctx, data)
		text = data.content_text
	end

	return {
		text = text,
		start_pos = { row = start_pos.row, col = start_pos.col },
		end_pos = { row = end_pos.row, col = end_pos.col },
		type = target_type,
		metadata = {
			open_pos = data.open_pos,
			close_pos = data.close_pos,
			pair_open = data.pair_open,
			pair_close = data.pair_close,
			is_surround = motion_state.is_surround or nil,
			-- Extra fields from collectors
			func_name = data.func_name,
			tag_name = data.tag_name,
		},
	}
end

M.metadata = {
	label = "Pairs Extractor",
	description = "Transforms pair data into targets based on scope (inside/around/surround)",
}

return M
