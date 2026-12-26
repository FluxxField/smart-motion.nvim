local log = require("smart-motion.core.log")
local highlight = require("smart-motion.core.highlight")
local consts = require("smart-motion.consts")
local flow_state = require("smart-motion.core.flow_state")
local targets = require("smart-motion.core.targets")
local input = require("smart-motion.core.input")
local expansion = require("smart-motion.core.expansion")
local pipeline = require("smart-motion.core.engine.pipeline")
local module_loader = require("smart-motion.utils.module_loader")
local operator_pending = require("smart-motion.core.operator_pending")

local M = {}

local DEFAULT_SELECTION = "select_by_label"

---@param motion_state SmartMotionMotionState
---@return string
local function selection_name(motion_state)
	return motion_state.motion.selection or (motion_state.count_select and "select_nth") or DEFAULT_SELECTION
end

---@param motion_state SmartMotionMotionState
---@return boolean
function M.uses_labels(motion_state)
	return selection_name(motion_state) == DEFAULT_SELECTION
end

--- Selects what the user means when they go on without a label.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.select_without_label(ctx, cfg, motion_state)
	local target
	if motion_state.skip_label_keys then
		target = targets.get_target_at_cursor(ctx, cfg, motion_state)
	else
		target = targets.get_closest_target(ctx, motion_state)
	end
	-- With targets only in other windows, the first one is already selected
	motion_state.selected_jump_target = target or motion_state.selected_jump_target
end

--- ea, wx: a key that is no label goes on from the first target, as if there were no labels.
--- Only for motions that just move. An operator changes text, so there a wrong key has to cancel.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@param char string
---@return boolean
local function goes_on_with(ctx, motion_state, char)
	local is_character = char:find("^[^%z\1-\31\127\128]") ~= nil
	return is_character
		and motion_state.jump_on_other_keys == true
		and motion_state.selection_mode == consts.SELECTION_MODE.FIRST
		and not motion_state.motion.infer
		and not operator_pending.is_waiting(ctx)
end

--- Selects a target the way the motion's `selection` says, by label unless it names another one.
--- These are the same modules that `selection_keys` binds to keys while labels are shown.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local name = selection_name(motion_state)
	local handler = require("smart-motion.core.registries"):get().selection_handlers.get_by_name(name)
	if not handler then
		log.error("Unknown selection '" .. name .. "'")
		motion_state.selected_jump_target = nil
		return
	end

	while handler.run(ctx, cfg, motion_state) == "rerun" do
		require("smart-motion.core.state").reset(motion_state)
		pipeline.run(ctx, cfg, motion_state)
	end
end

--- Re-runs the full pipeline after a selection handler modified motion_state.
--- Resets state, clears highlights, runs pipeline + visualizer, then recurses to selection.
--- Mirrors the search-mode re-run pattern in loop.lua.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M._rerun_pipeline(ctx, cfg, motion_state)
	local state = require("smart-motion.core.state")

	-- Reset selection state (targets, labels, counts)
	state.reset(motion_state)
	highlight.clear(ctx, cfg, motion_state)

	-- A module that ends the motion here cancels it
	if pipeline.run(ctx, cfg, motion_state) then
		motion_state.selected_jump_target = nil
		return
	end

	local targets_list = motion_state.jump_targets or {}
	if #targets_list == 0 then
		motion_state.selected_jump_target = nil
		return
	end

	-- Re-run visualizer to regenerate and render hint labels
	local visualizer = module_loader.get_module(ctx, cfg, motion_state, "visualizer")
	visualizer.run(ctx, cfg, motion_state)

	-- Recurse back into selection
	return M.wait_for_hint_selection(ctx, cfg, motion_state)
end

