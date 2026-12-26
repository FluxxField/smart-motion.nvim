-- Motions after an operator of Vim's own, like gU and >, and the operator being cancelled
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local LINES = { "one two three four", "", "five six" }
local PRESETS =
	{ words = true, lines = true, search = true, delete = true, change = true, objects = true, subwords = true }

---@param keys string
---@param opts? { lines?: string[], cursor?: integer[], config?: table, before?: string }
local function press(keys, opts)
	opts = opts or {}
	return helpers.press(keys, {
		lines = opts.lines or LINES,
		cursor = opts.cursor or { 1, 0 },
		config = vim.tbl_extend("force", { presets = PRESETS }, opts.config or {}),
		before = opts.before,
	})
end

local function first_line(keys, opts)
	return press(keys, opts).lines[1]
end

T["cancel"] = MiniTest.new_set({
	parametrize = {
		{ ">w<Esc>" }, -- Esc while labels show
		{ "gUwZ" }, -- not a label
		{ "gUfzz" }, -- nothing found
		{ "gUsqq<CR>" },
	},
})

T["cancel"]["leaves the text alone, and the next key is a key again"] = function(keys)
	expect.equality(first_line(keys .. "x"), "ne two three four")
end

T["f takes its target too, t stops before it"] = function()
	expect.equality(first_line("gUfthf"), "ONE TWO THree four")
	expect.equality(first_line("gUthrf"), "ONE TWO Three four")
	expect.equality(first_line("gUfurf"), "ONE TWO THREE FOUR") -- to the end of the line
	expect.equality(first_line("gUTonf", { cursor = { 1, 7 } }), "onE TWO three four")
	expect.equality(first_line("dTcdf", { lines = { "xx ab cd ab end" }, cursor = { 1, 13 } }), "xx ab cdnd")
end

T["w stops before its target, e and ge take the whole character"] = function()
	expect.equality(first_line("gUwf"), "ONE two three four")
	expect.equality(first_line("gUef", { lines = { "oné two" } }), "ONÉ two")
	expect.equality(first_line("gUgef", { cursor = { 1, 8 } }), "one twO Three four")
end

T["j and k take whole lines"] = function()
	expect.equality(press("gUjf").lines, { "ONE TWO THREE FOUR", "", "five six" })
	expect.equality(press("gUkf", { cursor = { 3, 2 } }).lines, { "one two three four", "", "FIVE SIX" })
end

T["a count is for the motion, and shifts only once"] = function()
	local lines = { "a", "b", "c", "d", "e", "f" }
	expect.equality(press(">2j", { lines = lines }).lines, { "\ta", "\tb", "\tc", "d", "e", "f" })
	expect.equality(press("2>j", { lines = lines }).lines, { "\ta", "\tb", "\tc", "d", "e", "f" })
	expect.equality(press(">2kx", { lines = lines, cursor = { 3, 0 } }).lines, { "a", "\tb", "\tc", "d", "e", "f" })
	expect.equality(press(">2j4G.", { lines = lines }).lines, { "\ta", "\tb", "\tc", "\td", "\te", "\tf" })
	expect.equality(press(">1j3G3.", { lines = lines }).lines, { "\ta", "\tb", "\tc", "\td", "\te", "\tf" })
	expect.equality(press(">2kG.", { lines = lines, cursor = { 3, 0 } }).lines, { "\ta", "\tb", "\tc", "\td", "\te", "\tf" })
	expect.equality(press("<2j", { lines = { "\t\ta", "\t\tb", "\t\tc" } }).lines, { "\ta", "\tb", "\tc" })
	expect.equality(press("2>iif", { lines = { "a", " b", " c" } }).lines, { "a", "\t b", "\t c" })
end

T["with selection=exclusive"] = function()
	local before = "vim.o.selection = 'exclusive'"
	expect.equality(first_line("vefd", { before = before }), " two three four")
	expect.equality(first_line("v2ed", { before = before }), " three four")
	expect.equality(first_line("c2wX<Esc>", { before = before }), "X three four")
	expect.equality(first_line("gUfthf", { before = before }), "ONE TWO THree four")
end

T["t and T land next to the match"] = function()
	local lines = { "xx ab cd ab end" }
	expect.equality(press("tcdf", { lines = lines }).cursor, { 1, 5 })
	expect.equality(press("Tabf", { lines = lines, cursor = { 1, 14 } }).cursor, { 1, 11 })
end

T["an operator on keys of its own"] = function()
	local before = [[
		require("smart-motion").motions.register("<leader>m", {
			trigger_key = "<leader>m", action_key = "d", infer = true, collector = "lines", filter = "filter_visible",
			modifier = "weight_distance", visualizer = "hint_start", action = "delete_jump", map = true, modes = { "n" },
		})
	]]
	-- Twice the operator, and motions SmartMotion does not have
	expect.equality(press([[\md]], { before = before }).lines, { "", "five six" })
	expect.equality(press([[\m$]], { before = before, cursor = { 1, 3 } }).lines[1], "one")
	expect.equality(press([[\mG]], { before = before }).lines, { "" })
end

T["the motion key again"] = MiniTest.new_set()

T["the motion key again"]["works when there is no other target"] = function()
	expect.equality(first_line("dww", { lines = { "one two" }, cursor = { 1, 4 } }), "one ")
	expect.equality(first_line("cwwX<Esc>", { lines = { "one two" }, cursor = { 1, 4 } }), "one X")
	expect.equality(press("djj", { cursor = { 3, 0 } }).lines, { "one two three four", "" })
	-- Not deleted before the choice is made
	expect.equality(first_line("dw<Esc>", { lines = { "one two" }, cursor = { 1, 4 } }), "one two")
end

T["the motion key again"]["wins from selecting the only target by itself"] = function()
	local config = { auto_select_target = true }
	expect.equality(first_line("dww", { lines = { "one two" }, config = config }), " two")
	expect.equality(first_line("dww", { lines = { "one two" }, cursor = { 1, 4 }, config = config }), "one ")
	expect.equality(press("djj", { lines = { "a", "b" }, config = config }).lines, { "b" })
end

T["the motion key again"]["takes a word like the motion does"] = function()
	expect.equality(first_line("dww", { lines = { "漢字かな one" } }), "かな one")
	expect.equality(first_line("d]wf.", { lines = { "fooBarBaz qux" } }), "foo qux")
end

T["the motion key again"]["is a label like any other after a search"] = function()
	expect.equality(first_line("dfthf"), "ree four")
	expect.equality(first_line("dtthf"), "three four")
end

T["an operator never picks a target by itself in flow"] = function()
	local config = { flow_state_timeout_ms = 5000 }
	-- w and a label start the flow
	expect.equality(first_line("wfdww", { config = config }), "one  three four")
	expect.equality(first_line("wfgUw<Esc>", { config = config }), "one two three four")
end

return T
