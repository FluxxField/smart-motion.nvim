local exit = require("smart-motion.core.events.exit")
local consts = require("smart-motion.consts")
local targets = require("smart-motion.core.targets")
local state = require("smart-motion.core.state")
local module_loader = require("smart-motion.utils.module_loader")

local EXIT_TYPE = consts.EXIT_TYPE

local M = {}

--- Creates a multi-window collector that runs the base collector for each visible window.
--- @param collector table The collector module
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
--- @return thread A coroutine generator yielding items from all windows
local function create_multi_window_collector(collector, ctx, cfg, motion_state)
	return coroutine.create(function(ctx_arg, cfg_arg, motion_state_arg)
		for _, win in ipairs(ctx_arg.windows) do
			local sub_ctx = vim.tbl_extend("force", ctx_arg, {
				bufnr = win.bufnr,
				winid = win.winid,
				cursor_line = win.cursor_line,
				cursor_col = win.cursor_col,
				last_line = win.last_line,
			})

			local gen = collector.run()
			if not gen then
				goto continue
			end

			-- First resume passes context to the collector coroutine
			local ok, item = exit.safe(coroutine.resume(gen, sub_ctx, cfg_arg, motion_state_arg))
			if not ok then
				goto continue
			end

			while item do
				-- Inject per-window metadata so targets know which window they came from
				item.metadata = item.metadata or {}
				item.metadata.bufnr = win.bufnr
				item.metadata.winid = win.winid

				coroutine.yield(item)

				ok, item = exit.safe(coroutine.resume(gen, sub_ctx, cfg_arg, motion_state_arg))
				if not ok then
					break
				end
			end

			::continue::
		end
	end)
end

local function run(ctx, cfg, motion_state)
	local modules =
		module_loader.get_modules(ctx, cfg, motion_state, { "collector", "extractor", "modifier", "filter" })

	local collector_generator
	if
		motion_state.multi_window
		and ctx.windows
		and #ctx.windows > 1
		and not require("smart-motion.core.operator_pending").is_waiting(ctx)
	then
		collector_generator = create_multi_window_collector(modules.collector, ctx, cfg, motion_state)
	else
		collector_generator = modules.collector.run()
	end

	local generator = collector_generator
	for _, name in ipairs({ "extractor", "modifier", "filter" }) do
		generator = generator and modules[name].run(generator)
	end
	if not generator then
		return EXIT_TYPE.EARLY_EXIT
	end

	local next_step = targets.get_targets(ctx, cfg, motion_state, generator)
	if not next_step then
		state.finalize_motion_state(ctx, cfg, motion_state)
	end
	return next_step
end

--- Runs collector, extractor, modifier and filter, and stores the targets in motion_state.
--- @param ctx SmartMotionContext
--- @param cfg SmartMotionValidConfig
--- @param motion_state SmartMotionMotionState
--- @return string? next_step When a module decided it, instead of the engine
function M.run(ctx, cfg, motion_state)
	return exit.step_from(function()
		return run(ctx, cfg, motion_state)
	end)
end

return M
