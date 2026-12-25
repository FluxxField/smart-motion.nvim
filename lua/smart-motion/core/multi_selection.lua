--- Multi-selection mode: toggle multiple targets with label keys, confirm with Enter.
local consts = require("smart-motion.consts")
local highlight = require("smart-motion.core.highlight")
local log = require("smart-motion.core.log")

local M = {}

--- Resolve hint key from a character input.
--- For double-char hints, filters the display to show only matching second chars
--- before waiting for the second keypress (matching normal selection behavior).
--- Returns the full label string and the target entry, or nil if not a valid hint.
---@param char string First character typed
---@param ctx SmartMotionContext|nil Context for highlight updates
---@param cfg SmartMotionConfig|nil Config for highlight updates
---@param motion_state SmartMotionMotionState
---@param selected table<string, boolean>|nil Current selection map (for redraw after)
---@return string|nil label, table|nil entry
function M._resolve_hint_key(char, ctx, cfg, motion_state, selected)
	local entry = motion_state.assigned_hint_labels[char]

	if entry and entry.is_single_prefix and entry.target then
		return char, entry
	end

	if entry and entry.is_double_prefix then
		-- Filter display to show only matching second chars
		if ctx and cfg then
			highlight.filter_double_hints(ctx, cfg, motion_state, char)
		end

		-- Wait for second char
		local char2 = vim.fn.getcharstr()
		if char2 == "\027" or char2 == "" then
			-- Cancelled — redraw with current selections
			if ctx and cfg and selected then
				M._redraw_with_selections(ctx, cfg, motion_state, selected)
			end
			return nil, nil
		end

		local full = char .. char2
		local entry2 = motion_state.assigned_hint_labels[full]
		if entry2 and entry2.target then
			return full, entry2
		end

		-- Invalid second char — redraw with current selections
		if ctx and cfg and selected then
			M._redraw_with_selections(ctx, cfg, motion_state, selected)
		end
	end

	return nil, nil
end

--- Redraws hints with selected targets highlighted differently.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param selected table<string, boolean>
function M._redraw_with_selections(ctx, cfg, motion_state, selected)
	highlight.clear(ctx, cfg, motion_state)
	highlight.dim_background(ctx, cfg, motion_state)

	local targets = motion_state.jump_targets or {}
	local label_pool = motion_state.hint_labels or {}

	for index, target in ipairs(targets) do
		local label = label_pool[index]
		if not label or not target then
			break
		end

		if selected[label] then
			-- Selected: use SmartMotionSelected highlight via extmark
			local bufnr = (target.metadata and target.metadata.bufnr) or ctx.bufnr
			motion_state.affected_buffers = motion_state.affected_buffers or {}
			motion_state.affected_buffers[bufnr] = true

			local row = target.start_pos.row
			local col = target.start_pos.col
			local end_col = target.end_pos.col

			-- Clamp col to line length
			local line_text = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1]
			if line_text then
				col = math.min(col, #line_text)
				end_col = math.min(end_col, #line_text)
			end

			-- Highlight the selected target text
			vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, row, col, {
				end_col = end_col,
				hl_group = "SmartMotionSelected",
			})

			-- Also show the label overlaid
			vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, row, col, {
				virt_text = { { label, "SmartMotionSelected" } },
				virt_text_pos = "overlay",
				hl_mode = "combine",
			})
		else
			-- Not selected: render normal hint
			if #label == 1 then
				highlight.apply_single_hint_label(ctx, cfg, motion_state, target, label)
			elseif #label == 2 then
				highlight.apply_double_hint_label(ctx, cfg, motion_state, target, label)
			end
		end
	end

	vim.cmd("redraw")
end

--- Display multi-select status in the command line.
---@param selection_count integer
---@param budget number|nil Budget (math.huge = unlimited, nil = no budget)
local function _show_counter(selection_count, budget)
	local label = "Multi-select: "
	if budget and budget ~= math.huge then
		label = label .. string.format("%d/%d selected", selection_count, budget)
	else
		label = label .. string.format("%d selected", selection_count)
	end
	vim.api.nvim_echo({ { label, "MoreMsg" } }, false, {})
