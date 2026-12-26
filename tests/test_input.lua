local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local TEXT = { "one two three four", "alpha beta", "last (inner words) line" }
local PRESETS = { words = true, search = true, delete = true, surround = true }

---@param steps string[]
---@param opts? table
local function type_keys(steps, opts)
	opts = vim.tbl_extend("force", { lines = TEXT, cursor = { 1, 0 } }, opts or {})
	opts.config = vim.tbl_deep_extend("force", { presets = PRESETS }, opts.config or {})
	return helpers.type(steps, opts)
end

-- =============================================================================
-- Searching
-- =============================================================================

T["search"] = MiniTest.new_set()

T["search"]["right after another motion waits for its text"] = function()
	for _, search in ipairs({ "f", "t", "s", "df" }) do
		local result = type_keys({ "w", "w", search, "x", "<Esc>" }, { config = { flow_state_timeout_ms = 5000 } })
		expect.equality(result.lines, TEXT)
		expect.equality(result.mode, "n")
		expect.equality(result.cursor, { 1, 4 })
	end
end

T["search"]["is cancelled by Ctrl-C without an error"] = function()
	for _, search in ipairs({ "f", "s", "dt" }) do
		local result = type_keys({ search, "<C-c>", "x" })
		expect.equality(result.errmsg, "")
		expect.equality(result.lines[1], "ne two three four")
	end
end

T["search"]["is cancelled by Ctrl-C during the check for a key"] = function()
	local result = type_keys({ "s", "x" }, {
		-- That is when Neovim makes it an error. It takes luck to hit with a real Ctrl-C.
		before = [[
			local getchar, is_first = vim.fn.getchar, true
			vim.fn.getchar = function(...)
				if is_first and ... == 1 then
					is_first = false
					error("Keyboard interrupt")
				end
				return getchar(...)
			end
		]],
	})
	expect.equality(result.errmsg, "")
	expect.equality(result.lines[1], "ne two three four")
end

T["search"]["Enter skips the pause"] = function()
	local result = type_keys({ "ft<CR>f" }, { config = { search_timeout_ms = 5000, keys = "fj" } })
	expect.equality(result.cursor, { 1, 4 })
end

T["search"]["takes a character of several bytes as one"] = function()
	local result = type_keys({ "sné<BS><BS>é<CR>f" }, {
		lines = { "one née deux" },
		config = { search_timeout_ms = 5000, keys = "fj" },
	})
	expect.equality(result.errmsg, "")
	expect.equality(result.cursor, { 1, 5 })
end

T["search"]["takes a backslash literally"] = function()
	local result = type_keys({ "s\\w", "f" }, { lines = { "one two \\word" }, config = { keys = "fj" } })
	expect.equality(result.messages, {})
	expect.equality(result.cursor, { 1, 8 })
end

-- =============================================================================
-- Flow
-- =============================================================================

T["flow"] = MiniTest.new_set()

-- "two", "three" and "four" are labelled f, j and e
local function type_in_flow(steps, opts)
	return type_keys(steps, vim.tbl_deep_extend("force", {
		lines = { "one two three four" },
		config = { keys = "fje", flow_state_timeout_ms = 5000 },
	}, opts or {}))
end

T["flow"]["a label picks its own target, however fast"] = function()
	expect.equality(type_in_flow({ "w", "j" }).cursor, { 1, 8 })
	expect.equality(type_in_flow({ "wj" }).cursor, { 1, 8 })
	expect.equality(type_in_flow({ "dw", "j" }).lines[1], "one two  four")
end

T["flow"]["repeating the motion key takes the first target"] = function()
	expect.equality(type_in_flow({ "w", "w" }).cursor, { 1, 4 })
	expect.equality(type_in_flow({ "w", "w", "w" }).cursor, { 1, 8 })
	-- Also when the motion key is a label
	expect.equality(type_in_flow({ "e", "e" }).cursor, { 1, 2 })
end

T["flow"]["goes on after a label"] = function()
	expect.equality(type_in_flow({ "w", "j", "w" }).cursor, { 1, 14 })
	expect.equality(type_in_flow({ "w", "j", "b" }).cursor, { 1, 4 })
