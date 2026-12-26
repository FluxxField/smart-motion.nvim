-- Counts with operators and motions, driven by real keys.
-- Keys are fed all at once, so these also cover typing faster than Neovim processes them.

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local ALL_PRESETS = { words = true, lines = true, search = true, delete = true, yank = true, change = true }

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

local WORDS = { "one two three four five", "alpha beta", "gamma", "delta", "last" }

local function with_line(first)
	local lines = vim.deepcopy(WORDS)
	lines[1] = first
	return lines
end

-- =============================================================================
-- Operator + one of Vim's own motions: the count means what it means in Vim
-- =============================================================================

T["vim motions"] = MiniTest.new_set()

T["vim motions"]["3dw deletes three words"] = function()
	expect.equality(press("3dw", WORDS, { 1, 0 }), with_line("four five"))
end

T["vim motions"]["d3w deletes three words"] = function()
	expect.equality(press("d3w", WORDS, { 1, 0 }), with_line("four five"))
end

T["vim motions"]["counts before and after the operator multiply"] = function()
	expect.equality(press("2d2w", WORDS, { 1, 0 }), with_line("five"))
end

T["vim motions"]["counts can have more than one digit"] = function()
	expect.equality(press("d10w", { "a b c d e f g h i j k l" }, { 1, 0 }), { "k l" })
end

T["vim motions"]["d3w at the end of a line leaves the next line alone"] = function()
	expect.equality(press("d3w", { "one two three", "next" }, { 1, 0 }), { "", "next" })
end

T["vim motions"]["d2e stops at the end of the second word"] = function()
	expect.equality(press("d2e", WORDS, { 1, 0 }), with_line(" three four five"))
end

T["vim motions"]["2db deletes two words back"] = function()
	expect.equality(press("2db", WORDS, { 1, 14 }), with_line("one four five"))
end

T["vim motions"]["d2j deletes three whole lines"] = function()
	expect.equality(press("d2j", WORDS, { 1, 4 }), { "delta", "last" })
end

T["vim motions"]["2dk deletes three whole lines"] = function()
	expect.equality(press("2dk", WORDS, { 3, 0 }), { "delta", "last" })
end

T["vim motions"]["y2w copies two words"] = function()
	expect.equality(run("y2w", WORDS, { 1, 0 }).register, "one two ")
end

T["vim motions"]["c2w replaces two words"] = function()
	expect.equality(press("c2wX<Esc>", WORDS, { 1, 0 }), with_line("X three four five"))
end

-- =============================================================================
-- Keys SmartMotion passes on to Vim
-- =============================================================================

T["passed to vim"] = MiniTest.new_set()

T["passed to vim"]["3dd deletes three lines"] = function()
	expect.equality(press("3dd", WORDS, { 1, 0 }), { "delta", "last" })
end

T["passed to vim"]["2yy copies two lines"] = function()
	expect.equality(run("2yy", WORDS, { 1, 0 }).register, "one two three four five\nalpha beta\n")
end

T["passed to vim"]["d3aw deletes three words"] = function()
	expect.equality(press("d3aw", WORDS, { 1, 0 }), with_line("four five"))
end

T["passed to vim"]["3daw deletes three words"] = function()
	expect.equality(press("3daw", WORDS, { 1, 0 }), with_line("four five"))
end

T["passed to vim"]["keys typed ahead stay after the operator"] = function()
	expect.equality(press("diwx", WORDS, { 1, 0 }), with_line("two three four five"))
end

T["passed to vim"]["d0 is still a motion, not a count"] = function()
	expect.equality(press("d0", WORDS, { 1, 4 }), with_line("two three four five"))
end

-- =============================================================================
-- Every other motion: the count picks the Nth target
-- =============================================================================

-- Searches here use two characters. Waiting out the pause after one does not work with fed keys,
-- because Neovim supplies <Esc> once they run out.
local ARGS = { "f(a), g(b), h(c)" }

T["nth target"] = MiniTest.new_set()

T["nth target"]["3w jumps to the third word"] = function()
	expect.equality(run("3w", WORDS, { 1, 0 }).cursor, { 1, 14 })
end

T["nth target"]["2b jumps two words back"] = function()
	expect.equality(run("2b", WORDS, { 1, 14 }).cursor, { 1, 4 })
end

T["nth target"]["9j still jumps to the last line when there are fewer lines"] = function()
	expect.equality(run("9j", WORDS, { 1, 0 }).cursor[1], 5)
end

T["nth target"]["d2t deletes up to the second match"] = function()
	expect.equality(press("d2t),", ARGS, { 1, 0 }), { "), h(c)" })
