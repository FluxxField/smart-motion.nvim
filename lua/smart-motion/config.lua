local log = require("smart-motion.core.log")
local consts = require("smart-motion.consts")

local FLOW_STATE_TIMEOUT_MS = consts.FLOW_STATE_TIMEOUT_MS
local HISTORY_MAX_SIZE = consts.HISTORY_MAX_SIZE
local PINS_MAX_SIZE = consts.PINS_MAX_SIZE

local M = {}

-- Default highlight group names
local default_highlight_groups = {
	hint = "SmartMotionHint",
	hint_dim = "SmartMotionHintDim",
	two_char_hint = "SmartMotionTwoCharHint",
	two_char_hint_dim = "SmartMotionTwoCharHintDim",
	dim = "SmartMotionDim",
	search_prefix = "SmartMotionSearchPrefix",
	search_prefix_dim = "SmartMotionSearchPrefixDim",
}

---@type SmartMotionConfig
M.defaults = {
	keys = "fjdksleirughtynm",
	use_background_highlights = false,
	highlight = default_highlight_groups,
	presets = {},
	flow_state_timeout_ms = FLOW_STATE_TIMEOUT_MS,
	dim_background = true,
	history_max_size = HISTORY_MAX_SIZE,
	auto_select_target = false,
	native_search = true,
	count_behavior = "target",
	open_folds_on_jump = true,
	save_to_jumplist = true,
	max_pins = PINS_MAX_SIZE,
	search_timeout_ms = 500,
	search_idle_timeout_ms = 2000,
	key_help_delay_ms = 500,
	yank_highlight_duration = 150,
	history_max_age_days = 30,
	selection_keys = {
		["<CR>"] = "select_first",
		["*"] = "multi_select",
	},
	expansion_keys = {
		["+"] = "expand_forward",
		["-"] = "expand_backward",
		v = "expand_to_label",
		[";"] = "expand_to_node",
		[","] = "shrink_to_node",
		["<BS>"] = "shrink",
		["*"] = "multi_select",
	},
	surround_pad = "opening",
	picker = "auto",
	multi_select = {
		enabled = false,
		unlimited_on_zero = false,
	},
}

--- The settings of the last setup(). There are none before it.
---@type SmartMotionValidConfig
M.validated = nil

--- The characters of a string, which can be more than one byte each.
---@param str string
---@return string[]
function M.split_chars(str)
	return vim.fn.split(str, "\\zs")
end

--- A key the way keytrans() writes it, which is what pressed keys are compared with.
---@param key string
---@return string
local function normalize_key(key)
	return vim.fn.keytrans(vim.api.nvim_replace_termcodes(key, true, true, true))
end

--- `selection_keys` or `expansion_keys` with normalized keys. Anything else is returned as it is.
---@param map any
---@return any
local function normalize_keys(map)
	if type(map) ~= "table" then
		return map
	end
	local result = {}
	for key, action in pairs(map) do
		result[type(key) == "string" and normalize_key(key) or key] = action
	end
	return result
end

