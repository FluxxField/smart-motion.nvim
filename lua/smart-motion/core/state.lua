--- What a motion knows while it runs, in three tables:
---
---   input    what the user typed: keys, count, search text, and rules they changed while picking.
---            `.` keeps it.
---   plan     the parts of the motion and their rules, which engine/resolve.lua works out from the input.
---            Nothing writes to it: a change makes a new one.
---   result   targets, labels, and what was picked. Every pass over the pipeline starts a new one.
---
--- Modules use the fields directly, as in motion_state.search_text. The name of a field decides which
--- table it is in.
local log = require("smart-motion.core.log")
local consts = require("smart-motion.consts")

local HINT_POSITION = consts.HINT_POSITION
local SELECTION_MODE = consts.SELECTION_MODE

local M = {}

M.static = {}

--- Initializes static key-based state once when config is verified.
---@param cfg table Full user config
function M.init_motion_state(cfg)
	if type(cfg.keys) ~= "table" or #cfg.keys == 0 then
		log.error("init_motion_state received invalid keys: expected non-empty table")

		return
	end

	local keys_squared = #cfg.keys * #cfg.keys

	M.static = {
		total_keys = #cfg.keys,
		max_labels = keys_squared,
		max_lines = keys_squared,
		keys = cfg.keys,
	}

	log.debug(
		string.format(
			"Static state initialized - total_keys: %d, max_labels: %d, max_lines: %d",
			M.static.total_keys,
			M.static.max_lines,
			M.static.max_labels
		)
	)
end

--- What the user typed. Modules can give these a start value, like search_text = "".
local INPUT_FIELDS = {
	motion_key = true,
	count = true,
	multi_select_budget = true,
	search_text = true,
	last_search_text = true,
	is_searching_mode = true,
	is_repeating = true,
	surround_pair = true,
	typed_name = true,
}

local RESULT_FIELDS = {
	jump_target_count = true,
	jump_targets = true,
	hint_labels = true,
	assigned_hint_labels = true,
	single_label_count = true,
	double_label_count = true,
	sacrificed_keys_count = true,
	selection_mode = true,
	selection_first_char = true,
	selected_jump_target = true,
	selected_jump_targets = true,
	is_expanded_range = true,
	resolved_action_name = true,
}

--- Make writing to a rule an error. Tests turn this on, to keep the engine and built-in modules honest.
M.strict = false

local function new_result()
	return {
		jump_target_count = 0,
		jump_targets = {},
		hint_labels = {},
		assigned_hint_labels = {},
		single_label_count = 0,
		double_label_count = 0,
		sacrificed_keys_count = 0,
		selection_mode = SELECTION_MODE.FIRST,
	}
end

local MotionState = {}

function MotionState.__index(motion_state, field)
	if INPUT_FIELDS[field] then
		return motion_state.input[field]
	elseif RESULT_FIELDS[field] then
		return motion_state.result[field]
	end
	return motion_state.plan[field]
end

function MotionState.__newindex(motion_state, field, value)
	if INPUT_FIELDS[field] then
		motion_state.input[field] = value
	elseif RESULT_FIELDS[field] then
		motion_state.result[field] = value
	elseif M.strict then
		error("'" .. field .. "' is a rule, use state.set_rules or state.change", 2)
	elseif motion_state.plan[field] ~= nil then
		M.change(motion_state, { [field] = value })
	else
		-- A custom module's own field
		rawset(motion_state, field, value)
	end
end

--- The rules every motion starts from.
---@return table
function M.default_rules()
	return {
		total_keys = M.static.total_keys,
		max_lines = M.static.max_lines,
		max_labels = M.static.max_labels,
		ignore_whitespace = true,
		hint_position = HINT_POSITION.START,
	}
end

---@param input SmartMotionInput
---@param rules table
---@return SmartMotionMotionState
function M.new(input, rules)
	local plan = {}
	for field, value in pairs(rules) do
		if not INPUT_FIELDS[field] then
			plan[field] = value
		elseif input[field] == nil then
			input[field] = value
		end
	end

	return setmetatable({
		input = input,
		plan = plan,
		result = new_result(),
		-- Where labels are drawn, until they are cleared
		affected_buffers = {},
	}, MotionState)
end

--- A state without a registered motion, for actions that find their own targets.
---@param rules? table
---@return SmartMotionMotionState
function M.create_motion_state(rules)
	return M.new({}, vim.tbl_extend("force", M.default_rules(), rules or {}))
end

--- Rules with some of them replaced. `motion` can name only the parts that change.
---@param rules table
---@param changes table
---@return table
function M.merge_changes(rules, changes)
	local merged = vim.tbl_extend("force", rules, changes)
	if changes.motion then
		merged.motion = vim.tbl_extend("force", rules.motion or {}, changes.motion)
	end
	return merged
end

--- Go on with other rules. For what the engine finds out on the way, `.` does not keep it.
---@param motion_state SmartMotionMotionState
---@param changes table
function M.set_rules(motion_state, changes)
	motion_state.plan = M.merge_changes(motion_state.plan, changes)
end

--- Go on with other rules because the user asked for it. `.` uses them again.
---@param motion_state SmartMotionMotionState
---@param changes table
function M.change(motion_state, changes)
	motion_state.input.changes = M.merge_changes(motion_state.input.changes or {}, changes)
	M.set_rules(motion_state, changes)
end

--- How many labels have one and two characters.
---@param target_count integer
---@param total_keys integer
---@return integer singles
---@return integer doubles
---@return integer sacrificed Keys that only start a label of two characters
function M.count_labels(target_count, total_keys)
	if target_count <= total_keys then
		return target_count, 0, 0
	end

	-- A key that starts a two-key label can't also be a label of its own. The second key is one of these keys too
	local sacrificed = 0
	while sacrificed < total_keys and total_keys - sacrificed + sacrificed ^ 2 < target_count do
		sacrificed = sacrificed + 1
	end

	local singles = total_keys - sacrificed
	return singles, target_count - singles, sacrificed
end

---@param motion_state SmartMotionMotionState
---@param total_keys integer
function M.set_label_counts(motion_state, total_keys)
	local singles, doubles, sacrificed = M.count_labels(motion_state.jump_target_count, total_keys)
	motion_state.single_label_count = singles
	motion_state.double_label_count = doubles
	motion_state.sacrificed_keys_count = sacrificed
end

--- Counts the targets that were found, and the labels they need. Labels of an earlier search are gone.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
function M.finalize_motion_state(ctx, cfg, motion_state)
	motion_state.jump_target_count = #motion_state.jump_targets
	motion_state.assigned_hint_labels = {}
	M.set_label_counts(motion_state, motion_state.total_keys)
end

--- Start over with finding targets. What was typed and the rules stay.
---@param motion_state SmartMotionMotionState
function M.reset(motion_state)
	motion_state.result = new_result()
end

return M
