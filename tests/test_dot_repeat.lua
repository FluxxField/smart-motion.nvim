-- `.` repeats the last change, whether SmartMotion or Vim made it. Driven by real keys.
-- With the test config the nearest target is labelled "f" and the next one "j".

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local ALL_PRESETS = {
	words = true,
	lines = true,
	search = true,
	delete = true,
	yank = true,
	change = true,
	misc = true,
}

local T = MiniTest.new_set()

--- Press keys in a fresh Neovim and return { lines, cursor, register }.
local function run(keys, lines, cursor, config, before)
	return helpers.press(keys, {
		lines = lines,
		cursor = cursor,
		config = vim.tbl_extend("force", { presets = ALL_PRESETS }, config or {}),
		before = before,
	})
end

--- Same, but return only the lines.
local function press(...)
	return run(...).lines
end

-- =============================================================================
-- Changes Vim makes itself
-- =============================================================================

T["vim changes"] = MiniTest.new_set()

T["vim changes"]["x"] = function()
	expect.equality(press("x.", { "abcdef" }, { 1, 0 }), { "cdef" })
end

T["vim changes"]["typed text"] = function()
	expect.equality(press("Aab<Esc>.", { "x" }, { 1, 0 }), { "xabab" })
end

T["vim changes"]["d2w"] = function()
	expect.equality(press("d2w.", { "a b c d e" }, { 1, 0 }), { "e" })
end

T["vim changes"]["dd"] = function()
	expect.equality(press("dd.", { "a", "b", "c" }, { 1, 0 }), { "c" })
end

T["vim changes"]["a jump in between does not change what is repeated"] = function()
	expect.equality(press("xwf.", { "abc def ghi" }, { 1, 0 }), { "bc ef ghi" })
end

-- =============================================================================
-- Operator + label
-- =============================================================================

T["labels"] = MiniTest.new_set()

T["labels"]["dww deletes the word under the cursor again"] = function()
	expect.equality(press("dwwG0.", { "one two", "three four" }, { 1, 0 }), { " two", " four" })
	expect.equality(press("dww$.", { "one two three" }, { 1, 0 }), { " two thre" })
end

T["labels"]["dw + label deletes the word under the cursor"] = function()
	expect.equality(press("dwf0.", { "one two three" }, { 1, 0 }), { "  three" })
end

T["labels"]["between words it takes the next word"] = function()
	expect.equality(press("dww.", { "one two three" }, { 1, 0 }), { "  three" })
end

T["labels"]["dj + label deletes the current line"] = function()
	expect.equality(press("djfgg.", { "a", "b", "c" }, { 1, 0 }), { "c" })
end

T["labels"]["cww types the same text again"] = function()
	expect.equality(press("cwwnew<Esc>G0.", { "one two", "three four" }, { 1, 0 }), { "new two", "new four" })
end

T["labels"]["cw + label types the same text again"] = function()
	expect.equality(press("cwfnew<Esc>0.", { "one two three" }, { 1, 0 }), { "new new three" })
end

T["labels"]["cw types at the end of a line"] = function()
	expect.equality(press("cwfnew<Esc>", { "one two" }, { 1, 0 }), { "one new" })
end

T["labels"]["cj + label types the same line again"] = function()
	expect.equality(
		press("cjfnew<Esc>gg.", { "  a", "b", "c" }, { 1, 0 }, nil, "vim.o.autoindent = true"),
		{ "  new", "new", "c" }
	)
end

T["labels"]["a change is one undo step"] = function()
	expect.equality(press("cwwnew<Esc>u", { "one two" }, { 1, 0 }), { "one two" })
end

T["labels"]["a change can be repeated many times"] = function()
	expect.equality(press("cwwx<Esc>ll.ll.", { "a b c d" }, { 1, 0 }), { "x x x d" })
end

T["labels"]["it can be repeated many times and undone one at a time"] = function()
	expect.equality(press("dww...", { "a b c d e" }, { 1, 0 }), { "    e" })
	expect.equality(press("dww..uu", { "a b c d e" }, { 1, 0 }), { " b c d e" })
end

T["labels"]["it still works after an undo"] = function()
	expect.equality(press("dwwuG0.", { "one two", "three four" }, { 1, 0 }), { "one two", " four" })
end

T["labels"]["a change that Vim refused does not affect the next one"] = function()
	local locked = 'vim.bo.modifiable = false vim.keymap.set("n", "Q", function() vim.bo.modifiable = true end)'
	expect.equality(press("cww<Esc>Qdww$.", { "one two three" }, { 1, 0 }, nil, locked), { " two thre" })
end

T["labels"]["yanks are not repeated"] = function()
	expect.equality(press("xyww.", { "abc def" }, { 1, 0 }), { "c def" })
end

T["labels"]["a later change replaces it"] = function()
	expect.equality(press("dwwx.", { "one two three" }, { 1, 0 }), { "wo three" })
end

T["labels"]["a cancelled operator does not replace it"] = function()
	expect.equality(press("xdw<Esc>.", { "abc def" }, { 1, 0 }), { "c def" })