--- Validates user configuration and applies defaults where needed.
---@param user_config? SmartMotionConfig
---@return SmartMotionValidConfig
function M.validate(user_config)
	log.debug("Validating SmartMotion configuration")

	if user_config and type(user_config) ~= "table" then
		log.error("User config must be a table or nil (got: " .. type(user_config) .. ")")
		error("smart-motion: Invalid user config provided")
	end

	-- Normalized before the merge, so that a key of the user replaces the default written otherwise
	local user = vim.tbl_extend("force", {}, user_config or {})
	user.selection_keys = normalize_keys(user.selection_keys)
	user.expansion_keys = normalize_keys(user.expansion_keys)

	---@type table<string, any>
	local config = vim.tbl_deep_extend("force", vim.deepcopy(M.defaults), user)

	-- Validate & Convert keys to table of characters
	if type(config.keys) ~= "string" or #config.keys == 0 then
		log.error("`keys` must be a non-empty string of characters (got: " .. tostring(config.keys) .. ")")
		error("smart-motion: `keys` must be a non-empty string")
	end

	config.keys = vim.list.unique(M.split_chars(config.keys))

	-- Make highlight optional and defensive
	config.highlight = config.highlight or {}

	-- Fill in any missing highlights with defaults
	for key, default_group in pairs(default_highlight_groups) do
		if config.highlight[key] == nil then
			config.highlight[key] = default_group
		end
	end

	-- Validate all highlights
	for key, value in pairs(config.highlight) do
		if type(value) ~= "string" and type(value) ~= "table" then
			log.error(
				"`highlight."
					.. key
					.. "` must be a string (group name) or a table (color definition), got: "
					.. type(value)
			)
			error("smart-motion: `highlight." .. key .. "` must be a string or table")
		end
	end

	--
	-- Validate presets
	--
	if config.presets ~= nil and type(config.presets) ~= "table" then
		log.error("`presets` must be a table with named keys, got: " .. type(config.presets))
		error("smart-motion: `presets` must be a table")
	end

	for preset_name, value in pairs(config.presets or {}) do
		if type(value) ~= "boolean" and type(value) ~= "table" then
			log.error(
				"Preset '"
					.. preset_name
					.. "' must be true, false, or a table (list of keys to exclude), got: "
					.. type(value)
			)
			error("smart-motion: Invalid value for preset '" .. preset_name .. "'")
		end

		if type(value) == "table" then
			for i, excluded_key in ipairs(value) do
				if type(excluded_key) ~= "string" then
					log.error(
						"Preset '"
							.. preset_name
							.. "' has an invalid exclude key at index "
							.. i
							.. ": expected string, got "
							.. type(excluded_key)
					)
					error("smart-motion: All excluded keys for preset '" .. preset_name .. "' must be strings")
				end
			end
		end
	end

	--
	-- Validate flow_state_timeout_ms
	--
	if config.flow_state_timeout_ms == nil or type(config.flow_state_timeout_ms) ~= "number" then
		config.flow_state_timeout_ms = FLOW_STATE_TIMEOUT_MS
	end

	--
	-- Validate dim_background (supports deprecated disable_dim_background)
	--
	if config.disable_dim_background ~= nil then
		log.warn("'disable_dim_background' is deprecated, use 'dim_background' instead")
		if config.dim_background == nil or config.dim_background == M.defaults.dim_background then
			config.dim_background = not config.disable_dim_background
		end
		config.disable_dim_background = nil
	end
	if config.dim_background == nil or type(config.dim_background) ~= "boolean" then
		config.dim_background = true
	end

	--
	-- Validate history_max_size
	--
	if config.history_max_size == nil or type(config.history_max_size) ~= "number" then
		config.history_max_size = HISTORY_MAX_SIZE
	end

	--
	-- Validate auto_select_target
	--
	if config.auto_select_target == nil or type(config.auto_select_target) ~= "boolean" then
		config.auto_select_target = false
	end

	--
	-- Validate native_search
	--
	if config.native_search == nil or type(config.native_search) ~= "boolean" then
		config.native_search = true
	end

	--
	-- Validate count_behavior
	--
	if config.count_behavior ~= "target" and config.count_behavior ~= "native" then
		config.count_behavior = "target"
	end

	--
	-- Validate open_folds_on_jump
	--
	if config.open_folds_on_jump == nil or type(config.open_folds_on_jump) ~= "boolean" then
		config.open_folds_on_jump = true
	end

	--
	-- Validate save_to_jumplist
	--
	if config.save_to_jumplist == nil or type(config.save_to_jumplist) ~= "boolean" then
		config.save_to_jumplist = true
	end

	--
	-- Validate max_pins
	--
	if config.max_pins == nil or type(config.max_pins) ~= "number" or config.max_pins < 1 then
		config.max_pins = PINS_MAX_SIZE
	end

	--
	-- Validate search_timeout_ms
	--
	if config.search_timeout_ms == nil or type(config.search_timeout_ms) ~= "number" or config.search_timeout_ms < 0 then
		config.search_timeout_ms = 500
	end

	--
	-- Validate search_idle_timeout_ms
	--
	if config.search_idle_timeout_ms == nil or type(config.search_idle_timeout_ms) ~= "number" or config.search_idle_timeout_ms < 0 then
		config.search_idle_timeout_ms = 2000
	end

	--
	-- Validate key_help_delay_ms (false: never show the list)
	--
	local help_delay = config.key_help_delay_ms
	if help_delay ~= false and (type(help_delay) ~= "number" or help_delay < 0) then
		config.key_help_delay_ms = M.defaults.key_help_delay_ms
	end

	--
	-- Validate yank_highlight_duration
	--
	if config.yank_highlight_duration == nil or type(config.yank_highlight_duration) ~= "number" or config.yank_highlight_duration < 0 then
		config.yank_highlight_duration = 150
	end

	--
	-- Validate history_max_age_days
	--
	if config.history_max_age_days == nil or type(config.history_max_age_days) ~= "number" or config.history_max_age_days < 1 then
		config.history_max_age_days = 30
	end

	--
	-- Validate surround_pad
	--
	local valid_pad = { opening = true, closing = true }
	if config.surround_pad ~= false and not valid_pad[config.surround_pad] then
		config.surround_pad = "opening"
	end

	--
	-- Validate picker
	--
	if not vim.tbl_contains({ "auto", "snacks", "telescope", "fzf-lua", "select" }, config.picker) then
		config.picker = "auto"
	end

	--
	-- Validate multi_select
	--
	if config.multi_select == nil then
		config.multi_select = vim.deepcopy(M.defaults.multi_select)
	elseif type(config.multi_select) ~= "table" then
		log.warn("`multi_select` must be a table, got: " .. type(config.multi_select) .. ". Using defaults.")
		config.multi_select = vim.deepcopy(M.defaults.multi_select)
	else
		if config.multi_select.enabled == nil or type(config.multi_select.enabled) ~= "boolean" then
			config.multi_select.enabled = false
		end
		if config.multi_select.unlimited_on_zero == nil or type(config.multi_select.unlimited_on_zero) ~= "boolean" then
			config.multi_select.unlimited_on_zero = false
		end
	end

	--
	-- Validate expansion_keys
	--
	if config.expansion_keys ~= false then
		if config.expansion_keys ~= nil and type(config.expansion_keys) ~= "table" then
			config.expansion_keys = M.defaults.expansion_keys
		end

		if type(config.expansion_keys) == "table" then
			local validated_exp = {}
			for key, action in pairs(config.expansion_keys) do
				if type(key) == "string" and type(action) == "string" then
					validated_exp[key] = action
				end
			end
			config.expansion_keys = validated_exp
		end
	end

	--
	-- Validate selection_keys
	--
	if config.selection_keys ~= false then
		if config.selection_keys ~= nil and type(config.selection_keys) ~= "table" then
			config.selection_keys = M.defaults.selection_keys
		end

		if type(config.selection_keys) == "table" then
			local validated = {}
			for key, action in pairs(config.selection_keys) do
				if type(key) == "string" and type(action) == "string" then
					validated[key] = action
				elseif action ~= false then
					log.warn("selection_keys: skipping invalid entry (key=" .. tostring(key) .. ", action=" .. tostring(action) .. ")")
				end
			end
			config.selection_keys = validated
		end
	end

	M.validated = config --[[@as SmartMotionValidConfig]]

	return M.validated
end

return M
