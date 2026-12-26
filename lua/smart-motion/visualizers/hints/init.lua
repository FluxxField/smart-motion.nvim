--- Module for hint generation and assignment.
local config = require("smart-motion.config")
local expansion = require("smart-motion.core.expansion")
local highlight = require("smart-motion.core.highlight")
local label_conflict = require("smart-motion.core.label_conflict")
local log = require("smart-motion.core.log")
local state = require("smart-motion.core.state")
local target_utils = require("smart-motion.core.targets")
local operator_pending = require("smart-motion.core.operator_pending")

---@class SmartMotion.visualizers.Hints: SmartMotionVisualizerModuleEntry
local M = {}

--- Generates hint labels based on motion state.
-- Uses single-character labels first, and double-character labels if needed.
-- If there are more targets than labels, uses all available labels (graceful fallback).
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@return string[] Final ordered list of hint labels.
function M.generate_hint_labels(ctx, cfg, motion_state)
	if type(cfg.keys) ~= "table" or #cfg.keys == 0 then
		log.error("generate_hint_labels received invalid base_keys in cfg")
		return {}
	end

	local single_label_count = motion_state.single_label_count
	local double_label_count = motion_state.double_label_count

	local singles = vim.list_slice(cfg.keys, 1, single_label_count)
	local doubles = {}

	if double_label_count > 0 then
		local double_base = vim.list_slice(cfg.keys, single_label_count + 1)

		for _, first in ipairs(double_base) do
			for _, second in ipairs(double_base) do
				table.insert(doubles, first .. second)

				if #doubles >= double_label_count then
					break
				end
			end

			if #doubles >= double_label_count then
				break
			end
		end

		if #doubles < double_label_count then
			log.debug(
				string.format(
					"Needed %d double labels, but only generated %d! Label pool may be incomplete.",
					double_label_count or 0,
					#doubles or 0
				)
			)
		end
	end

	local final_labels = vim.list_extend(singles, doubles)

	log.debug(string.format("Generated %d labels (singles: %d, doubles: %d)", #final_labels, #singles, #doubles))

	motion_state.hint_labels = final_labels

	return final_labels
end

--- Generates, assigns and applies labels in a single pass.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local targets = motion_state.jump_targets or {}

	if #targets == 0 then
		log.debug("hints: not targets, exiting")
		return
	end

	if motion_state.sort_by then
		local sort_by_key = motion_state.sort_by
		local descending = motion_state.sort_descending == true

		table.sort(targets, function(a, b)
			local a_weight = a.metadata and a.metadata[sort_by_key] or math.huge
			local b_weight = b.metadata and b.metadata[sort_by_key] or math.huge

			if descending then
				return a_weight > b_weight
			else
				return a_weight < b_weight
			end
		end)
	end

	-- Apply per-motion label customization (label_keys / exclude_label_keys).
	-- skip_label_keys have their own meaning, so they cannot be labels either.
	local exclude_label_keys = (motion_state.exclude_label_keys or "") .. (motion_state.skip_label_keys or "")
	exclude_label_keys = exclude_label_keys .. expansion.reserved_keys(cfg, motion_state)
	local effective_cfg = cfg
	if motion_state.label_keys then
		local custom_keys = vim.list.unique(config.split_chars(motion_state.label_keys))
		if #custom_keys > 0 then
			effective_cfg = vim.tbl_extend("force", {}, cfg)
			effective_cfg.keys = custom_keys
			state.set_label_counts(motion_state, #custom_keys)
		end
	end
	if exclude_label_keys ~= "" then
		local exclude_set = {}
		for _, char in ipairs(config.split_chars(exclude_label_keys)) do
			exclude_set[vim.fn.tolower(char)] = true
		end
		local filtered_keys = vim.tbl_filter(function(key)
			return not exclude_set[vim.fn.tolower(key)]
		end, effective_cfg.keys)
		if #filtered_keys < #effective_cfg.keys then
			if effective_cfg == cfg then
				effective_cfg = vim.tbl_extend("force", {}, cfg)
			end
			effective_cfg.keys = filtered_keys
			state.set_label_counts(motion_state, #filtered_keys)
		end
	end

	-- No labels that can be the next character of the search. After the search too, or the labels would change
	-- while the user reads them.
	if motion_state.search_text and #motion_state.search_text > 0 then
		local filtered_keys = label_conflict.filter_conflicting_labels(effective_cfg.keys, targets, ctx.bufnr)
		if #filtered_keys < #effective_cfg.keys then
			if effective_cfg == cfg then
				effective_cfg = vim.tbl_extend("force", {}, cfg)
			end
			effective_cfg.keys = filtered_keys
			state.set_label_counts(motion_state, #filtered_keys)
		end
	end

	-- Don't use the motion key as a label when pressing it again does something: dww takes the target at the
	-- cursor, and jj moves one step
	local is_step_key = motion_state.jump_on_other_keys
		and (motion_state.search_text or "") == ""
		and not operator_pending.is_waiting(ctx)
	if (target_utils.has_quick_action(motion_state) or is_step_key) and motion_state.motion_key then
		-- A motion key of several characters matches no label
		local motion_key_lower = vim.fn.tolower(motion_state.motion_key)
		local filtered_keys = vim.tbl_filter(function(key)
			return vim.fn.tolower(key) ~= motion_key_lower
		end, effective_cfg.keys)
		if #filtered_keys < #effective_cfg.keys then
			if effective_cfg == cfg then
				effective_cfg = vim.tbl_extend("force", {}, cfg)
			end
			effective_cfg.keys = filtered_keys
			state.set_label_counts(motion_state, #filtered_keys)
		end
	end

	local label_pool = M.generate_hint_labels(ctx, effective_cfg, motion_state)

	if #targets > #label_pool then
		log.debug(string.format("Only %d labels available, but %d targets found", #label_pool, #targets))
	end

	highlight.clear(ctx, cfg, motion_state)
	highlight.dim_background(ctx, cfg, motion_state)

	for index, target in ipairs(targets) do
		local label = label_pool[index]

		if not label or not target then
			break
		end

		local chars = config.split_chars(label)
		if #chars == 1 then
			highlight.apply_single_hint_label(ctx, cfg, motion_state, target, label)
			motion_state.assigned_hint_labels[label] = { target = target, is_single_prefix = true }
		elseif #chars == 2 then
			highlight.apply_double_hint_label(ctx, cfg, motion_state, target, label)
			motion_state.assigned_hint_labels[label] = { target = target }
			motion_state.assigned_hint_labels[chars[1]] = { is_double_prefix = true }
		else
			log.error("Unexpected hint length for label: '" .. label .. "'")
		end
	end

	vim.cmd("redraw")
end

return M
