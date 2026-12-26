--- Finds and shows the targets. Returns what the engine should do next.
local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local flow_state = require("smart-motion.core.flow_state")
local highlight = require("smart-motion.core.highlight")
local input = require("smart-motion.core.input")
local pipeline = require("smart-motion.core.engine.pipeline")
local module_loader = require("smart-motion.utils.module_loader")
local selection = require("smart-motion.core.selection")
local state = require("smart-motion.core.state")
local target_utils = require("smart-motion.core.targets")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

--- Show the targets. A visualizer can say what comes next, like the quickfix list, which ends the motion.
---@return string? next_step
local function draw(ctx, cfg, motion_state)
	local visualizer = module_loader.get_module(ctx, cfg, motion_state, "visualizer")
	return exit.step_from(function()
		return visualizer.run(ctx, cfg, motion_state)
	end)
end

---@return string next_step
local function find_once(ctx, cfg, motion_state)
	local next_step = pipeline.run(ctx, cfg, motion_state)
	if next_step then
		return next_step
	end

	-- Selections that need no labels, such as the Nth target for a count
	if not motion_state.multi_select_budget and not selection.uses_labels(motion_state) then
		selection.run(ctx, cfg, motion_state)
		return EXIT_TYPE.AUTO_SELECT
	end

	local targets = motion_state.jump_targets or {}
	-- What is meant without a label can be something else than the targets, like the word for ysw
	local at_cursor = motion_state.skip_label_keys and target_utils.get_target_at_cursor(ctx, cfg, motion_state)
	local quick_target = target_utils.get_quick_target(ctx, cfg, motion_state)
	if #targets == 0 and at_cursor then
		motion_state.selected_jump_target = at_cursor
		return EXIT_TYPE.AUTO_SELECT
	elseif #targets == 0 and quick_target then
		-- dww on the last word. The second w is still to come, so wait for it.
		motion_state.jump_targets = { quick_target }
		state.finalize_motion_state(ctx, cfg, motion_state)
		return draw(ctx, cfg, motion_state) or EXIT_TYPE.CONTINUE_TO_SELECTION
	elseif #targets == 0 then
		return EXIT_TYPE.EARLY_EXIT
	end

	if motion_state.multi_select_budget then
		return draw(ctx, cfg, motion_state) or EXIT_TYPE.CONTINUE_TO_MULTI_SELECTION
	end

	-- With a choice between the target and what is at the cursor, the user has to make it
	local meant = at_cursor or quick_target or targets[1]
	local can_auto_select = cfg.auto_select_target and not motion_state.is_list
	if #targets == 1 and can_auto_select and meant == targets[1] then
		motion_state.selected_jump_target = targets[1]
		return EXIT_TYPE.AUTO_SELECT
	end

	return draw(ctx, cfg, motion_state) or EXIT_TYPE.CONTINUE_TO_SELECTION
end

--- For extractors without on_key, which read keys themselves in before_input_loop and throw
--- PIPELINE_EXIT while there are none.
---@return string? next_step
---@return boolean timed_out
local function poll(ctx, cfg, motion_state, timeout_ms)
	local started = flow_state.get_timestamp()

	while not timeout_ms or flow_state.get_timestamp() - started <= timeout_ms do
		local next_step = pipeline.run(ctx, cfg, motion_state)
		if next_step and next_step ~= EXIT_TYPE.PIPELINE_EXIT then
			return next_step, false
		end
		if motion_state.search_text ~= motion_state.last_search_text then
			return nil, false
		end

		local _, reason = vim.wait(10)
		if reason == -2 then -- Ctrl-C
			return EXIT_TYPE.EARLY_EXIT, false
		end
	end

	return nil, true
end

--- Read one key, and find what matches now.
---@return string? next_step
---@return boolean timed_out
local function search_key(ctx, cfg, motion_state, extractor, timeout_ms)
	if not extractor.on_key then
		return poll(ctx, cfg, motion_state, timeout_ms)
	end

	local key, timed_out = input.read_within(timeout_ms)
	if not key then
		return not timed_out and EXIT_TYPE.EARLY_EXIT or nil, timed_out
	end

	local next_step = extractor.on_key(ctx, cfg, motion_state, key)
	local has_new_text = motion_state.search_text ~= motion_state.last_search_text
	if next_step ~= EXIT_TYPE.EARLY_EXIT and has_new_text and motion_state.search_text ~= "" then
		next_step = pipeline.run(ctx, cfg, motion_state) or next_step
	end

	return next_step, false
end

--- The key that was typed last, when it is the start of a label on the screen and not more text. Labels are never
--- a character that goes on with a match, so a label that leaves nothing to find was meant as a label.
---@param shown table<string, table> The labels before the key
---@return string?
local function typed_label(motion_state, shown)
	local before, text = motion_state.last_search_text or "", motion_state.search_text or ""
	local is_longer = #text > #before and vim.startswith(text, before)
	local key = is_longer and text:sub(#before + 1)
	return key and #(motion_state.jump_targets or {}) == 0 and shown[key] and key or nil
end

--- Search while the user types. A label, a pause or the extractor ends the typing.
---@return string? next_step
local function find_while_typing(ctx, cfg, motion_state)
	local extractor = module_loader.get_module(ctx, cfg, motion_state, "extractor")
	motion_state.last_search_text = motion_state.search_text
	local shown = {}

	while true do
		local has_text = (motion_state.search_text or "") ~= ""
		local timeout_ms = cfg.search_idle_timeout_ms
		if has_text then
			timeout_ms = motion_state.timeout_after_input and cfg.search_timeout_ms or nil
		end

		local next_step, timed_out = search_key(ctx, cfg, motion_state, extractor, timeout_ms)
		if timed_out then
			next_step = has_text and EXIT_TYPE.CONTINUE_TO_SELECTION or EXIT_TYPE.EARLY_EXIT
		end
		if next_step == EXIT_TYPE.EARLY_EXIT then
			flow_state.reset()
			return next_step
		end

		local label = typed_label(motion_state, shown)
		if label then
			motion_state.search_text = motion_state.last_search_text
			pipeline.run(ctx, cfg, motion_state)
			input.put_back(label)
			return EXIT_TYPE.CONTINUE_TO_SELECTION
		end

		if motion_state.search_text ~= motion_state.last_search_text then
			motion_state.last_search_text = motion_state.search_text
			local has_targets = #(motion_state.jump_targets or {}) > 0

			if motion_state.search_text == "" or not (has_targets or motion_state.is_list) then
				highlight.clear(ctx, cfg, motion_state)
				highlight.dim_background(ctx, cfg, motion_state)
			elseif has_targets and not motion_state.is_list then
				next_step = draw(ctx, cfg, motion_state) or next_step
			end
			shown = has_targets and not motion_state.is_list and motion_state.assigned_hint_labels or {}
			vim.cmd("redraw")
		end

		if next_step then
			-- A list takes over from the search, so it opens when there is nothing more to type
			return motion_state.is_list and draw(ctx, cfg, motion_state) or next_step
		end
	end
end

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@return string? next_step One of consts.EXIT_TYPE
function M.run(ctx, cfg, motion_state)
	if motion_state.is_searching_mode then
		return find_while_typing(ctx, cfg, motion_state)
	end
	return find_once(ctx, cfg, motion_state)
end

return M
