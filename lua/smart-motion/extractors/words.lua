local log = require("smart-motion.core.log")
local consts = require("smart-motion.consts")
local matches = require("smart-motion.utils.matches")

local WORD_PATTERN = consts.WORD_PATTERN
local TARGET_TYPES = consts.TARGET_TYPES
local EXIT_TYPE = consts.EXIT_TYPE

---@class SmartMotionWordMatch
---@field text string
---@field start_pos integer  -- column start (0-based)
---@field end_pos integer    -- column end (exclusive)

---@class SmartMotion.extractors.Words: SmartMotionStepModule
local M = {}

--- Splits a match where Vim's `w` would stop inside it, such as between Japanese scripts.
--- The pattern cannot see those borders, and ASCII text has none.
---@param text string
---@param start_col integer
---@return SmartMotionWordMatch[]
local function split_by_class(text, start_col)
	local words = {}
	local last_class

	for char in vim.gsplit(vim.fn.substitute(text, [[.\zs]], "\n", "g"), "\n", { trimempty = true }) do
		local class = vim.fn.charclass(char)
		if class == last_class then
			words[#words].text = words[#words].text .. char
			words[#words].end_pos = words[#words].end_pos + #char
		else
			table.insert(words, { text = char, start_pos = start_col, end_pos = start_col + #char })
		end
		start_col = start_col + #char
		last_class = class
	end

	return words
end

--- The words of a line, split like the motion's targets are.
---@param line string
---@param pattern? string The motion's word_pattern
---@return SmartMotionWordMatch[]
function M.words_in(line, pattern)
	local words = {}
	for text, start_col, end_col in matches(line, pattern or WORD_PATTERN) do
		if pattern or not text:find("[\128-\255]") then
			table.insert(words, { text = text, start_pos = start_col, end_pos = end_col })
		else
			vim.list_extend(words, split_by_class(text, start_col))
		end
	end
	return words
end

--- Extracts words from one line of the collector.
--- @return thread Coroutine yielding SmartMotionTarget
function M.run(ctx, cfg, motion_state, data)
	return coroutine.create(function()
		local line_text, line_number = data.text, data.line_number

		local function yield_word(text, start_col, end_col)
			coroutine.yield({
				text = text,
				start_pos = { row = line_number, col = start_col },
				end_pos = { row = line_number, col = end_col },
				type = TARGET_TYPES.WORDS,
				metadata = data.metadata,
			})
		end

		-- With word_separator, a word takes the separator to the next one, or else the one before it
		local separator = motion_state.word_separator
		local function with_separator(text, start_col, end_col)
			local after = vim.fn.matchstr(line_text:sub(end_col + 1), [[^\%(]] .. separator .. [[\)\+\ze\k]])
			local before = ""
			if after == "" then
				before = vim.fn.matchstr(line_text:sub(1, start_col), [[\k\zs\%(]] .. separator .. [[\)\+$]])
			end
			return before .. text .. after, start_col - #before, end_col + #after
		end

		if line_text == "" and motion_state.empty_line_is_word then
			yield_word("", 0, 0)
		end

		for _, word in ipairs(M.words_in(line_text, motion_state.word_pattern)) do
			if separator then
				yield_word(with_separator(word.text, word.start_pos, word.end_pos))
			else
				yield_word(word.text, word.start_pos, word.end_pos)
			end
		end
	end)
end

M.metadata = {
	label = "Word Extractor",
	description = "Extracts words to generate targets from collector",
	motion_state = {
		target_type = "words",
	},
}

return M