end

-- =============================================================================
-- Operator + search: from the cursor to the same numbered match
-- =============================================================================

T["searches"] = MiniTest.new_set()

T["searches"]["dt repeats with the same text"] = function()
	expect.equality(press("dtxxfG0.", { "one xx two", "three xx four" }, { 1, 0 }), { "xx two", "xx four" })
end

T["searches"]["the second label repeats as the second match"] = function()
	expect.equality(press("dtxxjG0.", { "a xx b xx c", "d xx e xx f" }, { 1, 0 }), { "xx c", "xx f" })
end

T["searches"]["a count repeats as the same count"] = function()
	expect.equality(press("d2txxG0.", { "a xx b xx c", "d xx e xx f" }, { 1, 0 }), { "xx c", "xx f" })
end

T["searches"]["df includes the match"] = function()
	expect.equality(press("dfxxjG0.", { "one xx two", "three xx four" }, { 1, 0 }), { " two", " four" })
end

T["searches"]["dT goes backwards"] = function()
	expect.equality(press("dTxxfG$.", { "one xx two", "three xx four" }, { 1, 9 }), { "one xxo", "three xxr" })
end

T["searches"]["ct types the same text again"] = function()
	expect.equality(
		press("ctxxfnew <Esc>G0.", { "one xx two", "three xx four" }, { 1, 0 }),
		{ "new xx two", "new xx four" }
	)
end

T["counts"] = MiniTest.new_set()

T["counts"]["cw on blank space, repeated on a word, stops at the end of the word"] = function()
	expect.equality(press("c1w7<Esc>G0.", { "  one", "two three" }, { 1, 0 }), { "7one", "7 three" })
	expect.equality(press("c1w7<Esc>G0.", { "one two", "  three" }, { 1, 0 }), { "7 two", "7three" })
end

T["counts"]["every repeat looks at the text again"] = function()
	-- Blank space first, then twice on a word, where an empty line is not a word
	local lines = { "  a b", "one", "", "two", "six", "", "ten" }
	expect.equality(press("c2w7<Esc>2G0.3G0.", lines, { 1, 0 }), { "7b", "7", "7" })
end

T["counts"]["a count is gone for the next motion without one"] = function()
	expect.equality(
		press("d2wdwf", { "one two three four five" }, { 1, 0 }),
		press("dwf", { "three four five" }, { 1, 0 })
	)
end

T["searches"]["nothing happens without a match"] = function()
	expect.equality(press("dtxxfG0.", { "one xx two", "three four" }, { 1, 0 }), { "xx two", "three four" })
end

T["searches"]["ct does not type anything without a match"] = function()
	expect.equality(
		press("ctxxfnew <Esc>G0.", { "one xx two", "three four" }, { 1, 0 }),
		{ "new xx two", "three four" }
	)
	-- and does not run it as commands either
	expect.equality(press("ctxxfdd<Esc>G0.", { "one xx two", "three four" }, { 1, 0 }), { "ddxx two", "three four" })
end

T["searches"]["ct without a match says so on one line"] = function()
	local keep_message = [[vim.keymap.set("n", "Q", function()
		vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(vim.fn.execute("1messages"), "\n", { trimempty = true }))
	end)]]
	local lines = press("ctxxfnew <Esc>G0.Q", { "one xx two", "three four" }, { 1, 0 }, nil, keep_message)
	expect.equality(lines, { "SmartMotion: nothing to repeat here" })
end

-- =============================================================================
-- Textobjects
-- =============================================================================

T["textobjects"] = MiniTest.new_set()

local WITH_PAIRS = { presets = vim.tbl_extend("force", ALL_PRESETS, { surround = true }) }

T["textobjects"]["ci( types the same text again, also in empty parentheses"] = function()
	expect.equality(press("ci(fx<Esc>G0.", { "f(ab)", "(cd)" }, { 1, 2 }, WITH_PAIRS), { "f(x)", "(x)" })
	expect.equality(press("ci(fx<Esc>G0.", { "f(ab)", "()" }, { 1, 2 }, WITH_PAIRS), { "f(x)", "(x)" })
end

T["textobjects"]["outside any pair it takes the next one"] = function()
	expect.equality(press("di(fG0.", { "f(ab)", "x = g(cd)" }, { 1, 2 }, WITH_PAIRS), { "f()", "x = g()" })
end

T["textobjects"]["di( empties the parentheses around the cursor"] = function()
	expect.equality(press("di(fG$h.", { "f(ab)", "g(cd) h(ef)" }, { 1, 2 }, WITH_PAIRS), { "f()", "g(cd) h()" })
end

T["turned around while picking"] = function()
	-- Back to the second "x" before the cursor, twice
	local result = press("dtx<CR>-j.", { "x1x2x3x4x5" }, { 1, 6 }, { selection_keys = { ["-"] = "toggle_direction" } })
	expect.equality(result, { "xx4x5" })
end

return T