end

--- Waits for user to toggle multiple targets via label keys.
--- Enter confirms, ESC cancels, Backspace undoes last selection.
--- When budget is set, auto-confirms when selection_count >= budget.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param opts? { budget?: number, pre_selected?: table[], implicit_confirm_char?: boolean }
---@return table[]|nil Selected targets sorted in reverse position order, or nil on cancel.
---@return string|nil implicit_char The character that triggered implicit confirm (if any).
function M.wait_for_multi_selection(ctx, cfg, motion_state, opts)
	opts = opts or {}
	local budget = opts.budget or motion_state.multi_select_budget
	local selected = {} -- label → true toggle map
	local selection_order = {} -- ordered list of labels for backspace undo
	local selection_count = 0

	-- Show initial status immediately so user knows they're in multi-select mode
	_show_counter(selection_count, budget)

	-- Pre-populate with already-selected targets (for expansion-based multi-select)
	if opts.pre_selected then
		for _, label in ipairs(opts.pre_selected) do
			if not selected[label] then
				selected[label] = true
				table.insert(selection_order, label)
				selection_count = selection_count + 1
			end
		end
		if selection_count > 0 then
			M._redraw_with_selections(ctx, cfg, motion_state, selected)
			_show_counter(selection_count, budget)
		end
	end

	while true do
		local ok, char = pcall(vim.fn.getcharstr)
		if not ok then
			vim.api.nvim_echo({ { "", "" } }, false, {})
			return nil, nil
		end

		-- ESC cancels
		if char == "\027" or char == "" then
			vim.api.nvim_echo({ { "", "" } }, false, {})
			return nil, nil
		end

		-- Enter confirms
		if char == "\r" then
			break
		end

		-- Backspace: undo last selection
		local key_name = vim.fn.keytrans(char)
		if key_name == "<BS>" or char == "\b" then
			if #selection_order > 0 then
				local last_label = table.remove(selection_order)
				selected[last_label] = nil
				selection_count = selection_count - 1
				M._redraw_with_selections(ctx, cfg, motion_state, selected)
				_show_counter(selection_count, budget)
			end
			goto continue
		end

		-- Try to resolve as hint key
		local label, entry = M._resolve_hint_key(char, ctx, cfg, motion_state, selected)

		if label and entry then
			if selected[label] then
				-- Deselect: remove from map and order
				selected[label] = nil
				selection_count = selection_count - 1
				for i, l in ipairs(selection_order) do
					if l == label then
						table.remove(selection_order, i)
						break
					end
				end
			else
				-- Select
				selected[label] = true
				table.insert(selection_order, label)
				selection_count = selection_count + 1
			end
			M._redraw_with_selections(ctx, cfg, motion_state, selected)
			_show_counter(selection_count, budget)

			-- Auto-confirm when budget is reached
			if budget and budget ~= math.huge and selection_count >= budget then
				break
			end
		elseif opts.implicit_confirm_char then
			-- Non-hint, non-special key: implicit confirm (feed char back)
			vim.api.nvim_echo({ { "", "" } }, false, {})
			return M._collect_targets(selected, motion_state), char
		end

		::continue::
	end

	vim.api.nvim_echo({ { "", "" } }, false, {})
	return M._collect_targets(selected, motion_state), nil
end

--- Collect selected targets from label map, sorted in reverse position order.
---@param selected table<string, boolean>
---@param motion_state SmartMotionMotionState
---@return table[]|nil
function M._collect_targets(selected, motion_state)
	local selected_targets = {}
	for label, _ in pairs(selected) do
		local entry = motion_state.assigned_hint_labels[label]
		if entry and entry.target then
			table.insert(selected_targets, entry.target)
		end
	end

	if #selected_targets == 0 then
		return nil
	end

	-- Sort reverse (bottom-right first) for safe sequential editing
	table.sort(selected_targets, function(a, b)
		if a.start_pos.row ~= b.start_pos.row then
			return a.start_pos.row > b.start_pos.row
		end
		return a.start_pos.col > b.start_pos.col
	end)

	return selected_targets
end

return M