--- Waits for the user to press a hint key and handles both single and double character hints.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.wait_for_hint_selection(ctx, cfg, motion_state)
	log.debug("Waiting for user hint selection (mode: " .. tostring(motion_state.selection_mode) .. ")")

	if type(motion_state.assigned_hint_labels) ~= "table" or vim.tbl_isempty(motion_state.assigned_hint_labels) then
		log.debug("wait_for_hint_selection called with invalid or empty assigned_hint_labels")
		return
	end

	local char = input.read() or input.ESC

	-- Selection action keys MUST be checked before the cancel check.
	-- Terminals often send <M-d> as ESC+d — the raw ESC byte (\27) would
	-- trigger cancellation before keytrans() can normalize it to "<M-d>".
	-- By checking selection_keys first, recognized modifier keys are dispatched
	-- correctly. Unrecognized keys still fall through to the cancel check.
	if cfg.selection_keys then
		local key_name = vim.fn.keytrans(char)
		local handler_name = cfg.selection_keys[key_name]
		if handler_name then
			local registries = require("smart-motion.core.registries"):get()
			local handler = registries.selection_handlers.get_by_name(handler_name)
			if handler then
				local result = handler.run(ctx, cfg, motion_state)

				if result == "rerun" then
					return M._rerun_pipeline(ctx, cfg, motion_state)
				elseif result then
					return
				end

				-- Handler returned false: stay in selection, wait for next key
				return M.wait_for_hint_selection(ctx, cfg, motion_state)
			end
		end
	end

	local goes_on = goes_on_with(ctx, motion_state, char)
	if char == "" or (flow_state.should_cancel_on_keypress(char) and not goes_on) then
		log.debug("Selection cancelled by key: " .. char)
		flow_state.reset()
		motion_state.selected_jump_target = nil
		if motion_state.pass_other_keys and vim.list_contains({ ":", "/", "?" }, char) then
			input.put_back(char, { remap = true })
		end

		return
	end

	-- Going on without a label means the target at the cursor (cs(] changes the pair around it)
	local is_first = motion_state.selection_mode == consts.SELECTION_MODE.FIRST
	local is_skip_key = motion_state.skip_label_keys and motion_state.skip_label_keys:find(char, 1, true)
	if is_first and (is_skip_key or expansion.starts_with(cfg, motion_state, char)) then
		motion_state.selected_jump_target = targets.get_target_at_cursor(ctx, cfg, motion_state) --[[@as SmartMotionTarget]]
		input.put_back(char)
		return
	end

	-- Repeat motion key = act on target under cursor (e.g., dww deletes cursor word)
	if motion_state.motion_key and char == motion_state.motion_key then
		local quick_target = targets.get_quick_target(ctx, cfg, motion_state)
		if quick_target then
			motion_state.selected_jump_target = quick_target
			return
		elseif
			not motion_state.allow_quick_action
			and motion_state.exclude_label_keys
			and motion_state.exclude_label_keys:lower():find(char:lower(), 1, true)
		then
			-- The motion key was excluded from the label pool via exclude_label_keys.
			-- Pressing it selects the nearest target (targets[1]) instead of cancelling.
			-- e.g. j = { exclude_keys = "jk" }: pressing j again always goes down one line.
			-- Refresh the timestamp so chained presses (jjjj) keep the flow window alive.
			flow_state.refresh_timestamp()
			return
		end
	end

	-- In flow, repeating the motion key takes the first target (www). Every other key is a label.
	local in_flow = flow_state.evaluate_flow_at_selection()
	local has_search_text = (motion_state.search_text or "") ~= ""
	if in_flow and is_first and not has_search_text and char == motion_state.motion_key then
		return
	end

	if motion_state.selection_mode == consts.SELECTION_MODE.FIRST then
		local entry = motion_state.assigned_hint_labels[char]

		if entry then
			if entry.is_single_prefix then
				log.debug("User selected single-char hint: " .. char)
				motion_state.selected_jump_target = entry.target
				return
			end

			if entry.is_double_prefix then
				-- Enter second character selection phase
				motion_state.selection_mode = consts.SELECTION_MODE.SECOND
				motion_state.selection_first_char = char

				-- Filter and update highlights to show only matching second chars
				highlight.filter_double_hints(ctx, cfg, motion_state, char)

				log.debug("Entering double-char mode after selecting first char: " .. char)

				-- Immediately recurse to handle the second char (simpler for caller)
				return M.wait_for_hint_selection(ctx, cfg, motion_state)
			end
		end

		log.debug("No matching hint found for input: " .. char)

		-- The first target is already selected. Typed slowly, a motion that follows shows its own labels.
		if goes_on then
			-- The motion key again is one step, and flow has just started. Holding the key down gets here,
			-- because a keyboard waits longer before it repeats a key than flow does.
			if char == motion_state.motion_key then
				return
			end
			if not in_flow then
				flow_state.reset()
			end
			input.put_back(char, { remap = true })
			return
		end

		-- Invalid hint - cancel the operation instead of feeding the key
		-- (feeding the key could trigger unintended actions like undo)
		flow_state.reset()
		motion_state.selected_jump_target = nil
		if motion_state.pass_other_keys then
			input.put_back(char, { remap = true })
		end

		return
	elseif motion_state.selection_mode == consts.SELECTION_MODE.SECOND then
		local first_char = motion_state.selection_first_char
		local full_hint = first_char .. char

		local entry = motion_state.assigned_hint_labels[full_hint]

		if entry then
			log.debug("User completed double-char selection: " .. full_hint)
			motion_state.selected_jump_target = entry.target
			return
		end

		log.debug("No matching double-char hint found for input: " .. full_hint)
		flow_state.reset()
		motion_state.selected_jump_target = nil
		return
	end

	log.error("Unexpected selection state mode: " .. tostring(motion_state.selection_mode))
	motion_state.selected_jump_target = nil
end

return M
