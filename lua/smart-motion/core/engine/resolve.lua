--- Works out every rule of a motion before it runs.
---
--- Rules come from several places. This is the only file that merges them, always in this order,
--- where a later one wins:
---   1. defaults          state.default_rules
---   2. modules           what the collector, extractor, ... declare, in pipeline order
---   3. motion            the options of the motion or operator itself
---   4. borrowed target   the options of the motion or textobject after an operator (dw, di()
---   5. count             when.count of the motion the count belongs to
---   6. changes           what the user switched while picking, such as the direction
---
--- 3 and 4 each include what `when` changes: first for the filetype, then for the mode of a
--- motion or for inside and around of a textobject.
---
--- Nothing here reads keys or changes the registries, so `.` can resolve the same input again.
local count = require("smart-motion.core.engine.count")
local form = require("smart-motion.motions.form")
local module_loader = require("smart-motion.utils.module_loader")
local state = require("smart-motion.core.state")
local consts = require("smart-motion.consts")

local M = {}

local MODULES = { "collector", "extractor", "modifier", "filter", "visualizer", "action" }

--- What an operator takes over from what follows it. The action and modifier of a motion are for
--- using it alone: dw deletes, it does not jump.
local FROM_MOTION = { "collector", "extractor", "filter", "visualizer", "selection", "range" }
local FROM_TEXTOBJECT = { "collector", "extractor", "modifier", "filter", "visualizer", "selection", "range" }

---@class SmartMotionInput What the user typed, before any rule is looked up
---@field motion SmartMotionMotionEntry
---@field motion_key string
---@field borrowed? table What key_resolver found after an operator
---@field count? integer
---@field multi_select_budget? number
---@field search_text? string
---@field changes? table Rules the user changed while picking a target

--- Put the parts of `from` in the motion.
---@param motion SmartMotionMotionEntry
---@param from? table A motion, a textobject, or one of their cases
---@param parts string[] The ones it may change
---@return table[] rules Its options, for the list of what is merged later
local function take(motion, from, parts)
	if not from then
		return {}
	end
	for _, part in ipairs(parts) do
		motion[part] = from[part] or motion[part]
	end
	return { from.options }
end

---@param ctx SmartMotionContext
---@param entry table A motion or textobject
---@return SmartMotionCase?
local function filetype_case(ctx, entry)
	return (entry.when.filetype or {})[vim.bo[ctx.bufnr].filetype]
end

--- Take over the parts of what follows an operator.
---@param ctx SmartMotionContext
---@param motion SmartMotionMotionEntry
---@param borrowed table
---@return table[] rules
local function borrow(ctx, motion, borrowed)
	local entry = borrowed.composable or borrowed.textobject
	local parts, case = FROM_TEXTOBJECT, nil

	if borrowed.composable then
		parts = entry.override_action and vim.list_extend({ "action" }, FROM_MOTION) or FROM_MOTION
		-- ysiw is about any word, so it has no direction like ysw
		if borrowed.textobject_key then
			parts = vim.tbl_filter(function(part)
				return part ~= "filter"
			end, parts)
		end
	else
		case = entry.when[borrowed.textobject_key]
		if case == nil then
			case = entry.when[entry.default]
		end
	end

	local layers = { { target_type = consts.TARGET_TYPES_BY_KEY[borrowed.motion_key] } }
	vim.list_extend(layers, take(motion, entry, parts))
	vim.list_extend(layers, take(motion, filetype_case(ctx, entry), parts))
	vim.list_extend(layers, take(motion, case, parts))
	if borrowed.composable then
		table.insert(layers, { textobject_key = borrowed.textobject_key })
	end
	return layers
end

---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param input SmartMotionInput
---@return SmartMotionMotionState
function M.run(ctx, cfg, input)
	local motion = vim.tbl_extend("force", {}, input.motion)
	local layers = { motion.options }
	vim.list_extend(layers, take(motion, filetype_case(ctx, motion), form.PARTS))
	vim.list_extend(layers, take(motion, motion.when[form.mode_case(ctx.mode)], form.PARTS))
	if input.borrowed then
		vim.list_extend(layers, borrow(ctx, motion, input.borrowed))
	end

	-- After an operator the count belongs to the motion: d3w counts words, and d2i( pairs
	local counted, counted_parts = motion, form.PARTS
	local borrowed = input.borrowed or {}
	if borrowed.textobject then
		counted, counted_parts = borrowed.textobject, FROM_TEXTOBJECT
	elseif motion.infer then
		counted, counted_parts = not borrowed.textobject_key and borrowed.composable, FROM_MOTION
	end
	local case
	if counted and input.count and not input.multi_select_budget then
		case = count.case(ctx, motion, counted, input.count)
	end
	if case then
		motion.selection = nil
		take(motion, case, counted_parts)
	end

	-- An operator has no extractor until it borrows one
	local names = vim.tbl_filter(function(key)
		return key ~= "extractor" or motion.extractor or not motion.infer
	end, MODULES)
	local modules = module_loader.get_modules(ctx, cfg, { motion = motion }, names)

	local rules = state.default_rules()
	for _, name in ipairs(names) do
		local module = modules[name] or {}
		rules = vim.tbl_deep_extend("force", rules, module.metadata and module.metadata.motion_state or {})
	end
	for _, layer in ipairs(layers) do
		rules = vim.tbl_deep_extend("force", rules, layer)
	end
	if case then
		count.apply(rules, input.count)
		rules = vim.tbl_deep_extend("force", rules, case.options or {})
	end
	rules.motion, rules.motion_key, rules.count = motion, input.motion_key, input.count

	return state.new(input, state.merge_changes(rules, input.changes or {}))
end

return M
