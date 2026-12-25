-- Pressing the keys of presets that map more than registered motions: misc, marks, paste, ; and ,
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

--- What a key is mapped to in a separate Neovim, "" when it is not.
---@param key string
---@param presets table
---@return string
local function mapping(key, presets)
	return helpers.press("<Esc>", {
		lines = { "" },
		cursor = { 1, 0 },
		config = { presets = presets },
		before = ([[
			local found = vim.fn.maparg(%q, "n", false, true)
			vim.fn.setreg('"', found.desc or "")
		]]):format(key),
	}).register
end

-- =============================================================================
-- Turning keys off
-- =============================================================================

T["off"] = MiniTest.new_set()

for _, case in ipairs({
	{ preset = "words", key = "w" },
	{ preset = "search", key = ";" },
	{ preset = "search", key = "," },
	{ preset = "search", key = "gs" },
	{ preset = "marks", key = "gm" },
	{ preset = "marks", key = "g'" },
	{ preset = "misc", key = "gA" },
	{ preset = "misc", key = "gmd" },
	{ preset = "treesitter", key = "R" },
}) do
	T["off"][case.preset .. " " .. case.key] = function()
		expect.no_equality(mapping(case.key, { [case.preset] = true }), "")
		expect.equality(mapping(case.key, { [case.preset] = { [case.key] = false } }), "")
		expect.equality(mapping(case.key, { [case.preset] = { case.key } }), "")
	end
end

-- =============================================================================
-- Select mode, where a typed letter replaces what is selected (snippet fields)
-- =============================================================================

T["select mode"] = MiniTest.new_set()

local ALL = {}
for _, preset in ipairs(vim.tbl_keys(require("smart-motion.presets"))) do
	if type(require("smart-motion.presets")[preset]) == "function" and not preset:match("^_") then
		ALL[preset] = true
	end
end

for _, key in ipairs({ "b", "e", "w", "j", "k", "s", "g", "]", ";", "," }) do
	T["select mode"]["typing " .. key .. " replaces the selection"] = function()
		local result = helpers.press("vl<C-g>" .. key .. "<Esc>", {
			lines = { "one two", "three" },
			cursor = { 1, 0 },
			config = { presets = ALL },
		})
		expect.equality(result.lines, { key .. "e two", "three" })
	end
end

T["select mode"]["no preset maps a key there, and visual mode keeps its keys"] = function()
	local result = helpers.press("<Esc>", {
		lines = { "" },
		cursor = { 1, 0 },
		config = { presets = ALL },
		before = [[
			local typed = {}
			for _, map in ipairs(vim.api.nvim_get_keymap("s")) do
				if map.lhs:sub(1, 1) ~= "<" then typed[#typed + 1] = map.lhs end
			end
			for _, key in ipairs({ "b", "e", "w", "ge", "j", "k", "]w", "[w", ";", "," }) do
				if vim.fn.maparg(key, "x") == "" and vim.fn.maparg(key, "x", false, true).callback == nil then
					typed[#typed + 1] = "no " .. key .. " in visual mode"
				end
			end
			vim.fn.setreg('"', table.concat(typed, " "))
		]],
	})
	expect.equality(result.register, "")
end

-- =============================================================================
-- Global pins and the native commands on the same keys
-- =============================================================================

T["global pins"] = MiniTest.new_set()

local MISC = { presets = { misc = true } }

T["global pins"]["gU changes to uppercase"] = function()
	local result = helpers.press("gUiw", { lines = { "one two" }, cursor = { 1, 0 }, config = MISC })
	expect.equality(result.lines, { "ONE two" })
end

T["global pins"]["gUU and a count work"] = function()
	local result = helpers.press("gUU", { lines = { "one two" }, cursor = { 1, 0 }, config = MISC })
	expect.equality(result.lines, { "ONE TWO" })
	result = helpers.press("2gUw", { lines = { "one two three" }, cursor = { 1, 0 }, config = MISC })
	expect.equality(result.lines, { "ONE TWO three" })
end

T["global pins"]["gJ joins without a space"] = function()
	local result = helpers.press("gJ", { lines = { "one", "two" }, cursor = { 1, 0 }, config = MISC })
	expect.equality(result.lines, { "onetwo" })
end

T["global pins"]["gI inserts in the first column"] = function()
	local result = helpers.press("gIx<Esc>", { lines = { "  one" }, cursor = { 1, 3 }, config = MISC })
	expect.equality(result.lines, { "x  one" })
end

T["global pins"]["a pin on the letter wins"] = function()
	local result = helpers.press("gU", {
		lines = { "one two" },
		cursor = { 1, 0 },
		config = MISC,
		before = [[
			local history = require("smart-motion.core.history")
			history.global_pins = { U = { filepath = "x" } }
			history.jump_to_global_pin = function(letter) vim.api.nvim_buf_set_lines(0, 0, -1, false, { letter }) end
		]],
	})
	expect.equality(result.lines, { "U" })
end

-- =============================================================================
-- Paste
-- =============================================================================

T["paste"] = MiniTest.new_set()

--- Press keys with "X" in the register. The first label is always on the nearest target.
local function paste(keys, line, col, register)
	return helpers.press(keys, {
		lines = { line },
		cursor = { 1, col },
		config = { presets = { words = true, lines = true, search = true, paste = true }, keys = "fjdksleirughtynm" },
		before = ("vim.fn.setreg('\"', %q)"):format(register or "X"),
	}).lines
end

T["paste"]["pw pastes right after the word"] = function()
	expect.equality(paste("pwf", "one two three", 0), { "one twoX three" })
end

T["paste"]["Pw pastes right before the word"] = function()
	expect.equality(paste("Pwf", "one two three", 0), { "one Xtwo three" })
end

T["paste"]["at the end of the line"] = function()
	expect.equality(paste("pwf", "one two", 0), { "one twoX" })
end

T["paste"]["after a word that ends in a wide character"] = function()
	expect.equality(paste("pwf", "one caf\195\169 x", 0), { "one caf\195\169X x" })
end

T["paste"]["pt pastes right before the match"] = function()
	expect.equality(paste("pt)<CR>f", "a (b) c", 0), { "a (bX) c" })
	expect.equality(paste("Pt)<CR>f", "a (b) c", 0), { "a (bX) c" })
end

T["paste"]["pT pastes right after the match"] = function()
	expect.equality(paste("pT(<CR>f", "a (b) c", 6), { "a (Xb) c" })
	expect.equality(paste("PT(<CR>f", "a (b) c", 6), { "a (Xb) c" })
end

T["paste"]["at a label in another window"] = function()
	local result = helpers.press("psone<CR>j", {
		lines = { "one a" },
		cursor = { 1, 0 },
		config = { presets = { search = true, paste = true } },
		before = [[
			vim.fn.setreg('"', "X")
			vim.cmd("belowright new")
			vim.api.nvim_buf_set_lines(0, 0, -1, false, { "", "b one" })
			vim.cmd("wincmd k")
		]],
	})
	-- The cursor goes along, like with every paste at a label
	expect.equality(result.lines, { "", "b oneX" })
end

T["paste"]["whole lines go below or above the target"] = function()
	expect.equality(paste("pwf", "one two", 0, "new\n"), { "one two", "new" })
	expect.equality(paste("Pwf", "one two", 0, "new\n"), { "new", "one two" })
end

return T
