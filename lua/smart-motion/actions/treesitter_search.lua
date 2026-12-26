--- Treesitter Search: search for text, select the surrounding treesitter node.
--- In operator-pending mode, the operator applies to the full node range.
--- In visual mode, selects the node. In normal mode, enters visual mode with node selected.
local consts = require("smart-motion.consts")
local input = require("smart-motion.core.input")
local matches = require("smart-motion.utils.matches")
local operator_pending = require("smart-motion.core.operator_pending")
local visual = require("smart-motion.utils.visual")

local M = {}

--- Gets the smallest named treesitter node containing a position.
---@param bufnr integer
---@param row integer 0-indexed
---@param col integer 0-indexed
---@return TSNode|nil
local function get_node_at_pos(bufnr, row, col)
	local ok, node = pcall(vim.treesitter.get_node, {
		bufnr = bufnr,
		pos = { row, col },
	})
	if not ok or not node then
		return nil
	end
	-- Get the smallest named node
	while node and not node:named() do
		node = node:parent()
	end
	return node
end

--- Finds all text matches in visible lines.
---@param pattern string
---@param bufnr integer
---@param top_line integer 0-indexed
---@param bottom_line integer 0-indexed
---@return table[] matches with {row, col, end_col, text}
local function find_matches(pattern, bufnr, top_line, bottom_line)
	local found = {}
	local lines = vim.api.nvim_buf_get_lines(bufnr, top_line, bottom_line + 1, false)

	for i, line_text in ipairs(lines) do
		local line_number = top_line + i - 1

		for match, start_col, end_col in matches(line_text, "\\V" .. vim.fn.escape(pattern, "\\")) do
			table.insert(found, {
				row = line_number,
				col = start_col,
				end_col = end_col,
				text = match,
			})
		end
	end

	return found
end

--- Root-level node types to exclude (too broad — covers the whole file).
local ROOT_NODE_TYPES = {
	source_file = true,
	program = true,
	module = true,
	chunk = true,
	translation_unit = true,
	source = true,
	stylesheet = true,
	document = true,
}

--- Converts text matches to treesitter node targets (deduped by range).
--- Returns the smallest named node at each match position.
---@param matches table[]
---@param bufnr integer
---@return table[] targets
local function matches_to_node_targets(matches, bufnr)
	local targets = {}
	local seen_ranges = {}
	local winid = vim.api.nvim_get_current_win()

	for _, match in ipairs(matches) do
		local node = get_node_at_pos(bufnr, match.row, match.col)
		if node then
			local sr, sc, er, ec = node:range()
			local range_key = string.format("%d:%d-%d:%d", sr, sc, er, ec)

			if not seen_ranges[range_key] then
				seen_ranges[range_key] = true
				table.insert(targets, {
					text = vim.treesitter.get_node_text(node, bufnr),
					start_pos = { row = sr, col = sc },
					end_pos = { row = er, col = ec },
					type = "treesitter",
					metadata = {
						bufnr = bufnr,
						winid = winid,
						node_type = node:type(),
						match_row = match.row,
						match_col = match.col,
					},
				})
			end
		end
	end

	return targets
end

--- From a selected target position, walks up the treesitter tree and
--- collects all named ancestor nodes as targets (deduped, excluding root).
---@param bufnr integer
---@param row integer 0-indexed
---@param col integer 0-indexed
---@return table[] targets
local function collect_ancestor_targets(bufnr, row, col)
	local targets = {}
	local seen_ranges = {}
	local winid = vim.api.nvim_get_current_win()

	local node = get_node_at_pos(bufnr, row, col)
	if not node then
		return targets
	end

	-- Start from the parent of the smallest node (the smallest node was already selected)
	node = node:parent()
	while node and not node:named() do
		node = node:parent()
	end

	while node do
		if ROOT_NODE_TYPES[node:type()] then
			break
		end

		local sr, sc, er, ec = node:range()
		local range_key = string.format("%d:%d-%d:%d", sr, sc, er, ec)

		if not seen_ranges[range_key] then
			seen_ranges[range_key] = true
			table.insert(targets, {
				text = vim.treesitter.get_node_text(node, bufnr),
				start_pos = { row = sr, col = sc },
				end_pos = { row = er, col = ec },
				type = "treesitter",
				metadata = {
					bufnr = bufnr,
					winid = winid,
					node_type = node:type(),
				},
			})
		end

		node = node:parent()
		while node and not node:named() do
			node = node:parent()
		end
	end

	return targets
end

