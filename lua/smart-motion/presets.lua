local consts = require("smart-motion.consts")
local form = require("smart-motion.motions.form")
local HINT_POSITION = consts.HINT_POSITION
local KEYWORD_PATTERN = consts.KEYWORD_PATTERN

-- What a count changes, so that d3w or y2j covers the same text as in Vim.
-- Without a count these motions work on the target itself.

---@type SmartMotionCase
local WORD_COUNT = {
	range = "until_word",
	options = { empty_line_is_word = true, count_overflow = "buffer_end" },
}

---@type SmartMotionCase
local WORD_BACK_COUNT = {
	range = "through_target",
	options = { empty_line_is_word = true, count_overflow = "buffer_start" },
}

---@type SmartMotionCase
local WORD_END_COUNT = {
	range = "through_target",
	options = { hint_position = HINT_POSITION.END, count_overflow = "buffer_end" },
}

---@type SmartMotionCase
local WORD_END_BACK_COUNT = {
	options = { empty_line_is_word = true, count_overflow = "buffer_start" },
}

---@type SmartMotionCase
local LINE_COUNT = {
	range = "lines_to_target",
	options = { count_overflow = "last" },
}

--- On a word, Vim's cw goes to the end of a word like e, and the word under the cursor is the first.
---@param ctx SmartMotionContext
---@param motion SmartMotionMotionEntry
---@return SmartMotionCase
local function word_count(ctx, motion)
	local line = vim.api.nvim_buf_get_lines(ctx.bufnr, ctx.cursor_line, ctx.cursor_line + 1, false)[1]
	if motion.action_key ~= "c" or not line:find("^%S", ctx.cursor_col + 1) then
		return WORD_COUNT
	end

	return vim.tbl_deep_extend("force", WORD_END_COUNT, { options = { include_word_under_cursor = true } })
end

--- While labels show, a delimiter goes to the action, for the pair or word at the cursor
local SURROUND_KEYS = require("smart-motion.utils.pair_defs").DELIMITERS

