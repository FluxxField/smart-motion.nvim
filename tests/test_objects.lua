-- The objects and subwords presets, pressed with an operator and in visual mode.
-- The first label, f, is on the target nearest to the cursor.
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local PRESETS = {
	objects = true,
	subwords = true,
	delete = true,
	yank = true,
	change = true,
	surround = true,
}

---@param keys string
---@param lines string|string[]
---@param opts? { cursor?: integer[], filetype?: string }
local function press(keys, lines, opts)
	opts = opts or {}
	return helpers.press(keys, {
		lines = type(lines) == "string" and { lines } or lines,
		cursor = opts.cursor or { 1, 0 },
		config = { presets = PRESETS },
		before = opts.filetype and ("vim.bo.filetype = %q"):format(opts.filetype),
	})
end

--- Each case is { keys, line before, line after, filetype? }
local function check_all(cases)
	for _, case in ipairs(cases) do
		local result = press(case[1], case[2], { filetype = case[4] })
		expect.equality({ case[1], case[2], table.concat(result.lines, "\n") }, { case[1], case[2], case[3] })
	end
end

-- =============================================================================
-- Numbers and URLs
-- =============================================================================

T["number"] = MiniTest.new_set()

T["number"]["inside is the number, around takes its sign and unit"] = function()
	check_all({
		{ "didf", "margin: -12.5px;", "margin: -px;" },
		{ "dadf", "margin: -12.5px;", "margin: ;" },
		{ "didf", "x = 0xFF + 1", "x =  + 1" },
		{ "didf", "x = 1_000", "x = " },
		{ "didf", "x = 1.5e-3", "x = " },
		{ "dadf", "width: 50%", "width: " },
	})
end

T["number"]["the minus of a subtraction is not a sign"] = function()
	check_all({
		{ "dadf", "n-1", "n-" },
		{ "dadf", "f(n)-1", "f(n)-" },
		{ "dadf", "return -1", "return " },
	})
end

T["number"]["digits in a name are not a number"] = function()
	check_all({ { "didf", "utf8 x2 10", "utf8 x2 " } })
end

T["url"] = MiniTest.new_set()

T["url"]["stops where the address does"] = function()
	check_all({
		{ "diuf", "see https://a.b/c, ok", "see , ok" },
		{ "diuf", "see https://a.b/c.", "see ." },
		{ "diuf", "[x](https://a.b/c?d=1&e=2#f)", "[x]()" },
		{ "diuf", '<a href="https://a.b">', '<a href="">' },
		{ "diuf", "https://en.wikipedia.org/wiki/Foo_(bar) x", " x" },
		{ "dauf", "git+ssh://git@a.b:22/c.git x", " x" },
	})
end

-- =============================================================================
-- Keys and values
-- =============================================================================

T["key and value"] = MiniTest.new_set()

T["key and value"]["in code"] = function()
	check_all({
		{ "dikf", "local total = price * 2", "local  = price * 2", "lua" },
		{ "dakf", "local total = price * 2", "local price * 2", "lua" },
		{ "divf", "local total = price * 2", "local total = ", "lua" },
		{ "divf", "return { a = 1, b = 2 }", "return { a = , b = 2 }", "lua" },
		{ "davf", "return { a = 1, b = 2 }", "return { a =  b = 2 }", "lua" },
		{ "divf", "int x = f(1, 2);", "int x = ;", "c" },
		{ "davf", "int x = f(1, 2);", "int x = ", "c" },
		{ "divf", "x += 2;", "x += ;", "c" },
	})
end

T["key and value"]["comparisons and conditions have none"] = function()
	check_all({
		{ "divf", "if a == b then c = 1 end", "if a == b then c =  end", "lua" },
		{ "divf", "int f() { return a == b ? c : d; }", "int f() { return a == b ? c : d; }", "c" },
	})
end

T["key and value"]["a value over several lines"] = function()
	local result = press("divf", { "local t = {", "  1,", "}", "x()" }, { filetype = "lua" })
	expect.equality(result.lines, { "local t = ", "x()" })
end

T["key and value"]["without a parser, from the text of the line"] = function()
	check_all({
		{ "divf", "name = some value", "name = " },
		{ "dikf", "  name: some value", "  : some value" },
		{ "dakf", "name = some value", "some value" },
		{ "divf", '"name": "x",', '"name": ,' },
		{ "davf", '"name": "x",', '"name": ' },
		{ "divf", "# name = x", "# name = x" },
		{ "divf", "a == b", "a == b" },
		{ "divf", "https://a.b", "https://a.b" },
	})
end

-- =============================================================================
-- Indentation
-- =============================================================================

T["indent"] = MiniTest.new_set()

local BLOCK = {
	"if a then", -- 1
	"  b()",
	"",
	"  if c then", -- 4
	"    d()", -- 5
	"  end",
	"end", -- 7
	"x()",
}

T["indent"]["inside is the block, around takes the lines that open and close it"] = function()
	local inner, around = { cursor = { 5, 4 } }, { cursor = { 4, 2 } }
	expect.equality(
		press("diif", BLOCK, inner).lines,
		{ "if a then", "  b()", "", "  if c then", "  end", "end", "x()" }
	)
	expect.equality(press("daif", BLOCK, around).lines, { "if a then", "  b()", "", "end", "x()" })
	expect.equality(press("diif", BLOCK, { cursor = { 2, 2 } }).lines, { "if a then", "end", "x()" })
	expect.equality(press("daif", BLOCK).lines, { "x()" })
end

