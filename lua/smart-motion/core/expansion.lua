--- Lets the user build up what an action works on: grow a target, or pick several.
local consts = require("smart-motion.consts")
local flow_state = require("smart-motion.core.flow_state")
local highlight = require("smart-motion.core.highlight")
local input = require("smart-motion.core.input")
local key_help = require("smart-motion.core.key_help")
local multi_selection = require("smart-motion.core.multi_selection")
local syntax = require("smart-motion.utils.syntax")

local M = {}

--- Pieces are never changed, a step makes a new one. That makes undo a list of older lists.
---@class SmartMotionPiece
---@field target SmartMotionTarget The one with the label
---@field start_pos SmartMotionPosition
---@field end_pos SmartMotionPosition
---@field type? SmartMotionTargetType
---@field is_grown boolean
---@field smaller? SmartMotionPiece What it was before it grew to a node

---@param a SmartMotionPosition
---@param b SmartMotionPosition
---@return boolean
local function is_before(a, b)
	return a.row < b.row or (a.row == b.row and a.col < b.col)
end

---@param item SmartMotionPiece|SmartMotionTarget
---@return integer
local function bufnr_of(item)
	return (item.target or item).metadata.bufnr
end

---@param target SmartMotionTarget
---@return SmartMotionPiece
local function new_piece(target)
	return {
		target = target,
		start_pos = target.start_pos,
		end_pos = target.end_pos,
		type = target.type,
		is_grown = false,
	}
end

--- The piece made larger so that it covers a range.
---@param piece SmartMotionPiece
---@param range { start_pos: table, end_pos: table }
---@return SmartMotionPiece
local function stretch(piece, range)
	return {
		target = piece.target,
		start_pos = is_before(range.start_pos, piece.start_pos) and range.start_pos or piece.start_pos,
		end_pos = is_before(piece.end_pos, range.end_pos) and range.end_pos or piece.end_pos,
		type = piece.type,
		is_grown = true,
	}
end

--- The first target after a piece, and the last one before it.
---@param piece SmartMotionPiece
---@param targets SmartMotionTarget[]
---@return SmartMotionTarget? next
---@return SmartMotionTarget? previous
local function neighbours(piece, targets)
	local next_target, previous
	for _, target in ipairs(targets) do
		if bufnr_of(target) == bufnr_of(piece) then
			local is_after = not is_before(target.start_pos, piece.end_pos)
			local is_ahead = not is_before(piece.start_pos, target.end_pos)

			if is_after and (not next_target or is_before(target.start_pos, next_target.start_pos)) then
				next_target = target
			elseif is_ahead and (not previous or is_before(previous.end_pos, target.end_pos)) then
				previous = target
			end
		end
	end
	return next_target, previous
end

--- What the keys do to a piece. Nil when there is nothing to grow into.
---@type table<string, fun(piece: SmartMotionPiece, targets: SmartMotionTarget[]): SmartMotionPiece?>
local STEPS = {
	expand_forward = function(piece, targets)
		local next_target = neighbours(piece, targets)
		return next_target and stretch(piece, next_target)
	end,

	expand_backward = function(piece, targets)
		local _, previous = neighbours(piece, targets)
		return previous and stretch(piece, previous)
	end,

	expand_to_node = function(piece)
		local node = syntax.enclosing(bufnr_of(piece), piece.start_pos, piece.end_pos)
		if not node then
			return nil
		end
		local grown = stretch(piece, node)
		grown.type = consts.TARGET_TYPES.TREESITTER
		grown.smaller = piece
		return grown
	end,

	shrink_to_node = function(piece)
		return piece.smaller
	end,
}

local STRETCH = "expand_to_label"

-- What the list of keys says about them, in this order
local LABELS = {
	{ "expand_forward", "add the next one" },
	{ "expand_backward", "add the one before" },
	{ STRETCH, "grow to a label" },
	{ "expand_to_node", "grow to the syntax around it" },
	{ "shrink_to_node", "back to the smaller syntax" },
	{ "multi_select", "pick more" },
	{ "shrink", "undo" },
}

--- ds and cs work on the delimiters of a pair, and those have no larger version.
---@param motion_state SmartMotionMotionState
---@return boolean
local function can_grow(motion_state)
	return motion_state.pair_scope ~= "surround"
end

---@param action? string
---@return boolean
local function is_growing(action)
	return action ~= nil and (action == STRETCH or STEPS[action] ~= nil)
end

---@param cfg SmartMotionValidConfig
---@param key string
---@return string? action
local function action_of(cfg, key)
	local keys = cfg.expansion_keys or {}
	return keys[vim.fn.keytrans(key)] or keys[key]
end

--- Whether a key grows the target at the cursor when it is typed instead of a label.
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param key string
---@return boolean
function M.starts_with(cfg, motion_state, key)
	return motion_state.expansion_enabled and can_grow(motion_state) and is_growing(action_of(cfg, key)) or false
end

