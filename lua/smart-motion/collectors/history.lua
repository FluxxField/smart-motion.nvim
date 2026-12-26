---@class SmartMotion.collectors.History: SmartMotionCollectorModuleEntry
local M = {}

--- Whether running the motion of an entry again is all that is done with it, so that it needs
--- no place in the buffer.
local function replays_only(motion_state)
	local motion = motion_state.motion
	return motion and motion.action == "run_motion" and motion.visualizer == "pass_through"
end

--- An entry as a target. Its fields stay, for `run_motion` and for filters.
---@param entry table
---@param range { start_pos: table, end_pos: table }
local function as_target(entry, range)
	return vim.tbl_extend("force", entry, {
		type = "history",
		text = entry.target.text,
		covered = entry.target.covered,
		start_pos = range.start_pos,
		end_pos = range.end_pos,
		-- A copy, as the pipeline adds the window and buffer to it
		metadata = vim.tbl_extend("force", {}, entry.metadata or {}),
	})
end

--- Yields the entries whose text is visible in the window, where it is now.
local function yield_visible(history, ctx)
	local name = vim.api.nvim_buf_get_name(ctx.bufnr)
	local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, -1, false)
	local top = vim.fn.line("w0", ctx.winid) - 1
	local bottom = vim.fn.line("w$", ctx.winid) - 1
	local seen = {}

	for _, entry in ipairs(history.entries) do
		local target = entry.target
		local is_here = target and target.start_pos
		if is_here and entry.filepath then
			is_here = entry.filepath == name
		elseif is_here then
			is_here = target.metadata and target.metadata.bufnr == ctx.bufnr
		end

		local range = is_here and history.locate(ctx.bufnr, entry, lines)
		if range and range.start_pos.row >= top and range.start_pos.row <= bottom then
			local place = range.start_pos.row .. ":" .. range.start_pos.col
			if not seen[place] then
				seen[place] = true
				coroutine.yield(as_target(entry, range))
			end
		end
	end
end

--- Collects the targets of earlier motions, newest first.
--- @return thread A coroutine generator yielding target-like objects
function M.run()
	local history = require("smart-motion.core.history")

	return coroutine.create(function(ctx, cfg, motion_state)
		if not replays_only(motion_state) then
			yield_visible(history, ctx)
			return
		end

		for _, entry in ipairs(history.entries) do
			coroutine.yield(as_target(entry, entry.target))
		end
	end)
end

M.metadata = {
	label = "Motion History Collector",
	description = "Collects entries from the smart-motion history",
	motion_state = {
		target_type = "history",
	},
}

return M
