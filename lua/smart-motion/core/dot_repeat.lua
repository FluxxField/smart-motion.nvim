--- Makes `.` repeat the last change made through SmartMotion.
---
--- `.` itself stays Vim's own, so it keeps working for every other change.
---   Edits (dw, dt)         After the edit, `g@l` runs once with an operatorfunc that does nothing.
---                          To Vim that is now the last change, and `.` calls the operatorfunc again.
---   Edits that go on in    Vim forgets an operatorfunc when insert mode starts, so its own `c` makes
---   insert mode (cw, ct)   the change, with M.select as the motion. `.` repeats both and the text typed.
local log = require("smart-motion.core.log")
local module_loader = require("smart-motion.utils.module_loader")
local registers = require("smart-motion.utils.registers")
local state = require("smart-motion.core.state")
local targets = require("smart-motion.core.targets")
local visual = require("smart-motion.utils.visual")

local OPERATORFUNC = "v:lua.require'smart-motion.core.dot_repeat'.operatorfunc"
local SELECT_KEYS = "<Cmd>lua require('smart-motion.core.dot_repeat').select()<CR>"

local REGISTER_KEYS = "<Cmd>lua require('smart-motion.core.dot_repeat').register_now()<CR>"

local M = {}

---@class SmartMotionLastChange
---@field input SmartMotionInput
---@field before_cursor? boolean Side of the cursor the target was on, for ranges that start at the cursor
---@field nth? integer Which target on that side it was, counting from the cursor

--- What `.` repeats. Nil when the last change cannot be found again.
---@type SmartMotionLastChange?
local last_change = nil

--- Range for the `c` that was just fed. A repeat has none and looks for its own.
---@type SmartMotionRange?
local fed_range = nil

local registering = false

--- Describe a change by how to find its target again, not by where the target was.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionLastChange?
local function describe(ctx, motion_state)
	-- Several targets, or a range grown by hand, cannot be found again
	if motion_state.selected_jump_targets or motion_state.is_expanded_range then
		return nil
	end

	local change = { input = motion_state.input }

	-- A count is selected again the same way, like d3w or d2t)
	if motion_state.count_select then
		return change
	end

	-- dt and df work on everything from the cursor to the target. Remember which match it was.
	if motion_state.exclude_target or motion_state.cursor_to_target then
		local target = motion_state.selected_jump_target
		change.before_cursor = targets.is_before_cursor(ctx, target)

		for i, candidate in ipairs(targets.on_side(ctx, motion_state, change.before_cursor)) do
			if vim.deep_equal(candidate.start_pos, target.start_pos) then
				change.nth = i
			end
		end

		if not change.nth then
			return nil
		end
	end

	return change
end

--- Make SmartMotion's operatorfunc the last change Vim knows about.
---@param typed_register? string
local function register(typed_register)
	local first, last, view = vim.fn.getpos("'["), vim.fn.getpos("']"), vim.fn.winsaveview()

	vim.go.operatorfunc = OPERATORFUNC
	registering = true
	local ok, err = pcall(function()
		vim.cmd("noautocmd normal! " .. registers.prefix(typed_register) .. "g@l")
	end)
	registering = false
	if not ok then
		log.debug("Could not register the change for `.`: " .. tostring(err))
	end

	vim.fn.setpos("'[", first)
	vim.fn.setpos("']", last)
	vim.fn.winrestview(view)
end

--- Run an action, and if it changes text make `.` repeat it.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param action SmartMotionActionModuleEntry
function M.run_action(ctx, cfg, motion_state, action)
	local bufnr = motion_state.selected_jump_target.metadata.bufnr
	local change = describe(ctx, motion_state)
	local before = vim.api.nvim_buf_get_changedtick(bufnr)

	action.run(ctx, cfg, motion_state)

	if fed_range then
		last_change = change
	elseif vim.api.nvim_buf_get_changedtick(bufnr) ~= before then
		last_change = change
		register(ctx.register)
	end
end

---@type string?
local register_to_use = nil

--- Make a change that went on in insert mode the last one again. Vim repeats only the typing by itself.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
function M.register_after_insert(ctx, motion_state)
	if last_change and last_change.input == motion_state.input then
		register_to_use = ctx.register
		-- Vim takes back what an autocommand does to `.`, so this has to be a key, ahead of the next ones
		vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(REGISTER_KEYS, true, false, true), "in", false)
	end
end

function M.register_now()
	register(register_to_use)
end