--- di( stops at the brackets, da( takes them too, and ds( is about the brackets themselves
---@type table<string, SmartMotionCase>
local PAIR_CASES = {
	inside = { options = { pair_scope = "inside" } },
	around = { options = { pair_scope = "around" } },
	surround = { options = { pair_scope = "surround", is_surround = true } },
}

-- A count takes the object that many levels out, as in Vim: d2i(
local ENCLOSING = { selection = "select_enclosing" }
local NESTED_PAIR_CASES = vim.tbl_extend("error", { count = ENCLOSING }, PAIR_CASES)

-- Vim patterns for the objects preset
local NOT_IN_NAME = [[\w\@1<!]]
local NUMBER = [[\%(0[xX]\x\+\|0[bB][01_]\+\|\d[0-9_]*\%(\.\d[0-9_]*\)\=\%([eE][+-]\=\d\+\)\=\)]]
local SIGN = [=[\%([[:alnum:]_)\]]\@1<!-\)\=]=] -- The minus of a - 1 belongs to the subtraction
local UNIT = [[\%(%\|\a\+\)\=]]
-- Brackets only in pairs, and no punctuation at the end, because that belongs to the text around it
local URL = [=[\a[[:alnum:]+.-]*://\%([^][:space:]"'<>`()[]\|([^()[:space:]]*)\)*\%([^][:space:]"'<>`()[.,;:!?]\|([^()[:space:]]*)\)]=]

--- Whether the user turned a key of a preset off: `{ gs = false }`, or a list of keys, `{ "gs" }`.
---@param overrides? table What the user wrote for the preset
---@param key string
---@return boolean
local function is_off(overrides, key)
	return type(overrides) == "table" and (overrides[key] == false or vim.tbl_contains(overrides, key))
end

--- What `g` and these letters do in Vim. The rest does nothing there.
local NATIVE_G_LETTERS = "DEFHIJNPQRTUV"

--- g and a capital letter goes to the global pin on it. Without one, Vim's command keeps working.
---@param letter string
---@return string keys To run instead of the mapping
local function global_pin_keys(letter)
	if NATIVE_G_LETTERS:find(letter, 1, true) and not require("smart-motion.core.history").global_pins[letter] then
		return "g" .. letter
	end
	return ("<Cmd>lua require('smart-motion.core.history').jump_to_global_pin('%s')<CR>"):format(letter)
end

---@class SmartMotionPresetsModule
local presets = {}

--- @param exclude? SmartMotionPresetKey.Words[]
function presets.words(exclude)
	presets._register({
		w = {
			composable = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			-- In op-pending mode, w is an exclusive motion (dw stops before the target word start),
			-- matching native vim behavior where dw does not eat the first char of the next word.
			modes = { "n", "x", "o" },
			when = {
				operator_pending = { options = { exclude_target = true } },
				count = word_count,
			},
			metadata = {
				label = "Jump to Start of Word after cursor",
				description = "Jumps to the start of a visible word target using labels after the cursor",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		b = {
			composable = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = WORD_BACK_COUNT },
			metadata = {
				label = "Jump to Start of Word before cursor",
				description = "Jumps to the start of a visible word target using labels before the cursor",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		e = {
			composable = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_after_cursor",
			visualizer = "hint_end",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = WORD_END_COUNT },
			metadata = {
				label = "Jump to End of Word after cursor",
				description = "Jumps to the end of a visible word target using labels after the cursor",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		ge = {
			collector = "lines",
			extractor = "words",
			filter = "filter_words_before_cursor",
			visualizer = "hint_end",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = WORD_END_BACK_COUNT },
			metadata = {
				label = "Jump to End of Word before cursor",
				description = "Jumps to the end of a visible word target using labels before the cursor",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Lines[]
function presets.lines(exclude)
	presets._register({
		j = {
			composable = true,
			collector = "lines",
			extractor = "lines",
			filter = "filter_lines_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = LINE_COUNT },
			metadata = {
				label = "Jump to Line after cursor",
				description = "Jumps to the start of the line after the cursor",
			},
			options = {
				jump_on_other_keys = true,
				skip_jumplist = true,
			},
		},
		k = {
			composable = true,
			collector = "lines",
			extractor = "lines",
			filter = "filter_lines_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = LINE_COUNT },
			metadata = {
				label = "Jump to Line before cursor",
				description = "Jumps to the start of the line before the cursor",
			},
			options = {
				jump_on_other_keys = true,
				skip_jumplist = true,
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Search[]
function presets.search(exclude)
	presets._register({
		s = {
			composable = true,
			collector = "lines",
			extractor = "live_search",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Live Search",
				description = "Live search across all visible text with labeled results",
			},
			options = {
				multi_window = true,
			},
		},
		S = {
			composable = true,
			collector = "lines",
			extractor = "fuzzy_search",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Fuzzy Search",
				description = "Fuzzy search across all visible text with labeled results",
			},
			options = {
				multi_window = true,
			},
		},
		f = {
			composable = true,
			collector = "lines",
			extractor = "text_search_2_char",
			filter = "filter_words_on_cursor_line_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			when = { count = {} },
			metadata = {
				label = "2 Character Find After Cursor",
				description = "Labels 2 Character Searches and jump to target (line-constrained)",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		F = {
			composable = true,
			collector = "lines",
			extractor = "text_search_2_char",
			filter = "filter_words_on_cursor_line_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			when = { count = {} },
			metadata = {
				label = "2 Character Find Before Cursor",
				description = "Labels 2 Character Searches and jump to target (line-constrained)",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		t = {
			composable = true,
			collector = "lines",
			extractor = "text_search_2_char_until",
			filter = "filter_words_on_cursor_line_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			when = { count = {} },
			metadata = {
				label = "Till Character After Cursor",
				description = "Jump to just before the searched character after cursor (line-constrained)",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		T = {
			composable = true,
			collector = "lines",
			extractor = "text_search_2_char_until",
			filter = "filter_words_on_cursor_line_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			when = { count = {} },
			metadata = {
				label = "Till Character Before Cursor",
				description = "Jump to just after the searched character before cursor (line-constrained)",
			},
			options = {
				jump_on_other_keys = true,
			},
		},
		[";"] = {
			composable = true,
			collector = "lines",
			extractor = "repeat_char",
			filter = "filter_words_in_direction",
			visualizer = "hint_start",
			action = "jump",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = {} },
			metadata = {
				label = "Repeat Character Search",
				description = "Labels what the last f, F, t or T searched for",
			},
			options = {
				jump_on_other_keys = true,
				multi_window = true,
			},
		},
		[","] = {
			composable = true,
			collector = "lines",
			extractor = "repeat_char",
			filter = "filter_words_in_direction",
			visualizer = "hint_start",
			action = "jump",
			map = true,
			modes = { "n", "x", "o" },
			when = { count = {} },
			metadata = {
				label = "Repeat Character Search Reversed",
				description = "Labels what the last f, F, t or T searched for, on the other side of the cursor",
			},
			options = {
				jump_on_other_keys = true,
				multi_window = true,
				reverse_search = true,
			},
		},
	}, exclude)

	-- Register gs keymap for visual range selection
	if not is_off(exclude, "gs") then
		vim.keymap.set("n", "gs", function()
			require("smart-motion.actions.visual_select").run()
		end, { desc = "Select from one word to another", noremap = true, silent = true })
	end
end

--- @param exclude? SmartMotionPresetKey.Delete[]
function presets.delete(exclude)
	presets._register({
		d = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Delete Action",
				description = "Deletes based on motion provided",
			},
			options = {
				allow_quick_action = true,
			},
		},
		rdw = {
			collector = "lines",
			extractor = "words",
			modifier = "weight_distance",
			filter = "filter_words_around_cursor",
			visualizer = "hint_start",
			action = "remote_delete",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Remote Delete Word",
				description = "Deletes the selected word without moving the cursor",
			},
		},
		rdl = {
			collector = "lines",
			extractor = "lines",
			modifier = "weight_distance",
			filter = "filter_lines_around_cursor",
			visualizer = "hint_start",
			action = "remote_delete",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Remote Delete Line",
				description = "Deletes the selected line without moving the cursor",
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Yank[]
function presets.yank(exclude)
	presets._register({
		y = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Yank Action",
				description = "Yanks based on the motion provided",
			},
			options = {
				allow_quick_action = true,
			},
		},
		ryw = {
			collector = "lines",
			extractor = "words",
			modifier = "weight_distance",
			filter = "filter_words_around_cursor",
			visualizer = "hint_start",
			action = "yank_jump",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Remote Yank Word",
				description = "Yanks the selected word without moving the cursor",
			},
		},
		ryl = {
			collector = "lines",
			extractor = "lines",
			modifier = "weight_distance",
			filter = "filter_lines_around_cursor",
			visualizer = "hint_start",
			action = "yank_jump",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Remote Yank Line",
				description = "Yanks the selected line without moving the cursor",
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Change[]
function presets.change(exclude)
	presets._register({
		c = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Change Word",
				description = "Deletes the selected word and goes into insert mode",
			},
			options = {
				allow_quick_action = true,
			},
		},
	}, exclude)
end

function presets.paste(exclude)
	presets._register({
		p = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Paste",
				description = "Paste data",
			},
			options = {
				paste_mode = "after",
			},
		},
		P = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Paste",
				description = "Paste data",
			},
			options = {
				paste_mode = "before",
			},
		},
	}, exclude)
end

function presets.misc(exclude)
	-- Function node types for quickfix output
	local function_node_types = {
		"function_declaration",
		"function_definition",
		"function_expression",
		"generator_function",
		"generator_function_declaration",
		"arrow_function",
		"method_definition",
		"function_item",
		"method_declaration",
		"method",
	}

	presets._register({
		-- Quickfix output motions: collect targets and populate quickfix list
		["gQf"] = {
			collector = "treesitter",
			extractor = "pass_through",
			visualizer = "quickfix",
			action = "jump", -- Not used, visualizer exits early
			map = true,
			modes = { "n" },
			metadata = {
				label = "Functions to Quickfix",
				description = "List all functions in the buffer to quickfix",
			},
			options = {
				ts_node_types = function_node_types,
			},
		},
		["gQd"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			visualizer = "quickfix",
			action = "jump",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Diagnostics to Quickfix",
				description = "List all diagnostics in the buffer to quickfix",
			},
		},
		["gQe"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			visualizer = "quickfix",
			action = "jump",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Errors to Quickfix",
				description = "List all error diagnostics to quickfix",
			},
			options = {
				diagnostic_severity = vim.diagnostic.severity.ERROR,
			},
		},
		["gQg"] = {
			collector = "git_hunks",
			extractor = "pass_through",
			visualizer = "quickfix",
			action = "jump",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Git Hunks to Quickfix",
				description = "List all git changed regions to quickfix",
			},
		},
		-- Picker output motions: fuzzy find targets
		["gTf"] = {
			collector = "treesitter",
			extractor = "pass_through",
			visualizer = "picker",
			action = "jump_centered",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Functions in a Picker",
				description = "Fuzzy find functions in the buffer",
			},
			options = {
				ts_node_types = function_node_types,
			},
		},
		["gTd"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			visualizer = "picker",
			action = "jump_centered",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Diagnostics in a Picker",
				description = "Fuzzy find diagnostics in the buffer",
			},
		},
		["gTe"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			visualizer = "picker",
			action = "jump_centered",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Errors in a Picker",
				description = "Fuzzy find error diagnostics",
			},
			options = {
				diagnostic_severity = vim.diagnostic.severity.ERROR,
			},
		},
		["gTg"] = {
			collector = "git_hunks",
			extractor = "pass_through",
			visualizer = "picker",
			action = "jump_centered",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Git Hunks in a Picker",
				description = "Fuzzy find git changed regions",
			},
		},
	}, exclude)

	-- Register gmd/gmy keymaps for multi-cursor edit
	if not is_off(exclude, "gmd") then
		vim.keymap.set("n", "gmd", function()
			require("smart-motion.actions.multi_edit").run("delete")
		end, { desc = "Multi-cursor delete", noremap = true, silent = true })
	end

	if not is_off(exclude, "gmy") then
		vim.keymap.set("n", "gmy", function()
			require("smart-motion.actions.multi_edit").run("yank")
		end, { desc = "Multi-cursor yank", noremap = true, silent = true })
	end

	-- Register g/ keymap for the list of all keys
	if not is_off(exclude, "g/") then
		vim.keymap.set("n", "g/", function()
			require("smart-motion.actions.key_list").run()
		end, { desc = "Search all SmartMotion keys", noremap = true, silent = true })
	end

	-- Register g. keymap for history browsing
	if not is_off(exclude, "g.") then
		vim.keymap.set("n", "g.", function()
			require("smart-motion.actions.history_browse").run()
		end, { desc = "Browse motion history", noremap = true, silent = true })
	end

	-- Register gp keymap for toggling pins
	if not is_off(exclude, "gp") then
		vim.keymap.set("n", "gp", function()
			require("smart-motion.core.history").toggle_pin()
		end, { desc = "Toggle pin at cursor", noremap = true, silent = true })
	end

	-- Register g1-g9 keymaps for direct pin jumps
	for i = 1, 9 do
		local key = "g" .. i
		if not is_off(exclude, key) then
			vim.keymap.set("n", key, function()
				require("smart-motion.core.history").jump_to_pin(i)
			end, { desc = "Jump to pin " .. i, noremap = true, silent = true })
		end
	end

	-- Register g0 keymap for jumping to most recent history entry
	if not is_off(exclude, "g0") then
		vim.keymap.set("n", "g0", function()
			require("smart-motion.core.history").jump_to_recent()
		end, { desc = "Jump to most recent location", noremap = true, silent = true })
	end

	-- Register gp1-gp9 keymaps for setting pins at specific slots
	for i = 1, 9 do
		local key = "gp" .. i
		if not is_off(exclude, key) then
			vim.keymap.set("n", key, function()
				require("smart-motion.core.history").set_pin_at(i)
			end, { desc = "Set pin at slot " .. i, noremap = true, silent = true })
		end
	end

	-- Register gP keymap for toggling global pins (prompts for letter)
	if not is_off(exclude, "gP") then
		vim.keymap.set("n", "gP", function()
			require("smart-motion.core.history").toggle_global_pin()
		end, { desc = "Toggle global pin (prompts A-Z)", noremap = true, silent = true })
	end

	-- Register g<letter> keymaps for jumping to global pins (A-Z)
	-- Skip letters used by other SmartMotion keymaps:
	--   P = toggle global pin (gP), S = treesitter incremental select (gS)
	local reserved_global_pin_letters = { P = true, S = true }
	for c = 65, 90 do -- ASCII A-Z
		local letter = string.char(c)
		if not reserved_global_pin_letters[letter] then
			local key = "g" .. letter
			if not is_off(exclude, key) then
				vim.keymap.set("n", key, function()
					return global_pin_keys(letter)
				end, { desc = "Jump to global pin " .. letter, expr = true, silent = true })
			end
		end
	end

	-- Register gP<letter> keymaps for setting global pins directly (A-Z)
	for c = 65, 90 do -- ASCII A-Z
		local letter = string.char(c)
		local key = "gP" .. letter
		if not is_off(exclude, key) then
			vim.keymap.set("n", key, function()
				require("smart-motion.core.history").set_global_pin(letter)
			end, { desc = "Set global pin " .. letter, noremap = true, silent = true })
		end
	end
end

--- @param exclude? table
function presets.surround(exclude)
	-- Apply surround_pad config to pair_defs
	local cfg = require("smart-motion.config").validated
	if cfg then
		local pair_defs = require("smart-motion.utils.pair_defs")
		pair_defs.pad_convention = cfg.surround_pad
	end

	local pair_types = {
		{ "(", ")", "Parentheses" },
		{ "[", "]", "Brackets" },
		{ "{", "}", "Braces" },
		{ "<", ">", "Angle brackets" },
		{ '"', '"', "Double quotes" },
		{ "'", "'", "Single quotes" },
		{ "`", "`", "Backticks" },
	}

	-- Register pair text objects: accessed via i/a prefix in infer and x/o keymaps.
	-- For asymmetric pairs, both open and close chars are registered (e.g. "(" and ")").
	local textobjects = {}

	for _, pair in ipairs(pair_types) do
		local open = pair[1]
		local close = pair[2]

		local entry = {
			collector = "pairs",
			extractor = "pairs",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = {
				label = pair[3],
				description = "Delimiter pair " .. open .. close,
			},
			options = {
				pair_chars = { { open, close } },
				is_textobject = true,
			},
			when = open == close and PAIR_CASES or NESTED_PAIR_CASES,
			default = "around",
		}

		textobjects[open] = entry
		if open ~= close then
			textobjects[close] = vim.deepcopy(entry)
		end
	end

	-- HTML/XML tag textobject
	textobjects["t"] = {
		collector = "tags",
		extractor = "pairs",
		modifier = "weight_distance",
		filter = "filter_visible",
		visualizer = "hint_start",
		metadata = {
			label = "Tag",
			description = "HTML/XML tag text object",
		},
		options = {
			is_textobject = true,
		},
		when = NESTED_PAIR_CASES,
		default = "around",
	}

	-- Quote alias: matches any quote type (", ', `)
	textobjects["q"] = {
		collector = "pairs",
		extractor = "pairs",
		modifier = "weight_distance",
		filter = "filter_visible",
		visualizer = "hint_start",
		metadata = {
			label = "Any quote",
			description = "Nearest quote pair (double, single, or backtick)",
		},
		options = {
			pair_chars = { { '"', '"' }, { "'", "'" }, { "`", "`" } },
			is_textobject = true,
		},
		when = PAIR_CASES,
		default = "around",
	}

	-- b and B are Vim's names for () and {}
	textobjects["b"] = vim.deepcopy(textobjects["("])
	textobjects["B"] = vim.deepcopy(textobjects["{"])

	-- Function calls, only for ds and cs. The treesitter preset has if and af.
	textobjects["f"] = {
		collector = "function_calls",
		extractor = "pairs",
		modifier = "weight_distance",
		filter = "filter_visible",
		visualizer = "hint_start",
		metadata = {
			label = "Function call",
			description = "The name and parentheses of a function call",
		},
		options = {
			is_textobject = true,
		},
		when = {
			inside = false,
			around = false,
			surround = PAIR_CASES.surround,
		},
		default = "surround",
	}

	presets._register_textobjects(textobjects, exclude)

	-- Surround operators: ds, cs, ys
	-- ds/cs pre-set textobject_key = "surround" so infer looks up the next char
	-- directly in the textobject registry and uses the surround overrides.
	presets._register({
		ds = {
			infer = true,
			action_key = "d",
			collector = "pairs",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "surround",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Delete Surround",
				description = "Delete surrounding delimiter pair",
			},
			options = {
				textobject_key = "surround",
				allow_quick_action = true,
			},
		},
		cs = {
			infer = true,
			action_key = "c",
			collector = "pairs",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "surround",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Change Surround",
				description = "Change surrounding delimiter pair",
			},
			options = {
				textobject_key = "surround",
				allow_quick_action = true,
				skip_label_keys = SURROUND_KEYS,
				expansion_enabled = true,
			},
		},
		ys = {
			infer = true,
			collector = "lines",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "surround_add",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Surround Add",
				description = "Add surround: ys{i/a}{motion}{delimiter}",
			},
			options = {
				allow_quick_action = false,
				skip_label_keys = SURROUND_KEYS,
				line_key = "s",
				ia_resolve_composable = true,
				word_pattern = KEYWORD_PATTERN,
				expansion_enabled = true,
			},
		},
	}, exclude)

	-- Register gza (standalone surround add with word hints)
	presets._register({
		gza = {
			collector = "lines",
			extractor = "words",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "surround_add",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Surround Add (words)",
				description = "Show word hints, pick target, then type delimiter to wrap",
			},
			options = {
				word_pattern = KEYWORD_PATTERN,
				skip_label_keys = SURROUND_KEYS,
				expansion_enabled = true,
			},
		},
	}, exclude)

	-- Register gzp (paste surround with word hints)
	presets._register({
		gzp = {
			collector = "lines",
			extractor = "words",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "surround_paste",
			map = true,
			modes = { "n" },
			metadata = {
				label = "Surround Paste",
				description = "Wrap a word target with the previously yanked delimiter pair",
			},
			options = {
				word_pattern = KEYWORD_PATTERN,
			},
		},
	}, exclude)

	-- Register S keymap for visual surround (no conflict: existing S is n/o only)
	if not is_off(exclude, "S") then
		vim.keymap.set("x", "S", function()
			require("smart-motion.actions.surround_visual").run()
		end, { desc = "Surround visual selection", noremap = true, silent = true })
	end
end

--- @param exclude? SmartMotionPresetKey.Objects[]
function presets.objects(exclude)
	---@param label string
	---@param description string
	---@param entry table What is different from a textobject that shows a label on each target
	local function object(label, description, entry)
		return vim.tbl_deep_extend("force", {
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = { label = label, description = description },
			options = { is_textobject = true },
			when = {
				inside = { options = { object_scope = "inside" } },
				around = { options = { object_scope = "around" } },
			},
			default = "inside",
		}, entry)
	end

	presets._register_textobjects({
		i = object("Indentation", "Lines with the same indentation, around with the lines that open and close them", {
			collector = "indents",
		}),
		-- d for digits, because Neovim has its own in and an
		d = object("Number", "Number, around with its sign and unit", {
			collector = "patterns",
			when = {
				inside = { options = { patterns = { NOT_IN_NAME .. NUMBER } } },
				around = { options = { patterns = { SIGN .. NOT_IN_NAME .. NUMBER .. UNIT } } },
			},
		}),
		u = object("URL", "Web address", {
			collector = "patterns",
			options = { patterns = { URL } },
		}),
		k = object("Key", "Key of a key and value, around with the = or : after it", {
			collector = "key_values",
			options = { key_value_part = "key" },
		}),
		v = object("Value", "Value of a key and value, around with the comma or semicolon after it", {
			collector = "key_values",
			options = { key_value_part = "value" },
		}),
		-- There is only one, so it needs no label, and nothing of it has to be in view
		g = object("File", "The whole file, inside without blank lines at the start and end", {
			collector = "buffer",
			filter = "default",
			selection = "select_first",
		}),
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Subwords[]
function presets.subwords(exclude)
	local SUBWORDS = { word_pattern = consts.SUBWORD_PATTERN }

	presets._register({
		["]w"] = {
			composable = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			options = SUBWORDS,
			when = {
				operator_pending = { options = { exclude_target = true } },
				count = word_count,
			},
			metadata = {
				label = "Next Subword",
				description = "Jumps to a part of a name after the cursor, like Name in getName",
			},
		},
		["[w"] = {
			composable = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "x", "o" },
			options = SUBWORDS,
			when = { count = WORD_BACK_COUNT },
			metadata = {
				label = "Previous Subword",
				description = "Jumps to a part of a name before the cursor, like Name in getName",
			},
		},
	}, exclude)

	presets._register_textobjects({
		S = {
			collector = "lines",
			extractor = "words",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = {
				label = "Subword",
				description = "Part of a name, around with the _ or - next to it",
			},
			options = vim.tbl_extend("force", { is_textobject = true }, SUBWORDS),
			when = { around = { options = { word_separator = "[_-]" } } },
			default = "inside",
		},
	}, exclude)
end

--- @param exclude? string[]
function presets.treesitter(exclude)
	-- Broad list of function-like node types across languages.
	-- Non-matching types are safely ignored per language.
	local function_node_types = {
		-- Lua
		"function_declaration",
		"function_definition",
		-- Python
		-- (function_definition covers Python)
		-- JavaScript / TypeScript
		"arrow_function",
		"function_expression",
		"generator_function",
		"generator_function_declaration",
		"method_definition",
		-- Rust
		"function_item",
		-- Go
		-- (function_declaration, method_declaration cover Go)
		"method_declaration",
		-- C / C++
		-- (function_definition covers C/C++)
		-- Java / C#
		-- (method_declaration covers Java/C#)
		-- Ruby
		"method",
	}

	local class_node_types = {
		"class_declaration",
		"abstract_class_declaration",
		"class_definition",
		"struct_item",
		"struct_definition",
		-- C / C++ and Go, only where they define something (ts_class_definitions)
		"struct_specifier",
		"type_spec",
		"interface_declaration",
		"impl_item",
		"type_alias_declaration",
		"module",
	}

	local scope_node_types = {
		-- Control flow
		"if_statement",
		"if_expression",
		"else_clause",
		"elif_clause",
		"switch_statement",
		"switch_expression",
		"match_expression",
		"case_statement",
		"case_clause",
		-- Loops
		"while_statement",
		"while_expression",
		"for_statement",
		"for_expression",
		"for_in_statement",
		"for_of_statement",
		"do_statement",
		"loop_expression",
		"repeat_statement",
		-- Exception handling
		"try_statement",
		"catch_clause",
		"except_clause",
		"finally_clause",
		-- Blocks/closures
		"block",
		"closure_expression",
		"lambda",
		"lambda_expression",
		"with_statement",
		"do_block",
	}

	presets._register({
		["]]"] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Function",
				description = "Jump to a function definition after the cursor",
			},
			options = {
				ts_node_types = function_node_types,
				multi_window = true,
			},
		},
		["[["] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Function",
				description = "Jump to a function definition before the cursor",
			},
			options = {
				ts_node_types = function_node_types,
				multi_window = true,
			},
		},
		["]c"] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Class",
				description = "Jump to a class/struct definition after the cursor",
			},
			options = {
				ts_node_types = class_node_types,
				ts_class_definitions = true,
				multi_window = true,
			},
		},
		["[c"] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Class",
				description = "Jump to a class/struct definition before the cursor",
			},
			options = {
				ts_node_types = class_node_types,
				ts_class_definitions = true,
				multi_window = true,
			},
		},
		["]b"] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Block/Scope",
				description = "Jump to a block/scope boundary after the cursor",
			},
			options = {
				ts_node_types = scope_node_types,
				multi_window = true,
			},
		},
		["[b"] = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Block/Scope",
				description = "Jump to a block/scope boundary before the cursor",
			},
			options = {
				ts_node_types = scope_node_types,
				multi_window = true,
			},
		},
	}, exclude)

	-- Argument/parameter container node types across languages.
	-- ts_yield_children yields each individual argument as a target.
	local arg_container_types = {
		"arguments",
		"argument_list",
		"parameters",
		"parameter_list",
		"formal_parameters",
	}

	-- Text objects: registered in the textobject registry, accessed via i/a prefix.
	-- The i/a keymaps in x/o modes dispatch to the textobject pipeline automatically.
	-- Operators (d/y/c) access textobjects via i/a prefix handling in infer.
	presets._register_textobjects({
		f = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = {
				label = "Function",
				description = "Function text object",
			},
			options = {
				ts_node_types = function_node_types,
				is_textobject = true,
			},
			when = {
				count = ENCLOSING,
				inside = { options = { ts_inner_body = true } },
				surround = {
					collector = "function_calls",
					extractor = "pairs",
					options = { pair_scope = "surround", is_surround = true },
				},
			},
			default = "around",
		},
		c = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = {
				label = "Class",
				description = "Class/struct text object",
			},
			options = {
				ts_node_types = class_node_types,
				ts_class_definitions = true,
				is_textobject = true,
			},
			when = { count = ENCLOSING, inside = { options = { ts_inner_body = true } } },
			default = "around",
		},
		a = {
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			metadata = {
				label = "Argument",
				description = "Argument/parameter text object",
			},
			options = {
				ts_node_types = arg_container_types,
				ts_yield_children = true,
				is_textobject = true,
			},
			when = { around = { options = { ts_around_separator = true } } },
			default = "inside",
		},
	}, exclude)

	-- fn stays as a composable motion (not a textobject — no i/a prefix)
	presets._register({
		fn = {
			composable = true,
			collector = "treesitter",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "textobject_select",
			map = true,
			modes = { "o" },
			metadata = {
				label = "Function Name",
				description = "Select a function name",
			},
			options = {
				ts_node_types = function_node_types,
				ts_child_field = "name",
				is_textobject = true,
			},
		},
	}, exclude)

	-- Register saa keymap for argument swap
	if not is_off(exclude, "saa") then
		vim.keymap.set("n", "saa", function()
			require("smart-motion.actions.swap").run()
		end, { desc = "Swap two arguments", noremap = true, silent = true })
	end

	-- Register gS keymap for treesitter incremental selection
	if not is_off(exclude, "gS") then
		vim.keymap.set({ "n", "x" }, "gS", function()
			require("smart-motion.actions.treesitter_select").run()
		end, { desc = "Select the syntax at the cursor", noremap = true, silent = true })
	end

	-- Register R keymap for treesitter search (search text → select surrounding node)
	if not is_off(exclude, "R") then
		vim.keymap.set({ "n", "x", "o" }, "R", function()
			require("smart-motion.actions.treesitter_search").run()
		end, { desc = "Treesitter search (select node containing match)", noremap = true })
	end
