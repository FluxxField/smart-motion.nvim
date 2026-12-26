-- ; and , after f, F, t and T
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local LINE = "a xy b xy c xy d"
local PRESETS = { search = true, delete = true, change = true }

local function press(keys, opts)
	opts = opts or {}
	return helpers.press(keys, {
		lines = opts.lines or { LINE },
		cursor = opts.cursor or { 1, 0 },
		config = vim.tbl_extend("force", { presets = PRESETS }, opts.config or {}),
		before = opts.before,
	})
end

T["; goes to a match further on, and , to one before"] = function()
	expect.equality(press("fxyf;f").cursor, { 1, 7 })
	expect.equality(press("fxyf;j").cursor, { 1, 12 })
	expect.equality(press("fxyd,f").cursor, { 1, 7 })
	expect.equality(press("Fxyf;f", { cursor = { 1, 15 } }).cursor, { 1, 7 })
	expect.equality(press("Fxyf,f", { cursor = { 1, 9 } }).cursor, { 1, 12 })
end

T["nothing happens before the first search"] = function()
	expect.equality(press(";x").lines, { " xy b xy c xy d" })
	expect.equality(press("d;x").lines, { " xy b xy c xy d" })
end

T["after t it skips the match next to the cursor"] = function()
	expect.equality(press("txyf;f").cursor, { 1, 6 })
	expect.equality(press("Txyf;f", { cursor = { 1, 15 } }).cursor, { 1, 9 })
	expect.equality(press("txyf;f", { lines = { "é xy é xy" } }).cursor, { 1, 8 })
end

T["after an operator it takes what the search took"] = function()
	expect.equality(press("fxyfd;f").lines, { "a  c xy d" })
	expect.equality(press("txyfd;f").lines, { "axy c xy d" })
	expect.equality(press("fxyfc;fnew<Esc>").lines, { "a new c xy d" })
	expect.equality(press("fxyfgU;f").lines, { "a XY B XY c xy d" })
	expect.equality(press("fxydd,f").lines, { "a xy b xy d" })
	expect.equality(press("fxyfgU;Zx").lines, { "a y b xy c xy d" }) -- cancelled
end

T["works after a search that an operator did"] = function()
	expect.equality(press("dfxyf;f").cursor, { 1, 3 })
	expect.equality(press("dtxyf;f").cursor, { 1, 4 })
	expect.equality(press("gUfxyf;f").cursor, { 1, 7 })
end

T["a count takes that match without labels"] = function()
	expect.equality(press("fxyf2;").cursor, { 1, 12 })
	expect.equality(press("fxyd2,").cursor, { 1, 2 })
	expect.equality(press("fxyfd2;").lines, { "a  d" })
end

T["`.` repeats it, whatever was searched since"] = function()
	expect.equality(press("fxyfd;ffd f0.", { lines = { "a xy b xy c xy d xy e" } }).lines, { " d xy e" })
end

T["in visual mode it grows the selection"] = function()
	expect.equality(press("fxyfv;fd").lines, { "a y c xy d" })
end

T["looks at other lines too"] = function()
	expect.equality(press("fxyf;f", { lines = { "a xy", "b xy" } }).cursor, { 2, 2 })
end

T["finds matches in another window, except after an operator"] = function()
	local before = "vim.cmd('vsplit | enew') vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'xy' }) vim.cmd('wincmd p')"
	expect.equality(press("fxyf;fx", { before = before, lines = { "a xy" } }).lines, { "y" })
	expect.equality(press("fxyfgU;f", { before = before, lines = { "a xy" } }).lines, { "a xy" })
end

return T
