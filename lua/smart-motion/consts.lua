--- @alias SmartMotionDirection "after_cursor" | "before_cursor" | "both"
--- @alias SmartMotionHintPosition "start" | "end"
--- @alias SmartMotionTargetType "words" | "lines" | "search" | "treesitter" | "pairs" | "history"
--- @alias SmartMotionSelectionMode "first" | "second"
--- @alias SmartMotionSearchExitType "early_exit" | "direct_hint" | "auto_select" | "continue_to_selection" | "continue_to_multi_selection" | "pipeline_exit"

---@class SmartMotionConsts
local M = {}

M.ns_id = vim.api.nvim_create_namespace("smart_motion")

M.highlights = {
	HintSingle = "SmartMotionHint",
	FirstChar = "SmartMotionFirstChar",
	SecondChar = "SmartMotionSecondChar",
	DimmedChar = "SmartMotionDimmedChar",
}

M.DIRECTION = {
	AFTER_CURSOR = "after_cursor",
	BEFORE_CURSOR = "before_cursor",
	BOTH = "both",
}

M.HINT_POSITION = {
	START = "start",
	END = "end",
}

M.TARGET_TYPES = {
	WORDS = "words",
	LINES = "lines",
	SEARCH = "search",
	TREESITTER = "treesitter",
	PAIRS = "pairs",
}

---@type table<string, SmartMotionTargetType>
M.TARGET_TYPES_BY_KEY = {
	w = "words",
	l = "lines",
	s = "search",
}

M.WORD_PATTERN = [[\k\+\|\%(\k\@!\S\)\+]]
M.KEYWORD_PATTERN = [[\k\+]]
M.BIG_WORD_PATTERN = [[[^ \t]\+]]
--- The parts of a name: HTTP in HTTPServer, then one word, capitals, digits, and letters without case
M.SUBWORD_PATTERN = table.concat({
	[=[\C[[:upper:]]\+\ze[[:upper:]][[:lower:]]]=],
	[=[[[:upper:]]\=[[:lower:]]\+]=],
	[=[[[:upper:]]\+]=],
	[[\d\+]],
	[=[\%(\k\&[^-_[:upper:][:lower:][:digit:]]\)\+]=],
}, [[\|]])

M.SELECTION_MODE = {
	FIRST = "first",
	SECOND = "second",
}

M.EXIT_TYPE = {
	EARLY_EXIT = "early_exit",
	DIRECT_HINT = "direct_hint",
	AUTO_SELECT = "auto_select",
	CONTINUE_TO_SELECTION = "continue_to_selection",
	CONTINUE_TO_MULTI_SELECTION = "continue_to_multi_selection",
	PIPELINE_EXIT = "pipeline_exit",
}

M.JUMP_MOTIONS = {
	w = true,
	e = true,
	b = true,
	ge = true,
	j = true,
	k = true,
	["{"] = true,
	["}"] = true,
}

M.FLOW_STATE_TIMEOUT_MS = 300

M.HISTORY_MAX_SIZE = 100
M.PINS_MAX_SIZE = 9

-- Operators that Vim has too, so an operator + count + motion can be handed to it
M.VIM_OPERATORS = { d = true, y = true, c = true }

return M
