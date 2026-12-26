local log = require("smart-motion.core.log")
local highlight = require("smart-motion.core.highlight")
local consts = require("smart-motion.consts")
local state = require("smart-motion.core.state")
local input = require("smart-motion.core.input")

local HINT_POSITION = consts.HINT_POSITION
local DIRECTION = consts.DIRECTION

---@type SmartMotionRegistry<SmartMotionSelectionHandlerEntry>
local selection_handlers = require("smart-motion.core.registry")("selection_handlers")

--- Re-renders all assigned hint labels using the current motion_state.
--- Follows the same clear→dim→apply→redraw pattern as highlight.filter_double_hints.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
local function rerender_hints(ctx, cfg, motion_state)
	highlight.clear(ctx, cfg, motion_state)
	highlight.dim_background(ctx, cfg, motion_state)

	highlight.draw_labels(ctx, cfg, motion_state)
	vim.cmd("redraw")
end

---@type table<string, SmartMotionSelectionHandlerEntry>
local handler_entries = {
	select_by_label = {
		run = function(ctx, cfg, motion_state)
			-- Searches already show labels while typing. Those leave out keys that could continue
			-- the search, so drawing them again would change what the user is looking at.
			if vim.tbl_isempty(motion_state.assigned_hint_labels) then
				local visualizer =
					require("smart-motion.utils.module_loader").get_module(ctx, cfg, motion_state, "visualizer")
				if not visualizer or not visualizer.run then
					return true
				end
				visualizer.run(ctx, cfg, motion_state)
			end

			require("smart-motion.core.selection").wait_for_hint_selection(ctx, cfg, motion_state)
			return true
		end,
		metadata = {
			label = "Select By Label",
			description = "Shows labels and waits for one. The default for every motion",
		},
	},

	select_nth = {
		run = function(ctx, cfg, motion_state)
			return require("smart-motion.core.targets").select_by_count(ctx, motion_state) or true
		end,
		metadata = {
			label = "Select Nth",
			description = "Selects the target a count asks for, counting away from the cursor",
		},
	},

	select_enclosing = {
		run = function(ctx, cfg, motion_state)
			require("smart-motion.core.targets").select_enclosing(ctx, motion_state)
			return true
		end,
		metadata = {
			label = "Select Enclosing",
			description = "Selects the target around the cursor that a count asks for, counting from the smallest",
		},
	},

	select_first = {
		run = function(ctx, cfg, motion_state)
			-- Without one in this window, the first of all targets is already selected
			motion_state.selected_jump_target = require("smart-motion.core.targets").get_closest_target(
				ctx,
				motion_state
			) or motion_state.selected_jump_target
			return true
		end,
		metadata = {
			label = "Select First",
			description = "Selects the target the cursor is in, or else the closest one",
		},
	},

	select_last = {
		run = function(ctx, cfg, motion_state)
			local targets = motion_state.jump_targets
			if targets and #targets > 0 then
				motion_state.selected_jump_target = targets[#targets]
			end
			return true
		end,
		metadata = {
			label = "Select Last",
			description = "Selects the last (furthest) target during label selection",
		},
	},

	toggle_hint_position = {
		run = function(ctx, cfg, motion_state)
			-- Flip between start and end
			local at_start = motion_state.hint_position == HINT_POSITION.START
			state.change(motion_state, { hint_position = at_start and HINT_POSITION.END or HINT_POSITION.START })

			log.debug("Toggled hint_position to " .. motion_state.hint_position)
			rerender_hints(ctx, cfg, motion_state)

			-- Return false to stay in selection loop (wait for next keypress)
			return false
		end,
		metadata = {
			label = "Toggle Hint Position",
			description = "Toggles hint labels between start and end of targets",
		},
	},

	toggle_direction = {
		run = function(ctx, cfg, motion_state)
			local forward = motion_state.direction == DIRECTION.AFTER_CURSOR
			local changes = { direction = forward and DIRECTION.BEFORE_CURSOR or DIRECTION.AFTER_CURSOR }

			-- Swap the directional filter so the pipeline collects targets
			-- in the new direction. Filter names follow the pattern:
			--   *_after_cursor  <->  *_before_cursor
			local filter = motion_state.motion.filter
			if filter and filter:find("after_cursor") then
				changes.motion = { filter = (filter:gsub("after_cursor", "before_cursor")) }
			elseif filter and filter:find("before_cursor") then
				changes.motion = { filter = (filter:gsub("before_cursor", "after_cursor")) }
			end
			state.change(motion_state, changes)

			log.debug("Toggled direction to " .. motion_state.direction .. " (filter: " .. tostring(motion_state.motion.filter) .. ")")
			return "rerun"
		end,
		metadata = {
			label = "Toggle Direction",
			description = "Flips search direction (forward/backward) and re-runs pipeline",
		},
	},

	toggle_multi_window = {
		run = function(ctx, cfg, motion_state)
			state.change(motion_state, { multi_window = not motion_state.multi_window })
			log.debug("Toggled multi_window to " .. tostring(motion_state.multi_window))
			return "rerun"
		end,
		metadata = {
			label = "Toggle Multi-Window",
			description = "Toggles between single and multi-window target collection",
		},
	},

	expand_search_scope = {
		run = function(ctx, cfg, motion_state)
			local max = vim.api.nvim_buf_line_count(ctx.bufnr)
			state.change(motion_state, { max_lines = math.min(motion_state.max_lines * 2, max) })
			log.debug("Expanded search scope to " .. motion_state.max_lines .. " lines")
			return "rerun"
		end,
		metadata = {
			label = "Expand Search Scope",
			description = "Doubles the search scope (max_lines) and re-runs pipeline",
		},
	},

	multi_select = {
		run = function(ctx, cfg, motion_state)
			local key = require("smart-motion.core.expansion").run(ctx, cfg, motion_state, { picking = true })
			-- Enter only ends the picking. Any other key is for the action or the next command.
			if key and key ~= input.ENTER then
				input.put_back(key, { remap = true })
			end
			return true
		end,
		metadata = {
			label = "Multi Select",
			description = "Enter multi-select mode: pick multiple targets with labels, confirm with Enter",
		},
	},
}

selection_handlers.register_many(handler_entries)

return selection_handlers
