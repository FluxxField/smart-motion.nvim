--- Fuzzy search extractor: finds fuzzy matches as user types.
local consts = require("smart-motion.consts")
local fuzzy = require("smart-motion.core.fuzzy")
local search_input = require("smart-motion.extractors.search_input")

local TARGET_TYPES = consts.TARGET_TYPES

---@class SmartMotion.extractors.FuzzySearch: SmartMotionStepModule
local M = {}

M.on_key = search_input

function M.run(ctx, cfg, motion_state, data)
	return coroutine.create(function()
		local text, line_number = data.text, data.line_number
		local search_text = motion_state.search_text

		if not search_text or #search_text == 0 then
			return
		end

		-- Determine case sensitivity based on vim settings
		local ignorecase = vim.o.ignorecase
		local smartcase = vim.o.smartcase
		local case_sensitive = not ignorecase
		if smartcase and search_text:match("[A-Z]") then
			case_sensitive = true
		end

		-- Find fuzzy matches in this line
		local matches = fuzzy.find_matches_in_line(search_text, text, case_sensitive)

		for _, match in ipairs(matches) do
			coroutine.yield({
				text = match.text,
				start_pos = { row = line_number, col = match.start_col },
				end_pos = { row = line_number, col = match.end_col },
				type = TARGET_TYPES.SEARCH,
				metadata = vim.tbl_extend("force", data.metadata or {}, {
					fuzzy_score = match.score,
					fuzzy_positions = match.positions,
				}),
			})
		end
	end)
end

M.metadata = {
	label = "Fuzzy Search Extractor",
	description = "Finds fuzzy matches as the user types, ranking by match quality",
	motion_state = {
		last_search_text = nil,
		search_text = "",
		is_searching_mode = true,
		should_show_prefix = true,
		timeout_after_input = true,
		target_type = "words",
		sort_by = "fuzzy_score",
		sort_descending = true, -- Higher scores first
	},
}

return M