--- Find what the last change applies to at the current cursor position.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param change SmartMotionLastChange
---@return SmartMotionTarget?
local function find_target(ctx, cfg, motion_state, change)
	if motion_state.count_select then
		require("smart-motion.core.engine.pipeline").run(ctx, cfg, motion_state)
		require("smart-motion.core.selection").run(ctx, cfg, motion_state)
		return motion_state.selected_jump_target
	end

	require("smart-motion.core.engine.pipeline").run(ctx, cfg, motion_state)

	if change.nth then
		return targets.on_side(ctx, motion_state, change.before_cursor or false)[change.nth]
	end

	return targets.get_target_at_cursor(ctx, cfg, motion_state)
end

--- Set up the last change again for the current cursor position.
---@return SmartMotionContext?, SmartMotionValidConfig?, SmartMotionMotionState?
local function resolve_again()
	if not last_change then
		return
	end

	local ctx, cfg = require("smart-motion.utils").prepare_motion()
	if not ctx or not cfg then
		return
	end

	-- A count before `.` replaces the one in the change, and stays for the next `.`
	local input = last_change.input
	if vim.v.count > 0 and input.count then
		input.count = vim.v.count
	end
	input.is_searching_mode = false
	input.is_repeating = true

	local motion_state = require("smart-motion.core.engine.resolve").run(ctx, cfg, input)
	-- `.` changes text at the cursor, also when the labels were in several windows
	state.set_rules(motion_state, { multi_window = false })

	motion_state.selected_jump_target = find_target(ctx, cfg, motion_state, last_change) --[[@as SmartMotionTarget]]
	if motion_state.selected_jump_target then
		return ctx, cfg, motion_state
	end
end

--- Called by Vim: once from register(), then for every `.`
function M.operatorfunc()
	if registering then
		return
	end

	local ctx, cfg, motion_state = resolve_again()
	if motion_state then
		module_loader.get_module(ctx, cfg, motion_state, "action").run(ctx, cfg, motion_state)
	end
end

---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
---@return SmartMotionRange
local function change_range(ctx, motion_state)
	return require("smart-motion.ranges").resolve(ctx, motion_state)
end

--- Change the selected target with Vim's own `c`, ahead of keys the user has already typed.
---@param ctx SmartMotionContext
---@param motion_state SmartMotionMotionState
function M.feed_change(ctx, motion_state)
	fed_range = change_range(ctx, motion_state)
	local keys = vim.api.nvim_replace_termcodes("c" .. SELECT_KEYS, true, false, true)
	vim.api.nvim_feedkeys(registers.prefix(ctx.register) .. keys, "ni", false)
end

--- Put the registers back once `c` has deleted the space below, which is not text the user had.
local function keep_registers()
	local unnamed = vim.fn.getreginfo('"').points_to or "0"
	local saved = { ["-"] = vim.fn.getreginfo("-"), [unnamed] = vim.fn.getreginfo(unnamed) }

	vim.api.nvim_create_autocmd("InsertEnter", {
		once = true,
		callback = function()
			for name, info in pairs(saved) do
				vim.fn.setreg(name, info)
			end
		end,
	})
end

--- The motion for that `c`: selects the range. Called by Vim for the change and for every `.`
function M.select()
	local range = fed_range
	fed_range = nil

	if not range then
		local ctx, _, motion_state = resolve_again()
		range = ctx and motion_state and change_range(ctx, motion_state)
	end

	if not range then
		-- Only an error cancels the `c`, and with it the text Vim would type. Vim shows one from error()
		-- with a stack trace, and `echoerr` does not cancel.
		vim.api.nvim_echo({ { "SmartMotion: nothing to repeat here" } }, true, { err = true })
		return
	end

	local start_pos, end_pos = range.start_pos, range.end_pos

	if range.linewise then
		visual.select(start_pos, end_pos, { linewise = true })
		return
	end

	-- `c` needs something to select, so give an empty range (ci( on "()") a space to replace
	if vim.deep_equal(start_pos, end_pos) and vim.bo.modifiable then
		keep_registers()
		vim.api.nvim_buf_set_text(0, start_pos.row, start_pos.col, start_pos.row, start_pos.col, { " " })
		end_pos = { row = start_pos.row, col = start_pos.col + 1 }
	end

	visual.select(start_pos, end_pos, { inclusive = range.inclusive })

	-- A count can also mean everything before an empty line, with the line break
	if end_pos.col == 0 and range.ends_on_line_before then
		vim.cmd("normal! $")
	end
end

return M
