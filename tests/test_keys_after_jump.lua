-- ea, wx, bcw: a key that is no label goes on from the first target, as if there were no labels

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local LINES = { "local title = make(name, size)", "local other = make(first, last)", "return title + other", "", "done here" }

-- Runs in a child Neovim. Presses the same keys in Vim and with SmartMotion, and reports the differences.
local COMPARE_SCRIPT = [[
local opts = vim.json.decode(vim.env.SMART_MOTION_PRESS)
vim.o.swapfile = false
local function run(keys, start)
	vim.cmd("silent! normal! \27")
	vim.api.nvim_buf_set_lines(0, 0, -1, false, opts.lines)
	vim.api.nvim_win_set_cursor(0, start)
	vim.cmd("normal! rx") -- for "." to repeat
	vim.fn.setreg('"', "REG")
	vim.api.nvim_feedkeys(vim.keycode(keys .. "<Esc>"), "tx", false)
	return { lines = vim.api.nvim_buf_get_lines(0, 0, -1, false), cursor = vim.api.nvim_win_get_cursor(0) }
end
local expected = {}
for i, case in ipairs(opts.cases) do expected[i] = run(case.vim or case.keys, case.start) end
vim.opt.runtimepath:prepend(opts.root)
require("smart-motion").setup(opts.config)
require("smart-motion.core.state").strict = true
local differences = {}
for i, case in ipairs(opts.cases) do
	require("smart-motion.core.flow_state").reset()
	local actual = run(case.keys, case.start)
	if not vim.deep_equal(actual, expected[i]) then
		differences[#differences + 1] = { keys = case.keys, start = case.start, expected = expected[i], actual = actual }
	end
end
io.stdout:write("RESULT" .. vim.json.encode(differences))
]]

local function compare(cases, config)
	return helpers.run_child(COMPARE_SCRIPT, {
		lines = LINES,
		cases = cases,
		config = vim.tbl_deep_extend("force", vim.deepcopy(helpers.test_config), {
			presets = { words = true, lines = true, search = true, delete = true, change = true, yank = true },
		}, config or {}),
	})
end

local T = MiniTest.new_set()

T["matches Vim"] = MiniTest.new_set()

T["matches Vim"]["in normal mode"] = function()
	local cases = {}
	-- None of these start with a label key
	local others = { "aX", "AX", "IX", "oX", "x", "X", "p", "~", "cwwX", "CX", "D", ".", "vex", "v~", "ZX" }
	-- cw shows labels of its own, and cww is Vim's cw
	local in_vim = { cwwX = "cwX" }
	-- j and k go to the first word of a line, which is what j and k do from column 0
	for motion, starts in pairs({
		w = { { 2, 0 }, { 2, 8 } },
		b = { { 2, 6 }, { 2, 8 } },
		e = { { 2, 0 }, { 2, 8 } },
		ge = { { 2, 6 }, { 2, 8 } },
		j = { { 1, 0 }, { 2, 0 } },
		k = { { 2, 0 }, { 3, 0 } },
	}) do
		for _, start in ipairs(starts) do
			for _, other in ipairs(others) do
				cases[#cases + 1] = { keys = motion .. other, vim = motion .. (in_vim[other] or other), start = start }
			end
		end
	end
	expect.equality(compare(cases), {})
end

T["matches Vim"]["in visual mode"] = function()
	expect.equality(compare({
		{ keys = "vecX", start = { 2, 0 } },
		{ keys = "vex", start = { 2, 0 } },
		{ keys = "vbx", start = { 2, 8 } },
		{ keys = "Vjx", start = { 1, 0 } },
	}), {})
end

T["matches Vim"]["after a character search"] = function()
	expect.equality(compare({
		{ keys = "fmaaX", vim = "fmaX", start = { 1, 0 } },
		{ keys = "FloaX", vim = "0aX", start = { 2, 8 } },
		{ keys = "tmaaX", vim = "tmaX", start = { 1, 0 } },
	}), {})
end

T["a label stays a label"] = function()
	local result = helpers.press("wj", { lines = { "one two three" }, cursor = { 1, 0 }, config = { presets = { words = true } } })
	expect.equality(result.cursor, { 1, 8 })
end

T["exclude_keys frees a label for this"] = function()
	expect.equality(
		compare({ { keys = "biX", start = { 2, 8 } } }, { presets = { words = { b = { exclude_keys = "i" } } } }),
		{}
	)
end

T["can be turned off"] = function()
	local result = helpers.press("ex", {
		lines = { "one two" },
		cursor = { 1, 0 },
		config = { presets = { words = { e = { options = { jump_on_other_keys = false } } } } },
	})
	expect.equality({ result.lines, result.cursor }, { { "one two" }, { 1, 0 } })
end

T["runs a mapping of the user"] = function()
	local result = helpers.press("wQ", {
		lines = { "one two" },
		cursor = { 1, 0 },
		config = { presets = { words = true } },
		before = "vim.keymap.set('n', 'Q', 'rX')",
	})
	expect.equality(result.lines, { "one Xwo" })
end

T["still cancels"] = MiniTest.new_set({
	parametrize = {
		{ "w<Esc>" },
		{ "w<C-c>" },
		{ "w<BS>" }, -- keys without a character
		{ "w<LeftMouse>" },
		{ "w<ScrollWheelDown>" },
		{ "dwa<Esc>" }, -- an operator changes text, so it needs a label
		{ "gUwa<Esc>" },
	},
})
T["still cancels"]["and moves nothing"] = function(keys)
	local result = helpers.press(keys, {
		lines = { "one two three" },
		cursor = { 1, 0 },
		config = { presets = { words = true, delete = true } },
	})
	expect.equality({ result.lines, result.cursor }, { { "one two three" }, { 1, 0 } })
end

T["a second key that completes no label cancels"] = function()
	local result = helpers.press("wfx", {
		lines = { "one two three four" },
		cursor = { 1, 0 },
		config = { keys = "fw", presets = { words = true } },
	})
	expect.equality({ result.lines, result.cursor }, { { "one two three four" }, { 1, 0 } })
end

T["then another motion"] = MiniTest.new_set()

local function type_words(steps)
	return helpers.type(steps, {
		lines = { "one two three four" },
		cursor = { 1, 0 },
		config = { flow_state_timeout_ms = 300, presets = { words = true } },
		pause = 100,
	})
end

T["then another motion"]["goes on in flow when typed fast"] = function()
	expect.equality(type_words({ "w", "b" }).cursor, { 1, 0 })
	expect.equality(type_words({ "wbw" }).cursor, { 1, 4 })
end

T["then another motion"]["shows its labels when typed slowly"] = function()
	-- The b waits for a label, and f picks the first word
	expect.equality(type_words({ "w", "", "", "", "", "b" }).cursor, { 1, 4 })
end

T["the motion key again"] = MiniTest.new_set()

T["the motion key again"]["takes one step without new labels, however slowly"] = function()
	-- With labels, the i would pick one
	expect.equality(type_words({ "w", "", "", "", "", "w", "iX" }).lines, { "one Xtwo three four" })
end

T["the motion key again"]["starts flow, so holding the key keeps walking"] = function()
	expect.equality(type_words({ "w", "", "", "", "", "w", "w", "w" }).cursor, { 1, 14 })
end

T["the motion key again"]["is never a label, so e j and k can be held too"] = function()
	local function hold(key, cursor)
		return helpers.type({ key, "", "", "", "", key, key }, {
			lines = { "one two three four", "five six", "seven", "eight" },
			cursor = cursor,
			config = { flow_state_timeout_ms = 300, presets = { words = true, lines = true } },
		}).cursor
	end
	expect.equality(hold("e", { 1, 0 }), { 1, 6 })
	expect.equality(hold("j", { 1, 0 }), { 3, 0 })
	expect.equality(hold("k", { 4, 0 }), { 2, 0 })
end

return T