end

T["flow"]["ends when a motion is cancelled"] = function()
	local cases = {
		{ { "w", "<Esc>", "w" }, 0 },
		{ { "w", "<BS>", "w" }, 0 },
		{ { "w", "w", "s", "<Esc>", "w" }, 4 },
		{ { "w", "w", "s", "t", "<C-c>", "w" }, 4 },
		{ { "w", "w", "d", "<Esc>", "w" }, 4 },
	}
	for _, case in ipairs(cases) do
		local result = type_in_flow(case[1])
		expect.equality({ case[1], result.cursor[2] }, { case[1], case[2] })
		expect.equality(result.lines, { "one two three four" })
	end
end

T["flow"]["the key that started a search is a label like any other"] = function()
	local result = type_in_flow({ "ft<CR>f" }, { config = { keys = "jf" } })
	expect.equality(result.cursor, { 1, 8 })
end

T["flow"]["the motion key can complete a label of two characters"] = function()
	-- Three targets and two keys: ff, fw, wf
	expect.equality(type_in_flow({ "gUw", "f", "w" }, { config = { keys = "fw" } }).lines, { "ONE TWO three four" })
end

-- =============================================================================
-- Keys that belong to Vim
-- =============================================================================

T["keys for Vim"] = MiniTest.new_set()

T["keys for Vim"]["textobjects SmartMotion does not have are Vim's"] = function()
	local cases = {
		{ "diw", { 1, 5 }, "one  three four" },
		{ "gUiw", { 1, 5 }, "one TWO three four" },
		{ "gUaw", { 1, 5 }, "one TWO three four" },
		{ "viwd", { 1, 5 }, "one  three four" },
	}
	for _, case in ipairs(cases) do
		local result = type_keys({ case[1] }, { cursor = case[2] })
		expect.equality({ case[1], result.lines[1], result.mode }, { case[1], case[3], "n" })
	end
end

T["keys for Vim"][". repeats them"] = function()
	local result = type_keys({ "diw", "w", "f", "." }, { lines = { "one two three" }, config = { keys = "fj" } })
	expect.equality(result.lines[1], "  three")
end

T["keys for Vim"]["i then Esc leaves the text alone"] = function()
	local result = type_keys({ "gUi", "<Esc>", "x" })
	expect.equality(result.lines[1], "ne two three four")
end