T["indent"]["around leaves a line that only follows"] = function()
	local python = { "if a:", "    b()", "", "c()" }
	expect.equality(press("daif", python).lines, { "", "c()" })
	local js = { "if (a) {", "\tb()", "} else {", "\tc()", "}" }
	expect.equality(press("daif", js).lines, { "} else {", "\tc()", "}" })
end

T["indent"]["blocks that start on the same line have their own labels"] = function()
	local lines = { "a", "        b", "    c", "d" }
	expect.equality(press("diif", lines).lines, { "a", "d" })
	expect.equality(press("diij", lines).lines, { "a", "    c", "d" })
end

T["indent"]["works on whole lines"] = function()
	expect.equality(press("yiif", BLOCK, { cursor = { 5, 4 } }).register, "    d()\n")
	expect.equality(press("viifd", BLOCK, { cursor = { 5, 4 } }).lines[5], "  end")
	expect.equality(press(">iif", { "a", " b", " c" }, {}).lines, { "a", "\t b", "\t c" })
	-- Like cc, which keeps the indentation
	expect.equality(press("ciifnew<Esc>", { "a", " b", " c", "d" }).lines, { "a", " new", "d" })
end

T["indent"][". repeats"] = function()
	local lines = { "a", "  b", "c", "  d", "e" }
	expect.equality(press("diifj.", lines).lines, { "a", "c", "e" })
end

-- =============================================================================
-- Whole file
-- =============================================================================

T["file"] = MiniTest.new_set()

T["file"]["needs no label"] = function()
	local lines = { "", "a", "", "b", "" }
	expect.equality(press("yag", lines).register, "\na\n\nb\n\n")
	expect.equality(press("yig", lines).register, "a\n\nb\n")
	expect.equality(press("dag", lines).lines, { "" })
	expect.equality(press("gUig", lines).lines, { "", "A", "", "B", "" })
	-- Also the part that is off the screen
	local long = vim.fn["repeat"]({ "x" }, 300)
	expect.equality(#press("yag", long, { cursor = { 150, 0 } }).register, 600)
end

T["file"]["leaves the cursor when yanking"] = function()
	expect.equality(press("yag", { "a", "b", "c" }, { cursor = { 2, 0 } }).cursor, { 2, 0 })
end

-- =============================================================================
-- Subwords
-- =============================================================================

T["subword"] = MiniTest.new_set()

T["subword"]["parts of a name"] = function()
	local parts = {}
	local matches = require("smart-motion.utils.matches")
	local pattern = require("smart-motion.consts").SUBWORD_PATTERN
	for text in matches("getHTTPResponse2 snake_case SCREAMING_CASE x.y caf\195\169Bar \195\137tat A1b", pattern) do
		table.insert(parts, text)
	end
	expect.equality(parts, {
		"get",
		"HTTP",
		"Response",
		"2",
		"snake",
		"case",
		"SCREAMING",
		"CASE",
		"x",
		"y",
		"caf\195\169",
		"Bar",
		"\195\137tat",
		"A",
		"1",
		"b",
	})
end

T["subword"]["ignorecase does not matter"] = function()
	vim.o.ignorecase = true
	local matches = require("smart-motion.utils.matches")
	local first = matches("getName", require("smart-motion.consts").SUBWORD_PATTERN)()
	vim.o.ignorecase = false
	expect.equality(first, "get")
end

T["subword"]["text object"] = function()
	check_all({
		{ "diSf", "fooBarBaz", "BarBaz" },
		{ "diSj", "fooBarBaz", "fooBaz" },
		{ "ciSjNew<Esc>", "fooBarBaz", "fooNewBaz" },
		{ "diSj", "foo_bar_baz", "foo__baz" },
		{ "daSj", "foo_bar_baz", "foo_baz" },
		{ "daSf", "foo_bar_baz", "bar_baz" },
		{ "daSd", "foo_bar_baz", "foo_bar" },
		{ "daSf", "a->b", "->b" },
	})
end

T["subword"]["motions"] = function()
	expect.equality(press("]wf", "fooBarBaz").cursor, { 1, 3 })
	expect.equality(press("]wj", "fooBarBaz").cursor, { 1, 6 })
	expect.equality(press("[wf", "fooBarBaz", { cursor = { 1, 6 } }).cursor, { 1, 3 })
	expect.equality(press("d2]w", "fooBarBaz").lines, { "Baz" })
	expect.equality(press("d]wf", "fooBarBaz").lines, { "fooBaz" })
	expect.equality(press("v]wfd", "fooBarBaz").lines, { "arBaz" })
end

T["subword"]["the words preset can use them"] = function()
	local result = helpers.press("wf", {
		lines = { "fooBarBaz" },
		cursor = { 1, 0 },
		config = {
			presets = {
				words = { w = { options = { word_pattern = require("smart-motion.consts").SUBWORD_PATTERN } } },
			},
		},
	})
	expect.equality(result.cursor, { 1, 3 })
end

-- =============================================================================
-- With the rest
-- =============================================================================

T["others"] = MiniTest.new_set()

T["others"]["surround wraps an object"] = function()
	check_all({
		{ "ysikf)", "local total = 1", "local (total) = 1", "lua" },
		{ "ysiSj)", "fooBarBaz", "foo(Bar)Baz" },
	})
end

T["others"]["ds and cs leave what has no delimiters alone"] = function()
	check_all({ { "dsdf", "x = 10", "x = 10" }, { "dsSf", "fooBar", "fooBar" } })
end

return T
