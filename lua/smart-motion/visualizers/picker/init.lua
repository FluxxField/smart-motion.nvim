--- Shows the targets in the picker the user has, and runs the action on the one they pick.
local entries = require("smart-motion.visualizers.entries")
local EXIT_TYPE = require("smart-motion.consts").EXIT_TYPE

---@class SmartMotionPicker
---@field is_available fun(): boolean Can it be used
---@field is_enabled fun(): boolean Did the user choose it as their picker, as far as we can see
---@field open fun(entries: SmartMotionListEntry[], opts: { title: string, on_pick: fun(entry?: SmartMotionListEntry) })

---@class SmartMotion.visualizers.Picker: SmartMotionVisualizerModuleEntry
local M = {}

--- In the order they are tried
local PICKERS = { "snacks", "telescope", "fzf-lua", "select" }

---@param name string
---@return SmartMotionPicker
local function load(name)
	return require("smart-motion.visualizers.picker." .. name:gsub("%-", "_"))
end

---@param wanted? string One of PICKERS, or nil for the first one that is there
---@return SmartMotionPicker
local function choose(wanted)
	if wanted and vim.tbl_contains(PICKERS, wanted) and load(wanted).is_available() then
		return load(wanted)
	end
	for _, name in ipairs(PICKERS) do
		if load(name).is_enabled() then
			return load(name)
		end
	end
	return load("select")
end

--- Go on where the motion stopped to wait for the picker.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param target SmartMotionTarget
local function act(ctx, cfg, motion_state, target)
	if not vim.api.nvim_win_is_valid(ctx.winid) or not vim.api.nvim_buf_is_valid(target.metadata.bufnr) then
		return
	end
	vim.api.nvim_set_current_win(ctx.winid)
	-- Opening another window ended visual mode
	if ctx.mode:find("^[vV\22]") and not vim.api.nvim_get_mode().mode:find("^[vV\22]") then
		vim.cmd("normal! gv")
	end

	motion_state.selected_jump_target = target
	require("smart-motion.core.engine.exit").act(ctx, cfg, motion_state)
	require("smart-motion.utils").reset_motion(ctx, cfg, motion_state)
end

---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
function M.run(ctx, cfg, motion_state)
	local list = entries.get(ctx, motion_state)

	-- Once the motion is over, because that closes floating windows
	vim.schedule(function()
		if #list == 0 then
			return
		end
		choose(motion_state.picker or cfg.picker).open(list, {
			title = entries.title(motion_state),
			on_pick = function(entry)
				-- The picker is still closing its windows
				vim.schedule(function()
					if entry then
						act(ctx, cfg, motion_state, entry.target)
					end
				end)
			end,
		})
	end)

	return EXIT_TYPE.EARLY_EXIT
end

M.metadata = {
	label = "Picker Visualizer",
	description = "Shows the targets in a picker: snacks, Telescope, fzf-lua or vim.ui.select",
	motion_state = {
		dim_background = false,
		is_list = true,
	},
}

return M