T["keys for Vim"]["a key that ends a picked range stays in front of what follows"] = function()
	local result = type_keys({ "ysw", "f)x" }, { lines = { "one two" }, config = { keys = "fj" } })
	-- Wrapped in ( and ), then x deleted one character
	expect.no_equality(result.lines[1]:find(")", 1, true), nil)
	expect.equality(#result.lines[1], #"one two" + 2 - 1)
end

T["set mark"] = MiniTest.new_set()

T["set mark"]["marks the picked word and leaves the cursor"] = function()
	local opts = { lines = { "one two three" }, config = { keys = "fje", presets = { marks = true } } }
	local result = type_keys({ "gm", "j", "a" }, opts)
	expect.equality({ result.errmsg, result.cursor }, { "", { 1, 0 } })
	expect.equality(type_keys({ "gm", "j", "a", "`a" }, opts).cursor, { 1, 4 })
end

-- =============================================================================
-- Treesitter search
-- =============================================================================

T["treesitter search"] = MiniTest.new_set()

T["treesitter search"]["ends when nothing is typed"] = function()
	local opts = {
		lines = { "local one = two" },
		config = { search_idle_timeout_ms = 40, presets = { treesitter = true } },
		before = 'vim.bo.filetype = "lua"',
	}
	expect.equality(type_keys({ "R", "x" }, opts).lines[1], "ocal one = two")
	-- Also when the text that was typed is nowhere
	expect.equality(type_keys({ "Rq", "x" }, opts).lines[1], "ocal one = two")
end

-- =============================================================================
-- Custom modules
-- =============================================================================

T["custom modules"] = MiniTest.new_set()

local REGISTER = [[
	local registries = require("smart-motion.core.registries"):get()
	local wrapper = require("smart-motion.utils").module_wrapper
	local words = require("smart-motion.extractors.words")
	local exit = require("smart-motion.core.events.exit")
	local function register(parts)
		require("smart-motion").motions.register("gb", vim.tbl_extend("force", {
			collector = "lines", extractor = "words", filter = "filter_words_after_cursor",
			visualizer = "hint_start", action = "jump", map = true, modes = { "n" },
		}, parts))
	end
]]

T["custom modules"]["an extractor gets its keys from the engine"] = function()
	local result = type_keys({ "gb", "1", "f" }, {
		config = { keys = "fj" },
		before = REGISTER .. [[
			registries.extractors.register("skip", {
				run = wrapper(function(ctx, cfg, motion_state, data)
					if data.line_number == tonumber(motion_state.search_text) then
						return words.run(ctx, cfg, motion_state, data)
					end
				end),
				on_key = function(ctx, cfg, motion_state, key)
					motion_state.search_text = key
					return "continue_to_selection"
				end,
				metadata = { motion_state = { is_searching_mode = true, search_text = "" } },
			})
			register({ extractor = "skip", filter = "default" })
		]],
	})
	expect.equality(result.cursor[1], 2)
end

T["custom modules"]["before_input_loop can still read a key itself"] = function()
	local result = type_keys({ "gb", "x", "f" }, {
		lines = { "one two three" },
		config = { keys = "fj" },
		before = REGISTER .. [[
			registries.extractors.register("hook", {
				run = wrapper(words.run, { before_input_loop = function(ctx, cfg, motion_state)
					motion_state.search_text = vim.fn.nr2char(vim.fn.getchar())
				end }),
				metadata = words.metadata,
			})
			register({ extractor = "hook" })
		]],
	})
	expect.equality(result.lines, { "one two three" })
	expect.no_equality(result.cursor, { 1, 0 })
end

T["custom modules"]["before_input_loop can still poll and throw"] = function()
	local result = type_keys({ "gb", "h", "f" }, {
		lines = { "one three" },
		config = { keys = "fj" },
		before = REGISTER .. [[
			local search = require("smart-motion.extractors.text_search")
			registries.extractors.register("poll", {
				run = wrapper(search.run, { before_input_loop = function(ctx, cfg, motion_state)
					exit.throw_if(motion_state.search_text ~= "", "continue_to_selection")
					exit.throw_if(vim.fn.getchar(1) == 0, "pipeline_exit")
					motion_state.search_text = vim.fn.nr2char(vim.fn.getchar())
				end }),
				metadata = search.metadata,
			})
			register({ extractor = "poll", filter = "default" })
		]],
	})
	expect.equality(result.cursor, { 1, 5 })
end

T["custom modules"]["a visualizer can still throw"] = function()
	local result = type_keys({ "gb" }, {
		before = REGISTER .. [[
			registries.visualizers.register("third", { run = function(ctx, cfg, motion_state)
				motion_state.selected_jump_target = motion_state.jump_targets[3]
				exit.throw("auto_select")
			end })
			register({ visualizer = "third" })
		]],
	})
	expect.equality(result.cursor, { 1, 14 })
end

T["custom modules"]["first_target stops at the first one"] = function()
	local result = type_keys({ "gb" }, { before = REGISTER .. [[register({ filter = "first_target" })]], cursor = { 2, 0 } })
	expect.equality(result.errmsg, "")
	expect.equality(result.cursor, { 1, 0 })
end

T["custom modules"]["an error in one is shown"] = function()
	local result = type_keys({ "gb", "x" }, {
		before = REGISTER .. [[
			registries.extractors.register("bad", { run = wrapper(function() error("boom") end) })
			register({ extractor = "bad" })
		]],
	})
	expect.equality(#result.messages, 1)
	expect.no_equality(result.messages[1]:find("boom"), nil)
	expect.equality(result.lines[1], "ne two three four")
end

return T