--- The keys of starts_with that a label could have, all in one string.
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@return string
function M.reserved_keys(cfg, motion_state)
	local reserved = ""
	for key in pairs(cfg.expansion_keys or {}) do
		local char = vim.api.nvim_replace_termcodes(key, true, true, true)
		if vim.fn.strchars(char) == 1 and M.starts_with(cfg, motion_state, char) then
			reserved = reserved .. char
		end
	end
	return reserved
end

---@param piece SmartMotionPiece
---@param other SmartMotionPiece|SmartMotionTarget
---@return boolean
local function overlaps(piece, other)
	return bufnr_of(piece) == bufnr_of(other)
		and is_before(piece.start_pos, other.end_pos)
		and is_before(other.start_pos, piece.end_pos)
end

--- Replace the last piece. Others that it has grown into become part of it.
---@param pieces SmartMotionPiece[]
---@param piece SmartMotionPiece
---@return SmartMotionPiece[]
local function replace_last(pieces, piece)
	local others = {}
	for i = 1, #pieces - 1 do
		if overlaps(piece, pieces[i]) then
			piece = stretch(piece, pieces[i])
		else
			table.insert(others, pieces[i])
		end
	end
	return vim.list_extend(others, { piece })
end

--- Add a target, or take away the piece it is in.
---@param pieces SmartMotionPiece[]
---@param target SmartMotionTarget
---@return SmartMotionPiece[]
local function toggle(pieces, target)
	local others = vim.tbl_filter(function(piece)
		return piece.target ~= target and not (piece.is_grown and overlaps(piece, target))
	end, pieces)
	if #others == #pieces then
		table.insert(others, new_piece(target))
	end
	return others
end

---@param piece SmartMotionPiece
---@return SmartMotionTarget
local function to_target(piece)
	if not piece.is_grown then
		return piece.target
	end

	local start_pos, end_pos = piece.start_pos, piece.end_pos
	local lines =
		vim.api.nvim_buf_get_text(bufnr_of(piece), start_pos.row, start_pos.col, end_pos.row, end_pos.col, {})
	return {
		start_pos = start_pos,
		end_pos = end_pos,
		text = table.concat(lines, "\n"),
		type = piece.type,
		metadata = piece.target.metadata,
	}
end

