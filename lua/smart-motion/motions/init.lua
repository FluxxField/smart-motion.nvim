local engine = require("smart-motion.core.engine")
local utils = require("smart-motion.utils")
local log = require("smart-motion.core.log")

--- @type SmartMotionMotionRegistry
local motions = require("smart-motion.core.registry")("motions")

--- Fields that every motion pipeline must contain
local REQUIRED_FIELDS = { "collector", "visualizer" }

local error_label = "[Motion Registry] "

--- Validate a motion before registering it
--- @param name string
--- @param motion SmartMotionMotionEntry
--- @return boolean
function motions._validate_motion_entry(name, motion)
	local registries = require("smart-motion.core.registries"):get()
	local error_name = "Module '" .. name .. "': "

	if not utils.is_non_empty_string(name) then
		log.error(error_label .. error_name .. "Motion must have a non-empty name.")
		return false
	end

	for _, field in ipairs(REQUIRED_FIELDS) do
		local module_name = motion[field]
		if not utils.is_non_empty_string(module_name) then
			log.error("[Motion Registry] Motion '" .. name .. "' pipeline must specify '" .. field .. "'.")
			return false
		end

		local registry = registries[field .. "s"]
		if not registry.get_by_name(module_name) then
			log.error(
				"[Motion Registry] Motion '" .. name .. "' references unknown " .. field .. ": '" .. module_name .. "'"
			)
			return false
		end
	end

	return true
end

--- Register a motion with validation and keybinding logic
--- @param name string
--- @param motion SmartMotionMotionEntry
--- @param opts
function motions.register_motion(name, motion, opts)
	opts = opts or {}

	if not motions._validate_motion_entry(name, motion) then
		log.error(error_label .. " Registration aborted: " .. name)
		return
	end

	motion.name = name
	motion.trigger_key = motion.trigger_key or name
	motion.action_key = motion.action_key or motion.trigger_key
	motion.metadata = motion.metadata or {}
	motion.metadata.label = motion.metadata.label or name:gsub("^%l", string.upper)
	motion.metadata.description = motion.metadata.description or ("SmartMotion: " .. motion.metadata.label)
	motion.metadata.motion_state = motion.metadata.motion_state or {}

	motions.by_name[name] = motion
	motions.by_key[motion.trigger_key] = motion

	-- Parse modes table: array entries are plain modes, string-keyed entries are
	-- modes with per-mode motion_state overrides (e.g. o = { exclude_target = true })
	local modes_input = motion.modes or { "n" }
	local flat_modes = {}
	local per_mode_motion_state = {}

	for _, mode in ipairs(modes_input) do
		table.insert(flat_modes, mode)
	end
	for k, v in pairs(modes_input) do
		if type(k) == "string" then
			table.insert(flat_modes, k)
			per_mode_motion_state[k] = v
		end
	end

	if next(per_mode_motion_state) then
		motion.per_mode_motion_state = per_mode_motion_state
	end

	if motion.map then
		local desc = motion.metadata.label

		for _, mode in ipairs(flat_modes) do
			local handler = function()
				local count = vim.v.count
				local cfg = require("smart-motion.config").validated

				-- Resolve multi_select config: per-motion override > global
				local ms_cfg = (motion.metadata and motion.metadata.motion_state
					and motion.metadata.motion_state.multi_select)
					or (cfg and cfg.multi_select)
				local ms_enabled = ms_cfg and ms_cfg.enabled

				if ms_enabled and count > 0 then
					engine.run(motion.trigger_key, { multi_select_budget = count, count = count })
					return
				elseif ms_enabled and count == 0 and ms_cfg.unlimited_on_zero then
					engine.run(motion.trigger_key, { multi_select_budget = math.huge })
					return
				end

				if count > 0 and motion.count_passthrough and cfg and cfg.count_behavior == "native" then
					local keys = count .. motion.trigger_key
					vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "n", false)
					return
				end

				engine.run(motion.trigger_key, { count = count > 0 and count or nil })
			end

			if package.loaded["which-key"] then
				local wk = require("which-key")
				wk.add({ motion.trigger_key, desc = desc, mode = mode })
			end

			local ok, err = pcall(
				vim.keymap.set,
				mode,
				motion.trigger_key,
				handler,
				vim.tbl_deep_extend("force", {
					desc = desc,
					noremap = true,
					silent = true,
				}, opts)
			)

			if not ok then
				require("smart-motion.core.log").error(
					"Failed to register motion keymap '" .. motion.trigger_key .. "': " .. err
				)
			end
		end
	end
end