end

T["nth target"]["2df deletes through the second match"] = function()
	expect.equality(press("2df),", ARGS, { 1, 0 }), { " h(c)" })
end

T["nth target"]["d2T deletes back to the second match"] = function()
	expect.equality(press("d2T),", ARGS, { 1, 15 }), { "f(a),)" })
end

T["nth target"]["an operator does nothing when there are too few targets"] = function()
	expect.equality(press("d9t),", ARGS, { 1, 0 }), ARGS)
end

T["nth target"]["a custom motion can accept counts"] = function()
	local register = [[
		require("smart-motion.motions").register_motion("Q", {
			composable = true,
			count_passthrough = true,
			collector = "lines",
			extractor = "words",
			filter = "filter_words_after_cursor",
			visualizer = "hint_start",
			action = "jump_centered",
			map = false,
		})
	]]
	-- Same result as pressing the label on "three"
	expect.equality(press("d2Q", WORDS, { 1, 0 }, nil, register), with_line("one two  four five"))
end

T["nth target"]["a count wins over quick repeated motions"] = function()
	local in_flow = 'require("smart-motion.core.flow_state").start_flow()'
	expect.equality(run("3w", WORDS, { 1, 0 }, { flow_state_timeout_ms = 10000 }, in_flow).cursor, { 1, 14 })
end

-- =============================================================================
-- Config that changes what a count means
-- =============================================================================

T["config"] = MiniTest.new_set()

T["config"]["count_behavior = native gives f/t Vim's own counts"] = function()
	expect.equality(press("d2t)", ARGS, { 1, 0 }, { count_behavior = "native" }), { "), h(c)" })
end

T["config"]["multi_select picks that many labels, with the count on either side"] = function()
	local multi = { multi_select = { enabled = true } }
	local before = press("2dwfj", WORDS, { 1, 0 }, multi)
	local after = press("d2wfj", WORDS, { 1, 0 }, multi)
	expect.no_equality(before, WORDS)
	expect.equality(after, before)
end

T["config"]["multi_select leaves 3dd alone"] = function()
	expect.equality(press("3dd", WORDS, { 1, 0 }, { multi_select = { enabled = true } }), { "delta", "last" })
end

-- =============================================================================
-- map_motion makes the same mapping as registration
-- =============================================================================

T["map_motion"] = MiniTest.new_set()

local MAP_W = 'require("smart-motion").motions.map_motion("w")'

local function mapped_by_hand(keys, config, before)
	return helpers.press(keys, {
		lines = { "one two three four" },
		cursor = { 1, 0 },
		config = vim.tbl_deep_extend("force", { presets = { words = { w = { map = false } } } }, config or {}),
		before = before or MAP_W,
	})
end

T["map_motion"]["takes a count"] = function()
	expect.equality(mapped_by_hand("2w").cursor, { 1, 8 })
end

T["map_motion"]["leaves a count to Vim with count_behavior native"] = function()
	local result = mapped_by_hand("2w", { count_behavior = "native" })

	-- Vim has no `w` of ours to run here, so the fed key reaches the mapping without a count
	expect.equality(result.cursor, mapped_by_hand("2w", { count_behavior = "native", presets = { words = true } }, "").cursor)
end

T["map_motion"]["picks several with multi_select"] = function()
	local result = helpers.press("2wfj", {
		lines = { "one two three four" },
		cursor = { 1, 0 },
		config = { multi_select = { enabled = true }, presets = { words = { w = { map = false } } } },
		before = [[
			local jumped = require("smart-motion.core.registries"):get().actions.get_by_name("jump_centered")
			jumped.run = function(_, _, motion_state)
				vim.api.nvim_buf_set_lines(0, -1, -1, false, { "picked " .. #(motion_state.selected_jump_targets or {}) })
			end
			require("smart-motion").motions.map_motion("w")
		]],
	})

	expect.equality(result.lines[2], "picked 2")
end

T["map_motion"]["passes its options to the keymap, without which_key"] = function()
	helpers.setup_plugin({ presets = { words = { w = { map = false } } } })
	local shown, notify = {}, vim.notify
	vim.notify = function(message)
		table.insert(shown, message)
	end

	require("smart-motion").motions.map_motion("w", { modes = { "x" } }, { which_key = false, nowait = true })
	vim.notify = notify

	expect.equality(shown, {})
	expect.equality(vim.fn.maparg("w", "x", false, true).nowait, 1)
	vim.keymap.del("x", "w")
end

return T