end

--- @param exclude? string[]
function presets.diagnostics(exclude)
	presets._register({
		["]d"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Diagnostic",
				description = "Jump to a diagnostic after the cursor",
			},
			options = {
				multi_window = true,
			},
		},
		["[d"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Diagnostic",
				description = "Jump to a diagnostic before the cursor",
			},
			options = {
				multi_window = true,
			},
		},
		["]e"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Error",
				description = "Jump to an error diagnostic after the cursor",
			},
			options = {
				diagnostic_severity = vim.diagnostic.severity.ERROR,
				multi_window = true,
			},
		},
		["[e"] = {
			collector = "diagnostics",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Error",
				description = "Jump to an error diagnostic before the cursor",
			},
			options = {
				diagnostic_severity = vim.diagnostic.severity.ERROR,
				multi_window = true,
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Git[]
function presets.git(exclude)
	presets._register({
		["]g"] = {
			collector = "git_hunks",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Git Hunk",
				description = "Jump to a git changed region after the cursor",
			},
			options = {
				multi_window = true,
			},
		},
		["[g"] = {
			collector = "git_hunks",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Git Hunk",
				description = "Jump to a git changed region before the cursor",
			},
			options = {
				multi_window = true,
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Quickfix[]
function presets.quickfix(exclude)
	presets._register({
		["]q"] = {
			collector = "quickfix",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Quickfix Entry",
				description = "Jump to a quickfix entry after the cursor",
			},
			options = {
				multi_window = true,
			},
		},
		["[q"] = {
			collector = "quickfix",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Quickfix Entry",
				description = "Jump to a quickfix entry before the cursor",
			},
			options = {
				multi_window = true,
			},
		},
		["]l"] = {
			collector = "quickfix",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Next Location List Entry",
				description = "Jump to a location list entry after the cursor",
			},
			options = {
				multi_window = true,
				use_loclist = true,
			},
		},
		["[l"] = {
			collector = "quickfix",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_words_before_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Previous Location List Entry",
				description = "Jump to a location list entry before the cursor",
			},
			options = {
				multi_window = true,
				use_loclist = true,
			},
		},
	}, exclude)
