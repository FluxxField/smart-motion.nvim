local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

-- lua/smart-motion/types.lua is what editors complete from. Nothing runs it, so nothing else would
-- notice when it does not match the code anymore.

local T = MiniTest.new_set({ hooks = { post_case = helpers.cleanup } })

local TYPES = vim.fn.readfile("lua/smart-motion/types.lua")

--- The fields of a class, by name.
---@param class string
---@return table<string, string>
local function fields(class)
	local found, inside = {}, false
	for _, line in ipairs(TYPES) do
		local name = line:match("^%-%-%-@class ([%w_.]+)")
		if name then
			inside = name == class
		elseif inside then
			local field, rest = line:match("^%-%-%-@field ([%w_]+)%??%s+(.*)$")
			if field then
				found[field] = rest
			end
		end
	end
	return found
end

--- The strings an alias can be.
---@param alias string
---@return string[]
local function strings(alias)
	for _, line in ipairs(TYPES) do
		local rest = line:match("^%-%-%-@alias " .. vim.pesc(alias) .. " (.*)$")
		if rest then
			local found = {}
			for quote, text in rest:gmatch("([\"'])(.-)%1") do
				table.insert(found, text ~= "" and text or quote)
			end
			return found
		end
	end
	return {}
end

---@param expected string[]
---@param actual string[]
local function same(expected, actual)
	table.sort(expected)
	table.sort(actual)
	expect.equality(actual, expected)
end

for _, class in ipairs({ "SmartMotionConfig", "SmartMotionValidConfig" }) do
	T[class .. " has every setting"] = function()
		same(vim.tbl_keys(require("smart-motion.config").defaults), vim.tbl_keys(fields(class)))
	end
end

T["the presets are all there"] = function()
	local presets = {}
	for name, value in pairs(require("smart-motion.presets")) do
		if type(value) == "function" and not vim.startswith(name, "_") then
			table.insert(presets, name)
		end
	end
	same(presets, vim.tbl_keys(fields("SmartMotionPresets")))
end

local ALIASES = {
	collectors = "SmartMotionCollectorName",
	extractors = "SmartMotionExtractorName",
	modifiers = "SmartMotionModifierName",
	filters = "SmartMotionFilterName",
	visualizers = "SmartMotionVisualizerName",
	actions = "SmartMotionActionName",
	selection_handlers = "SmartMotionSelectionHandlerName",
	ranges = "SmartMotionRangeName",
}

for registry, alias in pairs(ALIASES) do
	T["the names of the " .. registry .. " are all there"] = function()
		same(vim.tbl_keys(require("smart-motion." .. registry).by_name), strings(alias))
	end
end

-- Every rule that a preset or a module sets must be one that editors know
T["the rules of presets and modules are all there"] = function()
	local all = {}
	for name in pairs(fields("SmartMotionPresets")) do
		all[name] = true
	end
	helpers.setup_plugin({ presets = all })

	local known, unknown = fields("SmartMotionOptions"), {}
	local function check(where, options)
		for option in pairs(options or {}) do
			if not known[option] then
				table.insert(unknown, where .. ": " .. option)
			end
		end
	end
	for registry in pairs(ALIASES) do
		for name, module in pairs(require("smart-motion." .. registry).by_name) do
			check(name, module.metadata and module.metadata.motion_state)
		end
	end
	local motions = require("smart-motion.motions")
	for _, entries in ipairs({ motions.by_name, motions.textobjects }) do
		for name, entry in pairs(entries) do
			check(name, entry.options)
			for _, case in pairs(entry.when) do
				check(name, type(case) == "table" and case.options)
			end
		end
	end
	expect.equality(unknown, {})
end

-- The keys of a preset, as the types name them, can all be turned off. That is what they are for
T["every key in the types is one of its preset"] = function()
	local wrong = {}
	for preset, type_of_keys in pairs(fields("SmartMotionPresets")) do
		local alias = type_of_keys:match("SmartMotionPresetKey%.%w+")
		local asked = {}
		local overrides = setmetatable({}, {
			__index = function(_, key)
				asked[key] = true
			end,
		})
		helpers.setup_plugin()
		require("smart-motion.presets")[preset](overrides)
		for _, key in ipairs(strings(alias)) do
			if not asked[key] then
				table.insert(wrong, preset .. ": " .. key .. " is not a key of it")
			end
			asked[key] = nil
		end
		for key in pairs(asked) do
			if type(key) == "string" and preset ~= "misc" then
				table.insert(wrong, preset .. ": " .. key .. " is missing")
			end
		end
	end
	expect.equality(wrong, {})
end

return T
