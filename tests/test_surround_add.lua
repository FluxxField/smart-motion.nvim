-- ys, gza and visual S of the surround preset, typed with real keys
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local PRESETS = {
	surround = true,
	delete = true,
	change = true,
	yank = true,
	words = true,
	lines = true,
	search = true,
}
local NESTED = "a(b) foo(bar(c)) d(e)"
local IN_C = { 1, 13 }

---@param case table keys, lines, cursor
---@param opts? table
local function typed(case, opts)
	return {
		steps = type(case[1]) == "table" and case[1] or { case[1] },
		opts = vim.tbl_deep_extend("force", {
			lines = type(case[2]) == "table" and case[2] or { case[2] },
			cursor = case[3],
			config = { presets = PRESETS, auto_select_target = true },
		}, opts or {}),
	}
end

--- Each case: keys, lines before, cursor, lines after
local function check(cases, opts)
	local results = helpers.type_all(vim.tbl_map(function(case)
		return typed(case, opts)
	end, cases))
	for i, case in ipairs(cases) do
		local wanted = type(case[4]) == "table" and case[4] or { case[4] }
		expect.equality({ case[1], results[i].lines, results[i].mode }, { case[1], wanted, "n" })
	end
end

T["words"] = MiniTest.new_set()

T["words"]["ysiw wraps the one under the cursor"] = function()
	check({
		{ "ysiw)", "one two three", { 1, 0 }, "(one) two three" },
		{ "ysiw)", "one two three", { 1, 5 }, "one (two) three" },
		{ "ysiw)", "one two three", { 1, 12 }, "one two (three)" },
		{ "ysaw)", "one two three", { 1, 5 }, "one (two) three" },
		{ "ysiw)", "one", { 1, 1 }, "(one)" },
		{ "ysiw<CR>)", "one two three", { 1, 5 }, "one (two) three" },
		{ "gza)", "one two three", { 1, 5 }, "one (two) three" },
	})
end

T["words"]["ysiw has labels for the others, on both sides"] = function()
	check({
		{ "ysiwd)", "one two three", { 1, 4 }, "one two (three)" },
		{ "ysiwj)", "one two three", { 1, 4 }, "(one) two three" },
	})
end

T["words"]["ysw wraps from the cursor"] = function()
	check({
		{ "ysw)", "one two three", { 1, 0 }, "(one) two three" },
		{ "ysw)", "one two", { 1, 1 }, "o(ne) two" },
		{ "yswf)", "one two three", { 1, 0 }, "one (two) three" },
	})
end

T["words"]["a name can follow a label or Enter"] = function()
	check({
		{ "ysiw<CR>tem<CR>", "one two three", { 1, 5 }, "one <em>two</em> three" },
		{ "ysiw<CR>fg<CR>", "one two three", { 1, 5 }, "one g(two) three" },
	})
end

T["ys with other motions"] = MiniTest.new_set()

T["ys with other motions"]["yss wraps the line without its indent"] = function()
	check({
		{ "yss)", "  one two", { 1, 5 }, "  (one two)" },
		{ "yss)", "  one two  ", { 1, 0 }, "  (one two)  " },
		{ "yss)", { "one", "two" }, { 1, 0 }, { "(one)", "two" } },
		{ "2yss)", { "one", " two", "x" }, { 1, 0 }, { "(one", " two)", "x" } },
		{ "yss)", "é", { 1, 0 }, "(é)" },
	})
end

T["ys with other motions"]["leaves motions SmartMotion does not have to Vim"] = function()
	check({
		{ "ysiW)", "a-b c-d", { 1, 5 }, "a-b (c-d)" },
		{ "ys$)", "one two", { 1, 4 }, "one (two)" },
		{ "ys2l)", "abcd", { 1, 1 }, "a(bc)d" },
		{ "ysG)", { "a", "b" }, { 1, 0 }, { "(", "\ta", "\tb", ")" } },
	})
end

T["ys with other motions"]["puts the pair on its own lines around whole lines"] = function()
	check({
		{ "ysip}", { "  a", "    b", "", "c" }, { 1, 0 }, { "  {", "    a", "      b", "  }", "", "c" } },
		{ 'ysip"', { "a", "b" }, { 1, 0 }, { '"', "a", "b", '"' } },
	}, { before = "vim.bo.expandtab, vim.bo.shiftwidth = true, 2" })
end

T["ys with other motions"]["Esc leaves the text alone"] = function()
	check(vim.tbl_map(function(keys)
		return { { keys, "<Esc>" }, NESTED, IN_C, NESTED }
	end, { "yss", "ysiW", "ysiw", "ysiw<CR>", "cs(", "ds(" }))
end

T["visual S"] = MiniTest.new_set()

T["visual S"]["wraps every line of a block"] = function()
	check({
		{ "<C-v><Down><Right>S)", { "abc", "def" }, { 1, 0 }, { "(ab)c", "(de)f" } },
		-- Dragged up and to the left
		{ "<C-v><Up><Left>S)", { "abc", "def" }, { 2, 2 }, { "a(bc)", "d(ef)" } },
		{ '<C-v><Down>$S"', { "abc", "defgh" }, { 1, 1 }, { 'a"bc"', 'd"efgh"' } },
		{ "<C-v><Down><Down><Down><Right>S)", { "abc", "", "a", "def" }, { 1, 1 }, { "a(bc)", "", "a", "d(ef)" } },
		{ "<C-v><Down><Right>S)", { "éàc", "def" }, { 1, 0 }, { "(éà)c", "(de)f" } },
	})
end

T["visual S"]["wraps the selection"] = function()
	check({
		{ "vllS)", "one two", { 1, 0 }, "(one) two" },
		{ "v$hS)", "foo é", { 1, 4 }, "foo (é)" },
		{ "v$S)", "foo é", { 1, 0 }, "(foo é)" },
		{ "vS)", "é", { 1, 0 }, "(é)" },
		{ "VS}", { "\ta", "b" }, { 1, 0 }, { "\t{", "\t\ta", "\t}", "b" } },
	})
end

return T