---@param motion_state SmartMotionMotionState
---@param pieces SmartMotionPiece[]
local function select_pieces(motion_state, pieces)
	-- The last one first, so an action on one does not move the others
	table.sort(pieces, function(a, b)
		return is_before(b.start_pos, a.start_pos)
	end)

	---@type SmartMotionTarget[], boolean?
	local selected, is_grown = {}, nil
	for _, piece in ipairs(pieces) do
		table.insert(selected, to_target(piece))
		is_grown = is_grown or piece.is_grown or nil
	end
	motion_state.selected_jump_target = selected[#selected]
	motion_state.selected_jump_targets = (#selected > 1 and selected or nil) --[[@as SmartMotionTarget[] ]]
	motion_state.is_expanded_range = is_grown
end

---@param bufnr integer
---@param pos SmartMotionPosition
---@param text string
---@param position? string
local function show_hint(bufnr, pos, text, position)
	vim.api.nvim_buf_set_extmark(bufnr, consts.ns_id, pos.row, pos.col, {
		virt_text = { { text, "SmartMotionHintDim" } },
		virt_text_pos = position or "overlay",
		hl_mode = "combine",
	})
end

--- The label of a piece, in the colors of the piece. A label can have the same color as the background of a piece.
---@param motion_state SmartMotionMotionState
---@param pieces SmartMotionPiece[]
local function show_picked_labels(motion_state, pieces)
	for label, entry in pairs(motion_state.assigned_hint_labels) do
		for _, piece in ipairs(pieces) do
			local target = entry.target
			if target and vim.deep_equal(target.start_pos, piece.start_pos) and bufnr_of(target) == bufnr_of(piece) then
				vim.api.nvim_buf_set_extmark(bufnr_of(piece), consts.ns_id, piece.start_pos.row, piece.start_pos.col, {
					virt_text = { { label, "SmartMotionSelected" } },
					virt_text_pos = "overlay",
					priority = 5000, -- extmarks have 4096 by default
				})
			end
		end
	end
end

--- Show the pieces, with the labels while one is asked for and what + and - would add otherwise.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param pieces SmartMotionPiece[]
---@param with_labels boolean
---@param can_undo boolean
local function draw(ctx, cfg, motion_state, pieces, with_labels, can_undo)
	highlight.clear(ctx, cfg, motion_state)
	if with_labels then
		highlight.dim_background(ctx, cfg, motion_state)
	end

	for _, piece in ipairs(pieces) do
		motion_state.affected_buffers[bufnr_of(piece)] = true
		vim.api.nvim_buf_set_extmark(bufnr_of(piece), consts.ns_id, piece.start_pos.row, piece.start_pos.col, {
			end_row = piece.end_pos.row,
			end_col = piece.end_pos.col,
			hl_group = "SmartMotionSelected",
		})
	end

	if with_labels then
		highlight.draw_labels(ctx, cfg, motion_state)
		show_picked_labels(motion_state, pieces)
	elseif #pieces > 0 and can_grow(motion_state) then
		local piece = pieces[#pieces]
		local next_target, previous = neighbours(piece, motion_state.jump_targets)
		if next_target then
			show_hint(bufnr_of(piece), next_target.start_pos, "+")
		end
		if previous then
			show_hint(bufnr_of(piece), previous.start_pos, "-")
		end
		if can_undo then
			show_hint(bufnr_of(piece), piece.end_pos, " ⌫", "inline")
		end
	end

	vim.cmd("redraw")
end

--- Read a label.
---@return SmartMotionTarget? target
---@return boolean is_label False for a key that no label starts with
local function read_label(ctx, cfg, motion_state, key)
	local _, entry = multi_selection._resolve_hint_key(key, ctx, cfg, motion_state)
	return entry and entry.target, motion_state.assigned_hint_labels[key] ~= nil
end

--- The keys and what they do.
---@param cfg SmartMotionValidConfig
---@param is_wanted? fun(action: string): boolean
---@return SmartMotionKeyHelpItem[]
function M.all_keys(cfg, is_wanted)
	local items = {}
	for _, entry in ipairs(LABELS) do
		local action, label = unpack(entry)
		if not is_wanted or is_wanted(action) then
			for key, name in pairs(cfg.expansion_keys or {}) do
				if name == action then
					table.insert(items, { key = key, label = label })
				end
			end
		end
	end
	return items
end

---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param piece SmartMotionPiece?
---@param can_undo boolean
---@return SmartMotionKeyHelpItem[]
local function next_keys(cfg, motion_state, piece, can_undo)
	local is_possible = {
		multi_select = true,
		shrink = can_undo,
		shrink_to_node = piece and piece.smaller ~= nil,
	}
	local items = M.all_keys(cfg, function(action)
		local possible = is_possible[action]
		if possible == nil then
			possible = piece ~= nil
		end
		return possible and (can_grow(motion_state) or not is_growing(action))
	end)
	table.insert(items, { key = "<CR>", label = "done" })
	return items
end

---@class SmartMotionGrowOpts
---@field picking? boolean Start with labels for other pieces
---@field stretching? boolean Start with labels for how far to grow

--- Read keys until one is not about the selection.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param opts SmartMotionGrowOpts
---@return SmartMotionPiece[]? pieces Nil when cancelled
---@return string? key The key that ended it, for the action
local function edit(ctx, cfg, motion_state, opts)
	local targets = motion_state.jump_targets or {}
	local picking, stretching = opts.picking or false, opts.stretching or false
	local pieces = picking and {} or { new_piece(motion_state.selected_jump_target) }
	local older = {}

	---@param changed SmartMotionPiece[]
	local function step(changed)
		table.insert(older, pieces)
		pieces = changed
	end

	while true do
		draw(ctx, cfg, motion_state, pieces, picking or stretching, #older > 0)

		local shows_labels = picking or stretching
		local key
		if shows_labels then
			-- The list could cover some of them
			key = input.read()
		else
			key = key_help.read("grow", function()
				return next_keys(cfg, motion_state, pieces[#pieces], #older > 0)
			end)
		end
		key = key or input.ESC

		local target, is_label
		if shows_labels then
			target, is_label = read_label(ctx, cfg, motion_state, key)
		end
		local action = action_of(cfg, key)
		local piece = pieces[#pieces]

		if key == input.ESC then
			if not stretching or opts.stretching then
				return nil
			end
			stretching = false
		elseif is_label then
			if target and stretching and bufnr_of(target) == bufnr_of(piece) then
				step(replace_last(pieces, stretch(piece, target)))
				stretching = false
			elseif target and not stretching then
				step(toggle(pieces, target))
			end
		elseif action == "multi_select" then
			picking, stretching = true, false
		elseif action == "shrink" or (picking and input.is_backspace(key)) then
			pieces = table.remove(older) or pieces
			stretching = false
		elseif can_grow(motion_state) and is_growing(action) then
			stretching = action == STRETCH and piece ~= nil
			local changed = piece and STEPS[action] and STEPS[action](piece, targets)
			if changed then
				step(replace_last(pieces, changed))
			end
		else
			return pieces, key
		end
	end
end

--- Let the user grow the selected target with expansion_keys, or pick several.
--- Leaves the result in selected_jump_target and selected_jump_targets, both nil when cancelled.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param opts? SmartMotionGrowOpts
---@return string? key The key that ended it. It is meant for the action
function M.run(ctx, cfg, motion_state, opts)
	opts = opts or {}
	local is_wanted = opts.picking or (motion_state.expansion_enabled and motion_state.selected_jump_target)
	-- Without keys to grow it is still possible to pick several
	if not is_wanted or not (cfg.expansion_keys or opts.picking) then
		return
	end

	-- Growing takes time, and flow is about how fast the next motion comes
	flow_state.pause_flow()
	local pieces, key = edit(ctx, cfg, motion_state, opts)
	flow_state.resume_flow()
	highlight.clear(ctx, cfg, motion_state)

	if not pieces or #pieces == 0 then
		motion_state.selected_jump_target = nil
		motion_state.selected_jump_targets = nil
		return
	end

	select_pieces(motion_state, pieces)
	return key
end

return M
