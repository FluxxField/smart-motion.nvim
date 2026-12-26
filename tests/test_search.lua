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

-- =============================================================================
-- char_state
-- =============================================================================

T["char_state"] = MiniTest.new_set()

T["char_state"]["starts with nil"] = function()
	local cs = require("smart-motion.search.char_state")
	cs.last = nil -- ensure clean state

	expect.equality(cs.get(), nil)
end

T["char_state"]["saves and retrieves state"] = function()
	local cs = require("smart-motion.search.char_state")

	cs.save("x", "after_cursor", false)

	local state = cs.get()
	expect.no_equality(state, nil)
	expect.equality(state.search_text, "x")
	expect.equality(state.direction, "after_cursor")
	expect.equality(state.exclude_target, false)
end

T["char_state"]["overwrites previous state"] = function()
	local cs = require("smart-motion.search.char_state")

	cs.save("a", "after_cursor", false)
	cs.save("b", "before_cursor", true)

	local state = cs.get()
	expect.equality(state.search_text, "b")
	expect.equality(state.direction, "before_cursor")
	expect.equality(state.exclude_target, true)
end

T["char_state"]["defaults exclude_target to false"] = function()
	local cs = require("smart-motion.search.char_state")

	cs.save("z", "both")

	local state = cs.get()
	expect.equality(state.exclude_target, false)
end

-- =============================================================================
-- Collector registry
-- =============================================================================

T["collector registry"] = MiniTest.new_set()

T["collector registry"]["all collectors are registered"] = function()
	local registries = require("smart-motion.core.registries"):get()
	local collectors = registries.collectors

	local expected = { "lines", "history", "treesitter", "diagnostics", "git_hunks", "quickfix", "marks", "patterns" }
	for _, name in ipairs(expected) do
		expect.no_equality(collectors.get_by_name(name), nil)
	end
end

-- =============================================================================
-- Filter registry
-- =============================================================================

T["filter registry"] = MiniTest.new_set()

T["filter registry"]["all filters are registered"] = function()
	local registries = require("smart-motion.core.registries"):get()
	local filters = registries.filters

	local expected = {
		"default",
		"filter_visible",
		"filter_cursor_line_only",
		"filter_lines_after_cursor",
		"filter_lines_before_cursor",
		"filter_words_after_cursor",
		"filter_words_before_cursor",
		"filter_words_around_cursor",
		"filter_lines_around_cursor",
		"filter_words_on_cursor_line_after_cursor",
		"filter_words_on_cursor_line_before_cursor",
		"first_target",
	}

	for _, name in ipairs(expected) do
		expect.no_equality(filters.get_by_name(name), nil)
	end
end

T["label while typing"] = MiniTest.new_set()

-- The wait for more text is long here, so a label only works when it does not need a pause
local function search(keys, lines, labels)
	local result = helpers.press(keys, {
		lines = lines,
		cursor = { 1, 0 },
		config = { search_timeout_ms = 5000, keys = labels, presets = { search = true, delete = true } },
	})
	return { result.cursor, result.lines }
end

T["label while typing"]["is a label, not more text"] = function()
	local lines = { "one here", "two there", "six hears" }
	MiniTest.expect.equality(search("shej", lines), { { 2, 5 }, lines })
	MiniTest.expect.equality(search("Shej", { "one here", "two there" })[1][1], 2)
	-- d goes up to the end of the match, as with f
	MiniTest.expect.equality(search("dshej", lines), { { 1, 0 }, { "re", "six hears" } })
end

T["label while typing"]["stays the same after the typing"] = function()
	-- d can't be a label while it could be the next character of width, so the third match gets k
	local lines = { "a width", "b width", "c width" }
	MiniTest.expect.equality(search("swik", lines), { { 3, 2 }, lines })
	MiniTest.expect.equality(search("swi<CR>k", lines), { { 3, 2 }, lines })
end

T["label while typing"]["can have two characters"] = function()
	local lines = { "one here", "two here", "six here" }
	-- The labels are jj, jk and kj
	MiniTest.expect.equality(search("sherejk", lines, "jk"), { { 2, 4 }, lines })
end

T["label while typing"]["is text when it continues a match"] = function()
	local lines = { "a j b", "a jf c", "a jfk d" }
	MiniTest.expect.equality(search("sjf<CR><CR>", lines), { { 2, 2 }, lines })
end

T["label while typing"]["is needed to stop on a key that matches nothing"] = function()
	local lines = { "one here", "two here" }
	MiniTest.expect.equality(search("shereq<BS>j", lines), { { 2, 4 }, lines })
end

return T
