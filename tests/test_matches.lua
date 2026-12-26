-- Finding words and searched text, also when matches touch each other.

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin()
		end,
		post_case = helpers.cleanup,
	},
})

--- Run an extractor on one line and return the text of every target.
local function extract(extractor, line, motion_state)
	local co = require("smart-motion.extractors." .. extractor).run({}, {}, motion_state or {}, {
		text = line,
		line_number = 0,
	})
	local found = {}
	while true do
		local ok, target = coroutine.resume(co)
		assert(ok, target)
		if not target then
			return found
		end
		assert(
			line:sub(target.start_pos.col + 1, target.end_pos.col) == target.text,
			"position does not match the text"
		)
		table.insert(found, target.text)
	end
end

T["words"] = MiniTest.new_set()

T["words"]["keeps the first letter of a word right after punctuation"] = function()
	expect.equality(extract("words", 'print("hello")'), { "print", '("', "hello", '")' })
	expect.equality(extract("words", "a.b.c"), { "a", ".", "b", ".", "c" })
end

T["words"]["splits where Vim's w stops in text that is not ASCII"] = function()
	expect.equality(extract("words", "café, naïve"), { "café", ",", "naïve" })
	expect.equality(extract("words", "漢字かな abc"), { "漢字", "かな", "abc" })
end

T["search"] = MiniTest.new_set()

T["search"]["finds matches that touch"] = function()
	expect.equality(extract("text_search", "aaaa", { search_text = "aa" }), { "aa", "aa" })
	expect.equality(extract("live_search", "((x))", { search_text = "(" }), { "(", "(" })
end

T["all matches"] = MiniTest.new_set()

T["all matches"]["end when a pattern matches nothing or is invalid"] = function()
	local matches = require("smart-motion.utils.matches")
	local function starts(text, pattern)
		local found = {}
		for _, start_col in matches(text, pattern) do
			table.insert(found, start_col)
		end
		return found
	end
	expect.equality(starts("ab", "x*"), { 0, 1, 2 })
	expect.equality(starts("ab", "\\("), {})
end

return T
