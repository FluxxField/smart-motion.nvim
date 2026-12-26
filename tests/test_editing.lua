-- Actions that change text, with real keys: buffers that cannot change, several places at once,
-- pairs, and what `.` and the registers have afterwards
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local PRESETS = {
	words = true,
	lines = true,
	search = true,
	delete = true,
	yank = true,
	change = true,
	paste = true,
	surround = true,
	treesitter = true,
	objects = true,
	misc = true,
	multi_edit = true,
}

---@param keys string
---@param lines string[]
---@param opts? { cursor?: integer[], before?: string, config?: table }
local function press(keys, lines, opts)
	opts = opts or {}
	return helpers.press(keys, {
		lines = lines,
		cursor = opts.cursor or { 1, 0 },
		before = opts.before,
		config = vim.tbl_extend("force", { presets = PRESETS }, opts.config or {}),
	})
end

local function lines_after(...)
	return press(...).lines
end

T["a buffer that cannot change"] = MiniTest.new_set()
T["a buffer that cannot change"]["says so, and leaves the registers alone"] = MiniTest.new_set({
	parametrize = {
		{ "dww" },
		{ "dwf" },
		{ "dd" },
		{ "cwf" },
		{ "ds(<CR>" },
		{ "cs(<CR>]" },
		{ "ysiwf)" },
		{ "yss)" },
		{ "gmdfj<CR>" },
		{ "gs*fj<CR>d" },
		{ "gs*fj<CR>S)" },
		{ "jrdwf" },
		{ "pwf" },
		{ "viwS)" },
	},
})

T["a buffer that cannot change"]["says so, and leaves the registers alone"]["and the cursor"] = function(keys)
	local result = press(keys, { "one (two) three", "four" }, {
		before = [[
			vim.fn.setreg('"', "kept")
			vim.bo.modifiable = false
		]],
	})
	expect.equality(result.lines, { "one (two) three", "four" })
	expect.equality(result.register, "kept")
	expect.no_equality(result.messages:find("E21: Cannot make changes, 'modifiable' is off", 1, true), nil)
end

T["a buffer that cannot change"]["still yanks"] = function()
	expect.equality(press("yww", { "one two" }, { before = "vim.bo.modifiable = false" }).register, "one")
end

T["change several"] = MiniTest.new_set()

T["change several"]["types in all of them, also at the end of the line"] = function()
	expect.equality(lines_after("gs*jdk<CR>cX<Esc>", { "one two three four" }), { "one X X X" })
	expect.equality(lines_after("gs*jd<CR>cnew<Esc>", { "a bb cc", "dd" }), { "a new new", "dd" })
	expect.equality(lines_after("gs*jd<CR>cnew<Esc>", { "a bb", "cc" }), { "a new", "new" })
end

T["change several"]["is one undo"] = function()
	expect.equality(lines_after("gs*jd<CR>cnew<Esc>u", { "a bb cc", "dd" }), { "a bb cc", "dd" })
end

T["change several"]["treats pieces without a gap as one"] = function()
	expect.equality(lines_after("gs*jd<CR>cX<Esc>", { "a foo(b)" }), { "a Xb)" })
end

T["several places"] = MiniTest.new_set()

T["several places"]["d puts everything in the register at once"] = function()
	local result = press("dw*fj<CR>", { "one two three four" })
	expect.equality(result.lines, { "one   four" })
	expect.equality(result.register, "two\nthree")
end

T["several places"]["gmd and gmy use the registers like d and y"] = function()
	local result = press("gmdfj<CR>", { "one two three" })
	expect.equality(result.lines, { "  three" })
	expect.equality(result.register, "one\ntwo")
	expect.equality(press("gmyfj<CR>:put 0<CR>", { "one two" }).lines, { "one two", "one", "two" })
	expect.equality(press('"agmdfj<CR>:put a<CR>', { "one two" }).lines, { " ", "one", "two" })
end