--- Register multiple motions
--- @param tbl table<string, SmartMotionMotionEntry>
--- @param opts? { override?: boolean }
function motions.register_many_motions(tbl, opts)
	opts = opts or {}
	for name, motion in pairs(tbl) do
		if not opts.override and motions.by_name[name] then
			require("smart-motion.core.log").warn("Skipping already-registered motion: " .. name)
		else
			motions.register_motion(name, motion)
		end
	end
end

--- Map a registered motion to its trigger key for the given modes
--- @param name string
--- @param motion_opts SmartMotionMotionEntry
--- @param opts table
function motions.map_motion(name, motion_opts, opts)
	motion_opts = motion_opts or {}
	opts = opts or {}
	local registries = require("smart-motion.core.registries"):get()
	local motion = registries.motions.by_name[name]

	if not motion then
		log.error("Tried to map unregistered motion: " .. name)
		return
	end

	local modes = motion_opts.modes or motion.modes or { "n" }
	local desc = motion_opts.description or motion.metadata and motion.metadata.label or name
	local trigger_key = motion.trigger_key or name

	local handler = function()
		engine.run(trigger_key)
	end

	if opts.which_key ~= false and package.loaded["which-key"] then
		local wk = require("which-key")
		for _, mode in ipairs(modes) do
			wk.add({ { trigger_key, desc = desc, mode = mode } })
		end
	end

	for _, mode in ipairs(modes) do
		local ok, err = pcall(
			vim.keymap.set,
			mode,
			trigger_key,
			handler,
			vim.tbl_deep_extend("force", {
				desc = desc,
				noremap = true,
				silent = true,
			}, opts)
		)

		if not ok then
			log.error("Failed to register keymap for motion '" .. name .. "' (" .. trigger_key .. "): " .. err)
		end
	end
end

--- Check if any composable motion has a trigger_key starting with the given prefix
--- (but is longer than the prefix itself).
--- @param prefix string
--- @return boolean
function motions.has_composable_with_prefix(prefix)
	for _, motion in pairs(motions.by_key) do
		if motion.composable and motion.trigger_key ~= prefix
			and vim.startswith(motion.trigger_key, prefix) then
			return true
		end
	end
	return false
end

--- Get a composable motion by its exact trigger_key.
--- @param key string
--- @return SmartMotionMotionEntry|nil
function motions.get_composable_by_key(key)
	local motion = motions.by_key[key]
	if motion and motion.composable then
		return motion
	end
	return nil
end

-- =============================================================================
-- Textobject Registry
-- =============================================================================
-- Textobjects are targets that work with i/a prefixes (e.g., "f" for function,
-- "(" for parens). They live in a separate registry from composable motions so
-- the same key can mean different things in different contexts:
--   f composable = 2-char find
--   f textobject = function (treesitter)
--
-- Each textobject declares pipeline components (collector, extractor, etc.) and
-- motion_state overrides for each prefix via `inside`, `around`, and optionally
-- `surround` fields. These are plain motion_state fragments.
-- =============================================================================

--- @type table<string, SmartMotionTextobjectEntry>
motions.textobjects = {}

--- Register a textobject by key.
--- @param key string Single character key (e.g., "(", "f", "a")
--- @param entry SmartMotionTextobjectEntry
function motions.register_textobject(key, entry)
	if not utils.is_non_empty_string(key) then
		log.error("[Textobject Registry] Textobject must have a non-empty key.")
		return
	end

	entry.key = key
	entry.metadata = entry.metadata or {}
	entry.metadata.label = entry.metadata.label or key
	entry.metadata.motion_state = entry.metadata.motion_state or {}
	entry.inside = entry.inside or {}
	entry.around = entry.around or {}
	entry.default = entry.default or "around"

	motions.textobjects[key] = entry
end

--- Register multiple textobjects.
--- @param tbl table<string, SmartMotionTextobjectEntry>
--- @param opts? { override?: boolean }
function motions.register_many_textobjects(tbl, opts)
	opts = opts or {}
	for key, entry in pairs(tbl) do
		if not opts.override and motions.textobjects[key] then
			log.warn("[Textobject Registry] Skipping already-registered textobject: " .. key)
		else
			motions.register_textobject(key, entry)
		end
	end
end

--- Get a textobject by key.
--- @param key string
--- @return SmartMotionTextobjectEntry|nil
function motions.get_textobject(key)
	return motions.textobjects[key]
end

--- Check if a textobject is registered for the given key.
--- @param key string
--- @return boolean
function motions.has_textobject(key)
	return motions.textobjects[key] ~= nil
end

return motions
