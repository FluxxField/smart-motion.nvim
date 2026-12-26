--- Multi-action dispatcher: executes actions across multiple selected targets.
--- Routes motion_state.selected_jump_targets to appropriate handling based on action type.
local action_utils = require("smart-motion.actions.utils")
local edit = require("smart-motion.utils.edit")
local log = require("smart-motion.core.log")

local M = {}

-- Actions that make no sense for several targets, so they use the first
local SINGLE_TARGET_ACTIONS = {
	jump = true,
	jump_centered = true,
	textobject_select = true,
}

---@class SmartMotionMultiAction What to do with all targets together, so that the register gets all of them
---@field operator "y"|"d"|"c"
---@field whole_lines? boolean Works on the lines the targets are on
---@field jumps? boolean Takes the cursor to the first target

---@type table<string, SmartMotionMultiAction>
local TOGETHER = {
	yank = { operator = "y" },
	yank_jump = { operator = "y" },
	yank_line = { operator = "y", whole_lines = true },
	delete = { operator = "d" },
	delete_jump = { operator = "d", jumps = true },
	delete_line = { operator = "d", jumps = true, whole_lines = true },
	remote_delete = { operator = "d" },
	remote_delete_line = { operator = "d", whole_lines = true },
	change = { operator = "c" },
	change_jump = { operator = "c", jumps = true },
	change_line = { operator = "c", jumps = true, whole_lines = true },
}

-- Actions that handle multi-target internally (prompt once, iterate in reverse).
-- multi_action calls them once — they check selected_jump_targets themselves.
local SELF_MANAGED_ACTIONS = {
	surround = true,
	surround_add = true,
	surround_paste = true,
}

--- Sort targets in forward document order (top-left first), and those in the current buffer first.
---@param targets SmartMotionTarget[]
---@return SmartMotionTarget[]
local function sort_forward(targets)
	local current = vim.api.nvim_get_current_buf()
	local sorted = vim.list_extend({}, targets)
	table.sort(sorted, function(a, b)
		local a_buf, b_buf = a.metadata.bufnr, b.metadata.bufnr
		if a_buf ~= b_buf then
			return a_buf == current or (b_buf ~= current and a_buf < b_buf)
		end
		return edit.is_before(a.start_pos, b.start_pos)
	end)
	return sorted
end

---@class SmartMotionPieces
---@field bufnr integer
---@field winid integer
---@field places SmartMotionPlace[]
---@field texts string[]

--- What an action covers, per buffer.
---@param forward SmartMotionTarget[] Targets sorted in forward doc order
---@param linewise boolean
---@return SmartMotionPieces[]
local function pieces_of(forward, linewise)
	local buffers = {}
	for _, target in ipairs(forward) do
		local bufnr = target.metadata.bufnr
		local pieces = buffers[#buffers]
		if not pieces or pieces.bufnr ~= bufnr then
			pieces = { bufnr = bufnr, winid = target.metadata.winid or 0, places = {}, texts = {} }
			table.insert(buffers, pieces)
		end

		local first, last = target.start_pos, target.end_pos
		if linewise then
			local last_line = vim.api.nvim_buf_get_lines(bufnr, last.row, last.row + 1, false)[1]
			first, last = { row = first.row, col = 0 }, { row = last.row, col = #last_line }
		end

		-- Two words can be on the same line
		local previous = pieces.places[#pieces.places]
		if not (linewise and previous and first.row <= previous.end_pos.row) then
			local lines = vim.api.nvim_buf_get_text(bufnr, first.row, first.col, last.row, last.col, {})
			table.insert(pieces.places, { start_pos = first, end_pos = last })
			table.insert(pieces.texts, table.concat(lines, "\n"))
		end
	end
	return buffers
end

---@param pieces SmartMotionPieces
---@param linewise boolean
local function delete_pieces(pieces, linewise)
	if not linewise then
		edit.replace(pieces.bufnr, edit.join(pieces.places))
		return
	end
	for i = #pieces.places, 1, -1 do
		local place = pieces.places[i]
		vim.api.nvim_buf_set_lines(pieces.bufnr, place.start_pos.row, place.end_pos.row + 1, false, {})
	end
end

--- Yank, delete or change all targets. A change types in all of them that are in one buffer.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param action SmartMotionMultiAction
local function run_together(ctx, cfg, motion_state, action)
	local forward = sort_forward(motion_state.selected_jump_targets)
	local linewise = action.whole_lines or forward[1].type == "lines"

	for _, target in ipairs(action.operator ~= "y" and forward or {}) do
		if not edit.is_allowed(target.metadata.bufnr) then
			return
		end
	end

	local buffers = pieces_of(forward, linewise)
	if action.jumps then
		motion_state.selected_jump_target = forward[1]
		require("smart-motion.actions.jump").run(ctx, cfg, motion_state)
	end

	local texts = {}
	for _, pieces in ipairs(buffers) do
		vim.list_extend(texts, pieces.texts)
	end
	local places = buffers[1].places
	local first, last = places[1].start_pos, places[#places].end_pos
	action_utils.set_register(
		buffers[1].bufnr,
		first.row,
		first.col,
		last.row,
		last.col,
		table.concat(texts, "\n"),
		linewise and "l" or "c",
		action.operator,
		ctx.register
	)

	for i, pieces in ipairs(buffers) do
		if action.operator == "d" then
			delete_pieces(pieces, linewise)
		elseif action.operator == "c" and i > 1 then
			edit.replace(pieces.bufnr, edit.join(pieces.places))
		end
	end
	if action.operator == "c" then
		edit.type_in_all(buffers[1].winid, places)
	end

	log.debug(string.format("multi_action %s: %d targets", action.operator, #forward))
end

--- Run multi-target action dispatch.
--- Expects motion_state.selected_jump_targets to be set (reverse-sorted).
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param action_module? SmartMotionActionModuleEntry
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

	if TOGETHER[action_name] then
		run_together(ctx, cfg, motion_state, TOGETHER[action_name])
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

	-- Default: iterate in reverse, run action per target (paste, a user's own, etc.)
	for _, target in ipairs(targets) do
		motion_state.selected_jump_target = target
		if action_module and action_module.run then
			action_module.run(ctx, cfg, motion_state)
		end
	end

	log.debug(string.format("multi_action default: ran action on %d targets in reverse", #targets))
end

return M