T["a remote delete before the cursor keeps its place"] = function()
	expect.equality(press("rdlfx", { "a", "b", "cde" }, { cursor = { 3, 1 } }).lines[2], "ce")
	-- A motion can also have its target on the line of the cursor
	local before = [[
		require("smart-motion").motions.register("Q", {
			collector = "lines", extractor = "words", filter = "filter_words_before_cursor", modifier = "weight_distance",
			visualizer = "hint_start", action = "remote_delete", map = true, modes = { "n" },
		})
	]]
	expect.equality(press("Qfx", { "one two three" }, { cursor = { 1, 8 }, before = before }).lines, { "one  hree" })
end

T["pairs"] = MiniTest.new_set()

T["pairs"]["with only a space in them"] = function()
	expect.equality(lines_after("ds{<CR>", { "a { } b" }, { cursor = { 1, 2 } }), { "a  b" })
	expect.equality(lines_after("cs{<CR>]", { "a { } b" }, { cursor = { 1, 2 } }), { "a [] b" })
	expect.equality(lines_after("ds{<CR>", { "a {} b" }, { cursor = { 1, 2 } }), { "a  b" })
	expect.equality(lines_after("ds{<CR>", { "a {  } b" }, { cursor = { 1, 2 } }), { "a  b" })
	expect.equality(lines_after("ds{<CR>", { "a { x } b" }, { cursor = { 1, 2 } }), { "a x b" })
end

T["pairs"]["a tag closes with its name only"] = function()
	expect.equality(lines_after('ysiw<CR>tdiv class="x"<CR>', { "word two" }), { '<div class="x">word</div> two' })
	expect.equality(lines_after("ysiw<CR>t<LT>b><CR>", { "word two" }), { "<b>word</b> two" })
end

T["pairs"]["S leaves out the last character with selection=exclusive"] = function()
	local before = "vim.o.selection = 'exclusive'"
	expect.equality(lines_after("vllS)", { "abcd" }, { before = before }), { "(ab)cd" })
	expect.equality(lines_after("v$S)", { "abcd" }, { before = before }), { "(abcd)" })
	expect.equality(lines_after("vllS)", { "abcd" }), { "(abc)d" })
end

T["pairs"]["whole lines get a pair on lines of its own"] = function()
	expect.equality(
		lines_after("ysii{", { "a", "  b", "  c", "d" }, { cursor = { 2, 2 }, config = { auto_select_target = true } })[2],
		"  {"
	)
end

-- Each of these is what Vim does with the same keys
T["the inside of a pair over several lines"] = MiniTest.new_set({
	parametrize = {
		{ "di{", { "f {", "  g", "  h", "}" }, { "f {", "}" }, "  g\n  h\n" },
		{ "ci{new<Esc>", { "f {", "  g", "}" }, { "f {", "  new", "}" }, "  g\n" },
		{ "vi{d", { "f {", "  g", "}" }, { "f {", "}" }, "  g\n" },
		{ "ci{new<Esc>", { "f {", "", "}" }, { "f {", "new", "}" }, "\n" },
		{ "di{", { "f {", "}" }, { "f {", "}" }, "" },
		{ "ci{new<Esc>", { "f {", "}" }, { "f {", "new}" }, "" },
		{ "di{", { "f {", "  a }" }, { "f {", "}" }, "  a " },
		{ "ci{new<Esc>", { "f {", "  a }" }, { "f {", "new}" }, "  a " },
		{ "di{", { "f {a", "  b", "  }" }, { "f {", "  }" }, "a\n  b" },
		{ "ci{new<Esc>", { "f {a", "  b", "  }" }, { "f {new", "  }" }, "a\n  b" },
		{ "da{", { "f {", "  g", "}" }, { "f " }, "{\n  g\n}" },
		{ "dit", { "<a>b", "</a>" }, { "<a></a>" }, "b\n" },
		{ "citnew<Esc>", { "<a>", "b", "</a>" }, { "<a>new</a>" }, "\nb\n" },
		{ "vitd", { "<a>", "b", "</a>" }, { "<a></a>" }, "\nb\n" },
	},
})

