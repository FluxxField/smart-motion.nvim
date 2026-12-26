-- ds and cs of the surround preset, typed with real keys
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local PRESETS = {
	surround = true, delete = true, change = true, yank = true, words = true, lines = true, search = true,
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

T["the pair around the cursor"] = MiniTest.new_set()

T["the pair around the cursor"]["is meant when the replacement follows straight away"] = function()
	check({
		{ "cs(]", NESTED, IN_C, "a(b) foo(bar[c]) d(e)" },
		{ "cs([", NESTED, IN_C, "a(b) foo(bar[ c ]) d(e)" },
		{ "cs((", NESTED, IN_C, "a(b) foo(bar( c )) d(e)" },
		{ "cs(]", NESTED, { 1, 10 }, "a(b) foo[bar(c)] d(e)" },
		{ "cs(]", NESTED, { 1, 0 }, "a[b] foo(bar(c)) d(e)" },
		{ "cs(]", NESTED, { 1, 20 }, "a(b) foo(bar(c)) d[e]" },
		{ "cs\"'", [["a" "b" "c"]], { 1, 5 }, [["a" 'b' "c"]] },
		{ "csq`", [["a" 'b' "c"]], { 1, 5 }, [["a" `b` "c"]] },
	})
end

T["the pair around the cursor"]["is what Enter takes"] = function()
	check({
		{ "cs(<CR>]", NESTED, IN_C, "a(b) foo(bar[c]) d(e)" },
		{ "ds(<CR>", NESTED, IN_C, "a(b) foo(barc) d(e)" },
		{ "di(<CR>", NESTED, IN_C, "a(b) foo(bar()) d(e)" },
		-- The only pair on screen is already picked when Enter comes
		{ "cs(<CR>]", "a(b)", { 1, 2 }, "a[b]" },
	})
end

T["the pair around the cursor"]["is what repeating the key takes"] = function()
	check({
		{ "ds((", NESTED, IN_C, "a(b) foo(barc) d(e)" },
		{ "ds))", NESTED, IN_C, "a(b) foo(barc) d(e)" },
		{ "dsqq", [["a" 'b' "c"]], { 1, 5 }, [["a" b "c"]] },
		{ "dstt", "<b>x</b> <i>y</i>", { 1, 12 }, "<b>x</b> y" },
		{ "di((", NESTED, IN_C, "a(b) foo(bar()) d(e)" },
	})
end

T["the pair around the cursor"]["is not the one that ends just before it"] = function()
	check({ { "ds((", "a(b) c(d)", { 1, 4 }, "a(b) cd" } })
end

T["the pair around the cursor"]["is meant right after another motion too"] = function()
	local opts = { config = { flow_state_timeout_ms = 5000 } }
	-- w and a label start the flow, and end on the c
	check({
		{ "wjcs(]", "x y bar(c (d)) z(e)", { 1, 0 }, "x y bar[c (d)] z(e)" },
	}, opts)
	check({ { "wfysiw)", "one two three", { 1, 0 }, "one (two) three" } }, opts)
end

T["the pair around the cursor"]["can start and end outside the window"] = function()
	local before, after = { "x = {" }, { "x = [" }
	for i = 1, 100 do
		before[#before + 1], after[#after + 1] = "  a" .. i .. " {b},", "  a" .. i .. " {b},"
	end
	before[#before + 1], after[#after + 1] = "}", "]"
	check({ { "cs{]", before, { 50, 2 }, after }, { "ds{{", before, { 50, 2 }, vim.list_extend({ "x = " }, vim.list_extend(vim.list_slice(before, 2, 101), { "" })) } })
end

T["the pair around the cursor"]["is found in comments and strings too"] = function()
	check({
		{ "cs(]", { "f(x) -- see (this) one", "g(y)" }, { 1, 14 }, { "f(x) -- see [this] one", "g(y)" } },
		{ "cs(]", { 'f("a (b) c")', "g(y)" }, { 1, 6 }, { 'f("a [b] c")', "g(y)" } },
		{ "cs(]", { "-- (", "f(x) -- )", "g(y)" }, { 2, 2 }, { "-- (", "f[x] -- )", "g(y)" } },
		{ "cs\"'", { 'f("x") -- see "this" one' }, { 1, 16 }, { "f(\"x\") -- see 'this' one" } },
	}, { before = "vim.bo.filetype = 'lua'" })
end

T["other pairs"] = MiniTest.new_set()

T["other pairs"]["still have a label"] = function()
	-- Labels go to the closest first: c, bar(c), e, b
	check({
		{ "cs(j]", NESTED, IN_C, "a(b) foo[bar(c)] d(e)" },
		{ "ds(j", NESTED, IN_C, "a(b) foobar(c) d(e)" },
	})
end

T["other pairs"]["never have a delimiter as label"] = function()
	check({ { "cs(]", NESTED, IN_C, "a(b) foo(bar[c]) d(e)" } }, { config = { keys = "]fj" } })
end

T["functions"] = MiniTest.new_set()

T["functions"]["work without the treesitter preset"] = function()
	check({
		{ "dsff", "a(b) foo(bar(c)) d(e)", IN_C, "a(b) foo(c) d(e)" },
		{ "csffx<Esc>", "a(b) foo(bar(c)) d(e)", IN_C, "a(b) foo(x(c)) d(e)" },
	})
end

T["functions"]["have names that are not ASCII"] = function()
	check({
		{ "dsff", "naïve(x)", { 1, 0 }, "x" },
		{ "dsff", "a = données.lire(x)", { 1, 4 }, "a = x" },
		{ "dsff", "→f(x)", { 1, 3 }, "→x" },
	})
end

T["functions"]["skip brackets in strings"] = function()
	check({
		{ "dsff", 'print(")")', { 1, 0 }, '")"' },
		{ "dsff", "f('(', a)", { 1, 0 }, "'(', a" },
		{ "dsff", 'f("\\")", a)', { 1, 0 }, '"\\")", a' },
		{ "dsff", 'x = "see f(y)"', { 1, 9 }, 'x = "see y"' },
		{ "dsff", { "-- don't", "f(a,", "  ')')" }, { 2, 0 }, { "-- don't", "a,", "  ')'" } },
	})
end

T["quotes"] = function()
	check({
		{ 'di""', [[x = "a\\" y "b"]], { 1, 5 }, [[x = "" y "b"]] },
		{ 'di""', [[x = "a\"b" y]], { 1, 5 }, [[x = "" y]] },
	})
end

T["functions"]["leave if and af to the treesitter preset"] = function()
	-- Vim has no `if`, so nothing happens
	check({ { "dif", NESTED, IN_C, NESTED } })
end

T["b and B"] = function()
	check({
		{ "dsbb", NESTED, IN_C, "a(b) foo(barc) d(e)" },
		{ "csb]", NESTED, IN_C, "a(b) foo(bar[c]) d(e)" },
		{ "csBb", "x {a}", { 1, 3 }, "x (a)" },
		{ "csbB", "x (a)", { 1, 3 }, "x {a}" },
		{ "yssb", "a", { 1, 0 }, "(a)" },
	})
end

T["undo"] = MiniTest.new_set()

T["undo"]["takes back the surround and not the change before it"] = function()
	local cases = {}
	for _, keys in ipairs({ "cs(]", "ds((", "ysiw)", "yss)", "ysiW)", "gza)", "VS)", "vS)", "csffy<Esc>" }) do
		table.insert(cases, { { "x", keys, "u" }, "xa(b) c(d)", { 1, 0 }, "a(b) c(d)" })
	end
	check(cases)
	check({
		{ { "x", "cstem<Esc>", "u" }, "x<b>a</b>", { 1, 0 }, "<b>a</b>" },
		{ { "x", "cst", "e", "m", "<Esc>", "u" }, "x<b>a</b>", { 1, 0 }, "<b>a</b>" },
		{ { "x", "csf<CR>", "y", "<Esc>", "u" }, "x  a(b) c(d)", { 1, 0 }, "  a(b) c(d)" },
	})
end

T["undo"]["takes back an action on several targets in one step"] = function()
	check({
		{ { "x", "ds(*fj<CR>" }, "xa(b) c(d)", { 1, 0 }, "ab cd" },
		{ { "x", "ds(*fj<CR>", "u" }, "xa(b) c(d)", { 1, 0 }, "a(b) c(d)" },
		{ { "x", "dw*fj<CR>", "u" }, "xone two three four", { 1, 0 }, "one two three four" },
	})
end

T["repeat"] = MiniTest.new_set()

T["repeat"][". uses the same pair again"] = function()
	check({
		{ { "cs(]", "G$h", "." }, { "a(b) c(d)", "e(f) g(h)" }, { 1, 2 }, { "a[b] c(d)", "e(f) g[h]" } },
		{ { "cs(f]", "G$h", "." }, { "a(b)", "e(f) g(h)" }, { 1, 2 }, { "a[b]", "e(f) g[h]" } },
		{ { "ds((", "G$h", "." }, { "a(b) c(d)", "e(f) g(h)" }, { 1, 2 }, { "ab c(d)", "e(f) gh" } },
		{ { "ysiw)", "G$", "." }, { "one two", "three four" }, { 1, 1 }, { "(one) two", "three (four)" } },
		{ { "gza)", "G$", "." }, { "one two", "three four" }, { 1, 1 }, { "(one) two", "three (four)" } },
		{ { "yss)", "G$", "." }, { "one two", " three four" }, { 1, 1 }, { "(one two)", " (three four)" } },
		{ { "ysiW)", "G$", "." }, { "a-b", "c d-e" }, { 1, 1 }, { "(a-b)", "c (d-e)" } },
		{ { "ysiw<CR>tem<CR>", "G", "." }, { "a", "b" }, { 1, 0 }, { "<em>a</em>", "<em>b</em>" } },
	})
end

T["repeat"][". does nothing after a cancelled surround of a Vim motion"] = function()
	check({ { { "ysiW", "<Esc>", "." }, "a-b", { 1, 0 }, "a-b" } })
end

T["change tag"] = function()
	check({
		{ "cstem<Esc>", "<b>x</b>", { 1, 3 }, "<em>x</em>" },
		{ { "cst", "e", "m", "<Esc>" }, "<b>x</b>", { 1, 3 }, "<em>x</em>" },
		{ "cstem<Esc>", '<b class="a">x</b>', { 1, 14 }, '<em class="a">x</em>' },
		{ "csttem<Esc>", "<b><i>x</i></b>", { 1, 6 }, "<b><em>x</em></b>" },
		{ "cst<CR>my-tag<Esc>", "<b>a</b><i>x</i>", { 1, 11 }, "<b>a</b><my-tag>x</my-tag>" },
		{ { "cstj", "a", "b", "<Esc>" }, "<b><i>x</i></b>", { 1, 6 }, "<ab><i>x</i></ab>" },
		{ "cstbig<Esc>", { "<b>", "x", "</b>" }, { 2, 0 }, { "<big>", "x", "</big>" } },
	})
end

return T
