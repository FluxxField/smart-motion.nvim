local input = require("smart-motion.core.input")
local key_help = require("smart-motion.core.key_help")

local M = {}

--- Resolution result types
M.RESOLVE_TYPE = {
	TEXTOBJECT = "textobject",
	COMPOSABLE = "composable",
	FALLBACK = "fallback",
}

--- Try to resolve the first char as a textobject prefix (i/a).
--- Reads the next char (blocking) and checks the textobject registry.
--- @param prefix_char string "i" or "a"
--- @param motions_reg table
--- @param with_composables boolean Whether a motion can follow too, like the w of ysiw
--- @return table|nil Resolve result, or nil if not a registered textobject
local function try_textobject_prefix(prefix_char, motions_reg, with_composables)
	local textobject_key = prefix_char == "i" and "inside" or "around"
	local target_char = key_help.read(textobject_key, function()
		local items = key_help.textobjects(textobject_key)
		return with_composables and vim.list_extend(items, key_help.composables(items)) or items
	end)
	if not target_char or target_char == input.ESC then
		return nil
	end

	local textobject = motions_reg.get_textobject(target_char, textobject_key)
	if textobject then
		return {
			type = M.RESOLVE_TYPE.TEXTOBJECT,
			motion_key = target_char,
			textobject_key = textobject_key,
			textobject = textobject,
		}
	end

	-- Not a registered textobject — return as fallback so infer can feed
	-- the full sequence (e.g. "iG") back to vim for native handling.
	return {
		type = M.RESOLVE_TYPE.FALLBACK,
		motion_key = prefix_char .. target_char,
		target_char = target_char,
	}
end

--- Try to resolve the first char as a textobject target directly.
--- Used when the operator pre-sets textobject_key (e.g., ds/cs set "surround").
--- @param char string
--- @param textobject_key string
--- @param motions_reg table
--- @return table|nil Resolve result, or nil if not a registered textobject
local function try_direct_textobject(char, textobject_key, motions_reg)
	local textobject = motions_reg.get_textobject(char, textobject_key)
	if textobject then
		return {
			type = M.RESOLVE_TYPE.TEXTOBJECT,
			motion_key = char,
			textobject_key = textobject_key,
			textobject = textobject,
		}
	end
	return nil
end

--- Resolve a composable motion using multi-char resolution with timeoutlen.
--- @param first_char string
--- @param motions_reg table
--- @return table|nil Resolve result (composable or fallback), or nil when cancelled
local function resolve_composable(first_char, motions_reg)
	local motion_key = first_char
	local target_motion = motions_reg.get_composable_by_key(motion_key)

	while motions_reg.has_composable_with_prefix(motion_key) do
		local next_char, timed_out = input.read_within(vim.o.timeoutlen)
		if timed_out then
			break -- Use the current match
		end
		if not next_char or next_char == input.ESC then
			return nil
		end

		local longer_key = motion_key .. next_char
		local longer_match = motions_reg.get_composable_by_key(longer_key)

		if longer_match or motions_reg.has_composable_with_prefix(longer_key) then
			motion_key = longer_key
			target_motion = longer_match or target_motion
		else
			-- It belongs to what comes next, like the text after df
			input.put_back(next_char)
			break
		end
	end

	if target_motion then
		return {
			type = M.RESOLVE_TYPE.COMPOSABLE,
			motion_key = motion_key,
			composable = target_motion,
		}
	end

	return {
		type = M.RESOLVE_TYPE.FALLBACK,
		motion_key = motion_key,
	}
end

--- Resolve the motion after an operator in infer context.
---
--- Resolution priority:
---   0. The line_key of the operator stands for the whole line.
---   1. If motion_state.textobject_key is pre-set (ds/cs operators), look up
---      first char directly in textobject registry.
---   2. If first char is "i" or "a", read next char and look up in textobject
---      registry. If not found, return fallback for native vim handling.
---   3. Otherwise, resolve as composable motion using multi-char resolution
---      with timeoutlen.
---
--- @param motion_state SmartMotionMotionState
--- @param first_char string
--- @return table|nil result with fields: type, motion_key, textobject_key?, textobject?, composable?
local function resolve_motion(motion_state, first_char)
	local motions_reg = require("smart-motion.motions")

	-- The whole line, like yss. Before the rest, because s can also be a motion.
	if motion_state.line_key == first_char then
		return { type = M.RESOLVE_TYPE.FALLBACK, motion_key = first_char, is_line = true }
	end

	-- Priority 1: Operator pre-set textobject_key (ds/cs operators)
	if motion_state.textobject_key then
		local result = try_direct_textobject(first_char, motion_state.textobject_key, motions_reg)
		if result then
			return result
		end
		-- Not a textobject — fall through to composable/fallback
	end

	-- Priority 2: i/a textobject prefix (only if operator hasn't pre-set textobject_key)
	if not motion_state.textobject_key and (first_char == "i" or first_char == "a") then
		local result = try_textobject_prefix(first_char, motions_reg, motion_state.ia_resolve_composable)
		if not result then
			return nil -- ESC/error
		end

		if result.type == M.RESOLVE_TYPE.TEXTOBJECT then
			return result
		end

		-- Not a textobject. For standard operators (d/y/c), fall back to native vim.
		-- For operators that opt in (e.g. ys), try composable resolution instead.
		if motion_state.ia_resolve_composable and result.target_char then
			local composable_result = resolve_composable(result.target_char, motions_reg)
			if composable_result and composable_result.type == M.RESOLVE_TYPE.FALLBACK then
				-- One of Vim's own, like iW
				composable_result.motion_key = first_char .. composable_result.motion_key
			elseif composable_result then
				composable_result.textobject_key = first_char == "i" and "inside" or "around"
			end
			return composable_result
		end

		return result
	end

	-- Priority 3: Composable motion resolution
	return resolve_composable(first_char, motions_reg)
end

--- @param motion_state SmartMotionMotionState
--- @return SmartMotionKeyHelpItem[]
local function next_keys(motion_state)
	if motion_state.textobject_key then
		return key_help.textobjects(motion_state.textobject_key)
	end

	local items = {
		{ key = "i", label = "inside" },
		{ key = "a", label = "around" },
		{ key = motion_state.line_key or motion_state.motion.trigger_key, label = "the line" },
	}
	return vim.list_extend(items, key_help.composables(items))
end

--- Read the keys after an operator: an optional count, then a motion or textobject.
--- @param motion_state SmartMotionMotionState
--- @return table|nil result from resolve_motion, plus count? (e.g. 3 for "d3w")
function M.resolve(motion_state)
	local function read()
		return key_help.read(motion_state.motion.trigger_key, function()
			return next_keys(motion_state)
		end)
	end
	local char = read()

	-- A leading 0 is a motion (d0), so a count starts with 1-9
	local digits = ""
	while char and char:match(digits == "" and "^[1-9]$" or "^%d$") do
		digits = digits .. char
		char = read()
	end

	if not char or char == input.ESC then
		return nil -- ESC cancels
	end

	local result = resolve_motion(motion_state, char)
	if result then
		result.count = tonumber(digits)
	end
	return result
end

return M
