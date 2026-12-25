--- What a key does while searching. Shared by the extractors that search for typed text.
local consts = require("smart-motion.consts")
local input = require("smart-motion.core.input")

local EXIT_TYPE = consts.EXIT_TYPE

---@param motion_state SmartMotionMotionState
---@param key string
---@return string? next_step
return function(_, _, motion_state, key)
	local text = motion_state.search_text or ""

	if key == input.ESC then
		return EXIT_TYPE.EARLY_EXIT
	end

	if key == input.ENTER then
		return text == "" and EXIT_TYPE.EARLY_EXIT or EXIT_TYPE.CONTINUE_TO_SELECTION
	end

	if input.is_backspace(key) then
		motion_state.search_text = vim.fn.strcharpart(text, 0, vim.fn.strchars(text) - 1)
		return
	end

	motion_state.search_text = text .. key
	if motion_state.num_of_char and vim.fn.strchars(motion_state.search_text) >= motion_state.num_of_char then
		return EXIT_TYPE.CONTINUE_TO_SELECTION
	end
end
