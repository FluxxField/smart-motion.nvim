-- Labels during Vim's own / and ?, typed like a person does
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local LINES = { "a foo b foo c foo", "x foo y", "z" }

--- { what, steps, expected line and column or lines, options }
local CASES = {
	{ "a label jumps to that match", { "/foo", "<CR>", "j" }, { 1, 8 } },
	{ "Esc stays on the match Vim found", { "/foo", "<CR>", "<Esc>" }, { 1, 2 } },
	{ "n goes on to the next match", { "/foo", "<CR>", "n" }, { 1, 8 } },
	{ "N goes back", { "/foo", "<CR>", "N" }, { 2, 2 } },
	{ "another key does what it always does", { "/foo", "<CR>", "x" }, { "a oo b foo c foo", "x foo y", "z" } },
	{ "a key that starts something waits for the rest", { "/foo", "<CR>", "ciwnew<Esc>" }, { "a new b foo c foo", "x foo y", "z" } },
	{ "the next search starts", { "/foo", "<CR>", "/y", "<CR>", "<Esc>" }, { 2, 6 } },
	{ "an operator before it", { "d/foo", "<CR>", "x" }, { "oo b foo c foo", "x foo y", "z" } },
	{ "visual mode", { "v/foo", "<CR>", "d" }, { "oo b foo c foo", "x foo y", "z" } },
	{ "no labels after <C-s>", { "/foo", "<C-s>", "<CR>", "j" }, { 2, 2 } },
	{ "<C-s> does not bring them to an operator", { "d/foo", "<C-s>", "<CR>", "x" }, { "oo b foo c foo", "x foo y", "z" } },
}

T["search"] = function()
	local results = helpers.type_all(vim.tbl_map(function(case)
		return { steps = case[2], opts = { lines = LINES, cursor = { 1, 0 }, config = { native_search = true } } }
	end, CASES))

	for i, case in ipairs(CASES) do
		local result = results[i]
		local got = type(case[3][1]) == "number" and result.cursor or result.lines
		expect.equality({ case[1], got, result.errmsg }, { case[1], case[3], "" })
	end
end

T["a second setup can turn it off"] = function()
	local result = helpers.press("/two<CR>j", {
		lines = { "one two", "two" },
		cursor = { 1, 0 },
		config = { native_search = true },
		before = [[
			local function has_key()
				return next(vim.fn.maparg("<C-s>", "c", false, true)) ~= nil
			end
			assert(has_key())
			require("smart-motion").setup({ native_search = false })
			assert(not has_key())
		]],
	})
	expect.equality(result.cursor, { 2, 2 })
end

return T