end

--- @param exclude? SmartMotionPresetKey.Marks[]
function presets.marks(exclude)
	-- Register pipeline-based motion for jumping to marks
	presets._register({
		["g'"] = {
			collector = "marks",
			extractor = "pass_through",
			modifier = "weight_distance",
			filter = "filter_visible",
			visualizer = "hint_start",
			action = "jump_centered",
			map = true,
			modes = { "n", "o" },
			metadata = {
				label = "Jump to Mark",
				description = "Show labels on all marks, jump to selected one",
			},
			options = {
				multi_window = true,
			},
		},
	}, exclude)

	-- Register gm keymap for setting mark at target
	if not is_off(exclude, "gm") then
		vim.keymap.set("n", "gm", function()
			require("smart-motion.actions.set_mark").run()
		end, { desc = "Set mark at labeled target", noremap = true, silent = true })
	end
end

--- Internal registration logic with optional filtering.
--- @param motions_list table<string, SmartMotionMotionEntry>
--- @param user_overrides? table What the user set for the preset
function presets._register(motions_list, user_overrides)
	local registries = require("smart-motion.core.registries"):get()
	user_overrides = user_overrides or {}

	-- Check if the entire preset is disabled
	if user_overrides == false then
		return
	end

	local final_motions = {}

	for name, motion in pairs(motions_list) do
		local override = user_overrides[name]

		if is_off(user_overrides, name) then
			goto continue
		end

		-- Merge override into motion config if table provider
		if type(override) == "table" then
			-- Labels are an option, because `keys` of a motion are the keys of its action
			override = vim.tbl_extend("force", {}, override)
			override.options = vim.tbl_extend("force", override.options or {}, {
				label_keys = override.keys,
				exclude_label_keys = override.exclude_keys,
			})
			override.keys, override.exclude_keys = nil, nil
			final_motions[name] = form.change(motion, override)
		else
			-- No override, use default motion
			final_motions[name] = motion
		end

		::continue::
	end

	registries.motions.register_many_motions(final_motions)
end

--- Internal textobject registration logic with optional filtering.
--- Same override/exclude pattern as _register for consistency.
--- @param textobjects_list table<string, SmartMotionTextobjectEntry>
--- @param user_overrides? table
function presets._register_textobjects(textobjects_list, user_overrides)
	local registries = require("smart-motion.core.registries"):get()
	user_overrides = user_overrides or {}

	if user_overrides == false then
		return
	end

	local final = {}

	for key, entry in pairs(textobjects_list) do
		local override = user_overrides[key]

		if is_off(user_overrides, key) then
			goto continue
		end

		if type(override) == "table" then
			final[key] = form.change(entry, override)
		else
			final[key] = entry
		end

		::continue::
	end

	registries.motions.register_many_textobjects(final)
end

return presets
