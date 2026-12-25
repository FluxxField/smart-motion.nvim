--- Works out every rule of a motion before it runs.
---
--- Rules come from several places. This is the only file that merges them, always in this order,
--- where a later one wins:
---   1. defaults          state.create_motion_state
---   2. modules           what the collector, extractor, ... declare, in pipeline order
---   3. motion            the motion or operator itself, with its filetype override
---   4. mode              modes = { o = { ... } }
---   5. borrowed target   the motion or textobject after an operator (dw, di(), inside or around
---   6. count             the motion's with_count
---
--- Nothing here reads keys or changes the registries, so `.` can resolve the same request again.
local count = require("smart-motion.core.engine.count")
local filetype_dispatch = require("smart-motion.core.engine.filetype_dispatch")
local module_loader = require("smart-motion.utils.module_loader")
local state = require("smart-motion.core.state")
local consts = require("smart-motion.consts")

local M = {}

local MODULES = { "collector", "extractor", "modifier", "filter", "visualizer", "action" }

--- What an operator takes over from the motion or textobject after it. A motion's own action and
--- modifier are for using it alone: dw deletes, it does not jump.
local FROM_MOTION = { "collector", "extractor", "filter", "visualizer", "selection", "range" }
local FROM_TEXTOBJECT = { "collector", "extractor", "modifier", "filter", "visualizer" }

---@class SmartMotionRequest What the user asked for, before any rule is looked up
---@field motion SmartMotionMotionEntry
---@field motion_key string
---@field borrowed? table What key_resolver found after an operator
---@field count? integer
---@field multi_select_budget? number

---@param entry table A motion or textobject
---@return table
local function rules_of(entry)
	return entry.metadata and entry.metadata.motion_state or {}
end

--- A copy of a registered motion, changed for the current filetype.
---@param ctx SmartMotionContext
---@param entry SmartMotionMotionEntry
---@return SmartMotionMotionEntry
local function for_filetype(ctx, entry)
	local motion = vim.tbl_extend("force", {}, entry)
	filetype_dispatch.apply(ctx, { motion = motion })
	return motion
end

---@param motion SmartMotionMotionEntry
---@param from table
---@param keys string[]
local function take(motion, from, keys)
	for _, key in ipairs(keys) do
		motion[key] = from[key] or motion[key]
	end
end

--- Take over the parts of what follows an operator.
---@param ctx SmartMotionContext
---@param motion SmartMotionMotionEntry
---@param borrowed table
---@return table[] rules
local function borrow(ctx, motion, borrowed)
	local by_key = { target_type = consts.TARGET_TYPES_BY_KEY[borrowed.motion_key] }

	if borrowed.composable then
		local other = for_filetype(ctx, borrowed.composable)
		take(motion, other, FROM_MOTION)
		if other.override_action then
			motion.action = other.action or motion.action
		end
		return { by_key, rules_of(other), { textobject_key = borrowed.textobject_key } }
	end

	local textobject = borrowed.textobject
	take(motion, textobject, FROM_TEXTOBJECT)

	-- What inside or around changes, which can include the collector and extractor
	local scope = vim.tbl_extend("force", {}, textobject[borrowed.textobject_key] or textobject[textobject.default or "around"] or {})
	motion.collector = scope._collector_override or motion.collector
	motion.extractor = scope._extractor_override or motion.extractor
	scope._collector_override, scope._extractor_override = nil, nil

	return { by_key, rules_of(textobject), scope }
end

---@param ctx SmartMotionContext
---@param motion SmartMotionMotionEntry
---@return table
local function rules_for_mode(ctx, motion)
	local per_mode = motion.per_mode_motion_state or {}
	-- "no" is operator-pending, and keymaps call it "o"
	local mode = ctx.mode:find("o") and "o" or ctx.mode:sub(1, 1)
	return per_mode[mode] or per_mode[ctx.mode] or {}
end

---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param request SmartMotionRequest
---@return SmartMotionMotionState
function M.run(ctx, cfg, request)
	local motion = for_filetype(ctx, request.motion)
	local rules = { rules_of(motion), rules_for_mode(ctx, motion) }
	if request.borrowed then
		vim.list_extend(rules, borrow(ctx, motion, request.borrowed))
	end

	-- An operator has no extractor until it borrows one
	local names = vim.tbl_filter(function(key)
		return key ~= "extractor" or motion.extractor or not motion.infer
	end, MODULES)
	local modules = module_loader.get_modules(ctx, cfg, { motion = motion }, names)

	local motion_state = state.create_motion_state()
	for _, name in ipairs(names) do
		motion_state = vim.tbl_deep_extend("force", motion_state, rules_of(modules[name] or {}))
	end
	for _, layer in ipairs(rules) do
		motion_state = vim.tbl_deep_extend("force", motion_state, layer)
	end

	motion_state.motion = motion
	motion_state.motion_key = request.motion_key
	motion_state.request = request
	motion_state.count = request.count
	motion_state.multi_select_budget = request.multi_select_budget

	-- After an operator the count belongs to the motion: d3w counts words
	local counted = motion
	if motion.infer then
		counted = request.borrowed and request.borrowed.composable
	end
	if counted and not request.multi_select_budget then
		count.apply(ctx, motion_state, counted)
	end

	return motion_state
end

return M