--- Search for text and let the user pick the syntax around it.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@return SmartMotionTarget|nil
local function pick(ctx, cfg)
	local state = require("smart-motion.core.state")
	local highlight = require("smart-motion.core.highlight")
	local hints = require("smart-motion.visualizers.hints")
	local selection = require("smart-motion.core.selection")
	local flow_state = require("smart-motion.core.flow_state")

	-- Flow would skip the labels
	flow_state.reset()

	local bufnr, winid = ctx.bufnr, ctx.winid

	-- Check if treesitter is available
	local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
	if not ok or not parser then
		vim.notify("Treesitter not available for this buffer", vim.log.levels.WARN)
		return
	end
	parser:parse()

	-- Get visible lines
	local top_line = vim.fn.line("w0", winid) - 1
	local bottom_line = vim.fn.line("w$", winid) - 1

	local motion_state = state.create_motion_state()
	motion_state.search_text = ""
	motion_state.is_searching_mode = true

	-- Input loop with auto-timeout (uses search_timeout_ms config)
	local continue_timeout_ms = cfg.search_timeout_ms

	-- Helper: redraw screen then display the search prompt in the message area.
	local function redraw_with_prompt()
		vim.cmd("redraw")
		vim.api.nvim_echo(
			{ { "Treesitter Search: ", "Comment" }, { motion_state.search_text or "" } },
			false,
			{}
		)
	end

	-- Show initial prompt
	redraw_with_prompt()

	while true do
		-- A pause ends the typing. Without anything to select, that is the end of the motion.
		local has_targets = #motion_state.search_text > 0 and #(motion_state.jump_targets or {}) > 0
		local char, timed_out = input.read_within(has_targets and continue_timeout_ms or cfg.search_idle_timeout_ms)
		if timed_out then
			break
		end
		char = char or input.ESC

		-- Handle special keys
		if char == input.ESC then
			highlight.clear(ctx, cfg, motion_state)
			vim.cmd("redraw")
			return
		elseif char == input.ENTER then -- Enter - proceed to selection immediately
			break
		elseif input.is_backspace(char) then
			local text = motion_state.search_text or ""
			motion_state.search_text = vim.fn.strcharpart(text, 0, vim.fn.strchars(text) - 1)
		else
			motion_state.search_text = motion_state.search_text .. char
		end

		-- Find matches and convert to node targets
		highlight.clear(ctx, cfg, motion_state)

		if #motion_state.search_text > 0 then
			local matches = find_matches(motion_state.search_text, bufnr, top_line, bottom_line)
			local targets = matches_to_node_targets(matches, bufnr)

			if #targets > 0 then
				motion_state.jump_targets = targets
				state.finalize_motion_state(ctx, cfg, motion_state)
				hints.run(ctx, cfg, motion_state)
			else
				state.reset(motion_state)
			end
		else
			state.reset(motion_state)
		end

		-- Redraw to show updated hints, then re-display prompt
		redraw_with_prompt()
	end

	-- If no targets, exit
	if not motion_state.jump_targets or #motion_state.jump_targets == 0 then
		highlight.clear(ctx, cfg, motion_state)
		vim.cmd("redraw")
		return
	end

	-- Phase 1: Select a match target
	motion_state.is_searching_mode = false
	highlight.clear(ctx, cfg, motion_state)
	hints.run(ctx, cfg, motion_state)
	vim.cmd("redraw")

	selection.wait_for_hint_selection(ctx, cfg, motion_state)

	highlight.clear(ctx, cfg, motion_state)
	vim.cmd("redraw")

	local match_target = motion_state.selected_jump_target
	if not match_target then
		return
	end

	-- Phase 2: Walk up from the selected node and label all ancestor nodes
	local ancestors = collect_ancestor_targets(bufnr, match_target.start_pos.row, match_target.start_pos.col)

	-- Reset flow state again — phase 1's evaluate_flow_at_selection refreshed
	-- the timestamp, which would cause phase 2's selection to be skipped
	flow_state.reset()

	local target
	if #ancestors == 0 then
		-- No ancestors above — use the match target itself
		target = match_target
	else
		-- Start over for the second round
		state.reset(motion_state)
		motion_state.jump_targets = ancestors
		state.finalize_motion_state(ctx, cfg, motion_state)
		hints.run(ctx, cfg, motion_state)
		vim.cmd("redraw")

		selection.wait_for_hint_selection(ctx, cfg, motion_state)

		highlight.clear(ctx, cfg, motion_state)
		vim.cmd("redraw")

		target = motion_state.selected_jump_target
	end

	return target
end

--- Select the picked syntax. An operator that waits for a motion works on the selection.
function M.run()
	local cfg = require("smart-motion.config").validated
	if not cfg then
		return
	end

	local ctx = require("smart-motion.core.context").get()
	local has_operator = operator_pending.is_waiting(ctx)
	local target = pick(ctx, cfg)
	if not target then
		if has_operator then
			operator_pending.cancel()
		end
		return
	end

	-- So that g. can go back here
	require("smart-motion.core.history").add({
		motion = { trigger_key = (has_operator and vim.v.operator or "") .. "R" },
		target = target,
		metadata = { time_stamp = os.time() },
	})

	operator_pending.select(function()
		visual.select(target.start_pos, target.end_pos)
	end)
end

return M
