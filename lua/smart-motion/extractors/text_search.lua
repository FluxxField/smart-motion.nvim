local consts = require("smart-motion.consts")
local matches = require("smart-motion.utils.matches")
local search_input = require("smart-motion.extractors.search_input")

local TARGET_TYPES = consts.TARGET_TYPES

---@class SmartMotion.extractors.TextSearch: SmartMotionStepModule
local M = {}

M.on_key = search_input

--- Finds the searched text in a line.
---@param ctx SmartMotionContext
---@param cfg SmartMotionValidConfig
---@param motion_state SmartMotionMotionState
---@param data SmartMotionLineData
---@return thread Coroutine yielding targets
function M.run(ctx, cfg, motion_state, data)
	return coroutine.create(function()
		local text, line_number = data.text, data.line_number

		for match, start_col, end_col in matches(text, "\\V" .. vim.fn.escape(motion_state.search_text, "\\")) do
			coroutine.yield({
				text = match,
				start_pos = { row = line_number, col = start_col },
				end_pos = { row = line_number, col = end_col },
				type = TARGET_TYPES.SEARCH,
				metadata = data.metadata,
			})
		end
	end)
end

M.metadata = {
	label = "Text Search Extractor",
	description = "Extracts searched text to generate targets from collector",
	motion_state = {
		last_search_text = nil,
		search_text = "",
		is_searching_mode = true,
		should_show_prefix = true,
		timeout_after_input = true,
		target_type = "words",
	},
}

return M
