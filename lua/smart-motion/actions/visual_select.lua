--- Selects without a motion: `gs` from one word to another, `gS` the syntax at the cursor.
--- Both can grow, and `gs` can pick several pieces. One piece ends in visual mode.
local consts = require("smart-motion.consts")
local expansion = require("smart-motion.core.expansion")
local highlight = require("smart-motion.core.highlight")
local input = require("smart-motion.core.input")
local key_help = require("smart-motion.core.key_help")
local matches = require("smart-motion.utils.matches")
local state = require("smart-motion.core.state")

-- What the keys of visual mode do to several pieces
local ACTIONS = {
	d = "delete",
	x = "delete",
	y = "yank",
	c = "change",
	s = "change",
	S = "surround_add",
}

local LABELS = { delete = "delete", yank = "yank", change = "change", surround_add = "surround" }

local M = {}

---@return SmartMotionKeyHelpItem[]
local function action_keys()
	local items = {}
	for key, action in pairs(ACTIONS) do
		table.insert(items, { key = key, label = LABELS[action] })
	end
	return key_help.sort(items)
end

--- Collects word targets across visible lines in all windows.
---@param ctx SmartMotionContext
---@return table[]
function M._collect_word_targets(ctx)
	local targets = {}
	local pattern = consts.WORD_PATTERN

	for _, win in ipairs(ctx.windows) do
		local winid = win.winid
		local bufnr = win.bufnr

		if not vim.api.nvim_buf_is_valid(bufnr) then
			goto continue
		end

		local top_line = vim.fn.line("w0", winid) - 1
		local bottom_line = vim.fn.line("w$", winid) - 1
		local lines = vim.api.nvim_buf_get_lines(bufnr, top_line, bottom_line + 1, false)

		for i, line_text in ipairs(lines) do
			local line_number = top_line + i - 1

			for match, start_col, end_col in matches(line_text, pattern) do
				table.insert(targets, {
					text = match,
					start_pos = { row = line_number, col = start_col },
					end_pos = { row = line_number, col = end_col },
					type = "words",
					metadata = { bufnr = bufnr, winid = winid },
				})
			end
		end

		::continue::
	end

	return targets
end

--- Select a piece in visual mode, and go on with the key that ended the growing.
---@param target Target
---@param key string
local function select_in_visual_mode(target, key)
	-- An empty line has no character to end on
	local last = { row = target.end_pos.row, col = math.max(target.end_pos.col - 1, 0) }
	vim.api.nvim_win_set_cursor(0, { target.start_pos.row + 1, target.start_pos.col })
	vim.cmd("normal! v")
	vim.api.nvim_win_set_cursor(0, { last.row + 1, last.col })

	if key ~= input.ENTER then
		input.put_back(key, { remap = true })
	end
end

--- Run the action of an operator key on several pieces. Vim can only select one.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState
---@param key string
local function run_action(ctx, cfg, motion_state, key)
	local actions = require("smart-motion.core.registries"):get().actions
	local name = ACTIONS[key]
	if name then
		motion_state.resolved_action_name = name
		require("smart-motion.core.multi_action").run(ctx, cfg, motion_state, actions.get_by_name(name))
	else
		vim.notify("SmartMotion: several pieces take d, c, y or S", vim.log.levels.WARN)
	end
end

--- Let the user grow what is selected, and then do something with it.
---@param ctx SmartMotionContext
---@param cfg SmartMotionConfig
---@param motion_state SmartMotionMotionState With a selected target
---@param opts? { stretching?: boolean }
function M.grow(ctx, cfg, motion_state, opts)
	local key = input.ENTER
	if not motion_state.selected_jump_targets then
		key = expansion.run(ctx, cfg, motion_state, opts) or key
	end
	local target = motion_state.selected_jump_target
	if not target then
		return
	end

	if target.metadata.winid ~= vim.api.nvim_get_current_win() then
		vim.api.nvim_set_current_win(target.metadata.winid)
	end
	if not motion_state.selected_jump_targets then
		return select_in_visual_mode(target, key)
	end

	motion_state.affected_buffers[target.metadata.bufnr] = true
	for _, piece in ipairs(motion_state.selected_jump_targets) do
		vim.api.nvim_buf_set_extmark(piece.metadata.bufnr, consts.ns_id, piece.start_pos.row, piece.start_pos.col, {
			end_row = piece.end_pos.row,
			end_col = piece.end_pos.col,
			hl_group = "SmartMotionSelected",
		})
	end
	vim.cmd("redraw")
	while key == input.ENTER do
		key = key_help.read("selected", action_keys) or input.ESC
	end
	highlight.clear(ctx, cfg, motion_state)
	if key ~= input.ESC then
		run_action(ctx, cfg, motion_state, key)
	end
end

--- Pick a word, and then another one to select up to there.
function M.run()
	local cfg = require("smart-motion.config").validated
	if not cfg then
		return
	end

	local ctx = require("smart-motion.core.context").get()
	local motion_state = state.create_motion_state({ multi_window = true, expansion_enabled = true })
	motion_state.jump_targets = M._collect_word_targets(ctx)
	if #motion_state.jump_targets == 0 then
		return
	end

	state.finalize_motion_state(ctx, cfg, motion_state)
	require("smart-motion.visualizers.hints").run(ctx, cfg, motion_state)
	require("smart-motion.core.selection").wait_for_hint_selection(ctx, cfg, motion_state)
	highlight.clear(ctx, cfg, motion_state)

	if motion_state.selected_jump_target then
		M.grow(ctx, cfg, motion_state, { stretching = true })
	end
end

return M