T["the inside of a pair over several lines"]["is what Vim takes"] = function(keys, lines, wanted, register)
	-- With one pair, there is nothing to pick
	local result = press(keys, lines, { cursor = { 1, 2 }, config = { auto_select_target = true } })
	expect.equality(result.lines, wanted)
	expect.equality(result.register, register)
end

T["on a bracket, its own pair is meant"] = function()
	for _, col in ipairs({ 3, 5 }) do
		expect.equality(lines_after("di(<CR>", { "(a (b))" }, { cursor = { 1, col } }), { "(a ())" })
	end
	expect.equality(lines_after("di(<CR>", { "(a (b))" }, { cursor = { 1, 0 } }), { "()" })
end

T["`.` repeats a new function or tag name"] = function()
	expect.equality(lines_after("csf<CR>new<Esc>:2<CR>.", { "foo(a)", "bar(b)" }), { "new(a)", "new(b)" })
	expect.equality(lines_after("cst<CR>p<Esc>:2<CR>.", { "<b>x</b>", "<i>y</i>" }), { "<p>x</p>", "<p>y</p>" })
end

T["counts on objects"] = MiniTest.new_set({
	parametrize = {
		{ "d2i(", "(a ())", "()" },
		{ "2di(", "(a ())", "()" },
		{ "d3a(", "x (a (b (c)))", "x " },
		{ "v2i(d", "(a (b))", "()" },
		{ "gU2i(", "(a (b))", "(A (B))" },
		{ "2ds)", "(a (b))", "a (b)" },
		{ "c2i(new<Esc>", "(a (b))", "(new)" },
		{ "d5i(", "(a (b))", "(a (b))" },
	},
})

T["counts on objects"]["take the pair that many levels out"] = function(keys, line, wanted)
	expect.equality(lines_after(keys, { line }, { cursor = { 1, #line:match("^.*%(") } }), { wanted })
end

T["an argument does not swap with one that is in it"] = function()
	local function swap(keys)
		return lines_after(keys, { "f(a, g(b), c)" }, { before = "vim.bo.filetype = 'lua'" })
	end
	-- After g(b), only a and c are left
	expect.equality(swap("saajf"), { "f(g(b), a, c)" })
	expect.equality(swap("saajj"), { "f(a, c, g(b))" })
	-- After b, also a and c
	expect.equality(swap("saakj"), { "f(a, g(c), b)" })
end

T["yank_until and change_until stop before the target"] = function()
	local before = [[
		for key, action in pairs({ Q = "yank_until", Z = "change_until" }) do
			require("smart-motion").motions.register(key, {
				collector = "lines", extractor = "words", filter = "filter_words_after_cursor", modifier = "weight_distance",
				visualizer = "hint_start", action = action, map = true, modes = { "n" },
			})
		end
	]]
	expect.equality(press("Qj", { "one two three" }, { before = before }).register, "one two ")
	expect.equality(press("Zjnew <Esc>", { "one two three" }, { before = before }).lines, { "new three" })
end

T["yy shows what it yanked, as long as the settings say"] = function()
	helpers.setup_plugin({ presets = { yank = true }, yank_highlight_duration = 50 })
	local bufnr = helpers.create_buf({ "one", "two" })
	helpers.set_cursor(2, 0)

	require("smart-motion.actions.yank_line").run()
	local ns = vim.api.nvim_get_namespaces().smart_motion_yank
	local marks = vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, {})
	expect.equality(#marks, 1)
	expect.equality(marks[1][2], 1)

	vim.wait(500, function()
		return #vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, {}) == 0
	end)
	expect.equality(#vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, {}), 0)
end

T["remote"] = MiniTest.new_set()

T["remote"]["rdw and ryw reach words on the line of the cursor"] = function()
	local lines = { "one two three", "four" }
	-- The nearest word has the first label: four is one line away and two is four columns
	local result = press("rdwj", lines, { cursor = { 1, 0 } })
	expect.equality({ result.lines[1], result.cursor, result.register }, { "one  three", { 1, 0 }, "two" })
	result = press("rywf", lines, { cursor = { 1, 8 } })
	expect.equality({ result.lines, result.cursor, result.register }, { lines, { 1, 8 }, "two" })
end

return T
