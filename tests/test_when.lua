-- How a motion is written: its parts, its `options`, and `when` for what differs in some cases.
-- The older ways to write the same thing have to keep giving the same rules.

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local PRESETS = { words = true, delete = true, change = true, surround = true, treesitter = true }

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({ presets = PRESETS })
			helpers.create_buf({ "one two three" })
		end,
		post_case = helpers.cleanup,
	},
})

local function motions()
	return require("smart-motion.motions")
end

local function resolve(input, mode)
	local ctx = helpers.build_ctx({ mode = mode or "n" })
	return require("smart-motion.core.engine.resolve").run(ctx, require("smart-motion.config").validated, input)
end

--- Registers a words motion with the given fields, and resolves it
local function run(fields, mode, count)
	motions().register_motion("Q", vim.tbl_extend("force", {
		collector = "lines",
		extractor = "words",
		visualizer = "hint_start",
		action = "jump",
	}, fields))
	return resolve({ motion = motions().by_name.Q, motion_key = "Q", count = count }, mode)
end

--- What `operator` does with `key` after it. `scope` is inside, around or surround.
local function after(operator, key, scope, count)
	local borrowed = scope and { textobject = motions().get_textobject(key), textobject_key = scope }
		or { composable = motions().by_key[key] }
	borrowed.motion_key = key
	return resolve({ motion = motions().by_key[operator], motion_key = key, borrowed = borrowed, count = count })
end

--- Messages the plugin shows while `fn` runs
local function messages(fn)
	local shown, notify = {}, vim.notify
	vim.notify = function(message)
		table.insert(shown, message)
	end
	fn()
	vim.notify = notify
	return table.concat(shown, "\n")
end

T["options"] = MiniTest.new_set()

T["options"]["are the rules of the motion"] = function()
	expect.equality(run({ options = { sort_by = "row" } }).sort_by, "row")
end

T["options"]["can still be read as metadata.motion_state"] = function()
	run({ options = { sort_by = "row" } })
	expect.equality(motions().by_name.Q.metadata.motion_state.sort_by, "row")
end

T["modes"] = MiniTest.new_set()

T["modes"]["change options and parts, only in that mode"] = function()
	local when = { operator_pending = { filter = "filter_visible", options = { exclude_target = true } } }
	local function seen(mode)
		local ms = run({ when = vim.deepcopy(when) }, mode)
		return { ms.motion.filter or "none", ms.exclude_target or false }
	end
	expect.equality(seen("no"), { "filter_visible", true })
	expect.equality(seen("n"), { "none", false })
	expect.equality(seen("v"), { "none", false })
end

T["modes"]["visual covers all three kinds of visual mode"] = function()
	for _, mode in ipairs({ "v", "V", "\22" }) do
		expect.equality(run({ when = { visual = { options = { flag = true } } } }, mode).flag, true)
	end
	expect.equality(run({ when = { visual = { options = { flag = true } } } }, "n").flag, nil)
end

T["count"] = MiniTest.new_set()

T["count"]["an empty table picks the Nth target and changes nothing else"] = function()
	local ms = run({ when = { count = {} } }, "n", 3)
	expect.equality({ ms.count_select, ms.motion.extractor }, { 3, "words" })
end

T["count"]["is ignored without it"] = function()
	expect.equality(run({}, "n", 3).count_select, nil)
	expect.equality(run({ when = { count = false } }, "n", 3).count_select, nil)
end

T["count"]["changes any part, with the options of that part"] = function()
	local ms = run({
		when = { count = { extractor = "lines", visualizer = "hint_end", range = "until_word", options = { flag = 1 } } },
	}, "n", 3)
	expect.equality({ ms.motion.extractor, ms.motion.range, ms.flag }, { "lines", "until_word", 1 })
	-- hint_end itself says where the hint goes
	expect.equality(ms.hint_position, "end")
end

T["count"]["can be a function"] = function()
	local ms = run({
		when = {
			count = function(_, motion, count)
				return { options = { seen = { motion.extractor, count } } }
			end,
		},
	}, "n", 3)
	expect.equality(ms.seen, { "words", 3 })
end

T["count"]["does not give its action to an operator"] = function()
	run({ composable = true, when = { count = { action = "jump", extractor = "lines" } } })
	local ms = after("d", "Q", nil, 2)
	expect.equality({ ms.motion.action or "its own", ms.motion.extractor }, { "its own", "lines" })
end

T["filetype"] = MiniTest.new_set()

T["filetype"]["changes a motion, alone and after an operator"] = function()
	vim.bo.filetype = "gitcommit"
	local when = { filetype = { gitcommit = { extractor = "lines", options = { flag = true } } } }
	local ms = run({ composable = true, when = when })
	expect.equality({ ms.motion.extractor, ms.flag }, { "lines", true })
	ms = after("d", "Q")
	expect.equality({ ms.motion.extractor, ms.flag }, { "lines", true })

	vim.bo.filetype = "text"
	expect.equality(run({ when = when }).motion.extractor, "words")
end

T["filetype"]["changes a textobject"] = function()
	vim.bo.filetype = "gitcommit"
	motions().register_textobject("Q", {
		collector = "lines",
		extractor = "words",
		when = { filetype = { gitcommit = { extractor = "lines" } } },
	})
	expect.equality(after("d", "Q", "inside").motion.extractor, "lines")
end

T["inside and around"] = MiniTest.new_set()

T["inside and around"]["change parts and options of a textobject"] = function()
	motions().register_textobject("Q", {
		collector = "lines",
		extractor = "words",
		options = { flag = "both" },
		when = { inside = { extractor = "lines", options = { flag = "inside" } } },
	})
	local inside, around = after("d", "Q", "inside"), after("d", "Q", "around")
	expect.equality({ inside.motion.extractor, inside.flag }, { "lines", "inside" })
	expect.equality({ around.motion.extractor, around.flag }, { "words", "both" })
end

T["inside and around"]["use the default for a case the textobject does not have"] = function()
	motions().register_textobject("Q", {
		collector = "lines",
		extractor = "words",
		default = "inside",
		when = { inside = { options = { flag = "inside" } } },
	})
	expect.equality(after("d", "Q", "surround").flag, "inside")
	expect.equality(after("d", "Q", "around").flag, nil)
end

-- Each pair is the same motion or textobject, written the older way and with `when`
T["older form"] = MiniTest.new_set()

local function same_plan(old, new)
	local function plan(ms)
		local copy = vim.deepcopy(ms.plan)
		copy.motion = { copy.motion.collector, copy.motion.extractor or 0, copy.motion.filter or 0, copy.motion.range or 0 }
		return copy
	end
	expect.equality(plan(old()), plan(new()))
end

T["older form"]["metadata.motion_state"] = function()
	same_plan(function()
		return run({ metadata = { motion_state = { sort_by = "row" } } })
	end, function()
		return run({ options = { sort_by = "row" } })
	end)
end

T["older form"]["rules inside modes"] = function()
	for _, mode in ipairs({ "n", "no", "v" }) do
		same_plan(function()
			return run({ modes = { "n", o = { flag = "o" }, v = { flag = "v" } } }, mode)
		end, function()
			return run({
				modes = { "n", "o", "v" },
				when = { operator_pending = { options = { flag = "o" } }, visual = { options = { flag = "v" } } },
			}, mode)
		end)
	end
	local modes = vim.deepcopy(motions().by_name.Q.modes)
	table.sort(modes)
	expect.equality(modes, { "n", "o", "v" })
end

T["older form"]["count_passthrough"] = function()
	same_plan(function()
		return run({ count_passthrough = true }, "n", 3)
	end, function()
		return run({ when = { count = {} } }, "n", 3)
	end)
end

T["older form"]["filetype_overrides"] = function()
	vim.bo.filetype = "gitcommit"
	same_plan(function()
		return run({
			metadata = {
				motion_state = { filetype_overrides = { gitcommit = { extractor = "lines", motion_state = { flag = 1 } } } },
			},
		})
	end, function()
		return run({ when = { filetype = { gitcommit = { extractor = "lines", options = { flag = 1 } } } } })
	end)
end

T["older form"]["inside, around and surround of a textobject"] = function()
	local base = { collector = "lines", extractor = "words" }
	for _, scope in ipairs({ "inside", "around", "surround" }) do
		same_plan(function()
			motions().register_textobject("Q", vim.tbl_extend("force", base, { [scope] = { flag = scope } }))
			return after("d", "Q", scope)
		end, function()
			local when = { [scope] = { options = { flag = scope } } }
			motions().register_textobject("Q", vim.tbl_extend("force", base, { when = when }))
			return after("d", "Q", scope)
		end)
	end
end

-- What a user writes under `presets` changes one thing about a preset, in either form
T["changing a preset"] = MiniTest.new_set()

--- @param word_overrides table
--- @param mode? string
--- @param count? integer
local function preset_w(word_overrides, mode, count)
	helpers.cleanup()
	helpers.create_buf({ "one two three" })
	helpers.setup_plugin({ presets = { words = { w = word_overrides } } })
	return resolve({ motion = motions().by_name.w, motion_key = "w", count = count }, mode)
end

T["changing a preset"]["options win over the preset, and the rest stays"] = function()
	for _, change in ipairs({
		{ options = { max_lines = 7 } },
		{ metadata = { motion_state = { max_lines = 7 } } },
	}) do
		local ms = preset_w(change, "no")
		expect.equality({ ms.max_lines, ms.exclude_target, ms.motion.extractor }, { 7, true, "words" })
	end
end

T["changing a preset"]["a case can be changed or switched off"] = function()
	expect.equality(preset_w({ when = { operator_pending = { options = { exclude_target = false } } } }, "no").exclude_target, false)
	expect.equality(preset_w({ when = { operator_pending = false } }, "no").exclude_target, nil)
	expect.equality(preset_w({ when = { count = false } }, "n", 3).count_select, nil)
	expect.equality(preset_w({ count_passthrough = false }, "n", 3).count_select, nil)
end

T["changing a preset"]["count_passthrough = true keeps what the preset does with a count"] = function()
	expect.equality(preset_w({ count_passthrough = true }, "n", 3).motion.range, "until_word")
end

T["mistakes"] = MiniTest.new_set()

T["mistakes"]["a case that does not exist is reported with the ones that do"] = function()
	local shown = messages(function()
		run({ when = { insid = {} } })
	end)
	expect.equality({ shown:find("insid", 1, true) ~= nil, shown:find("operator_pending", 1, true) ~= nil }, { true, true })
end

T["mistakes"]["a field that does nothing in a case is reported"] = function()
	local shown = messages(function()
		run({ when = { visual = { exclude_target = true } } })
	end)
	expect.equality({ shown:find("exclude_target", 1, true) ~= nil, shown:find("options", 1, true) ~= nil }, { true, true })
end

T["mistakes"]["none of the presets has one"] = function()
	helpers.cleanup()
	expect.equality(messages(function()
		helpers.setup_plugin({ presets = PRESETS })
	end), "")
end

-- =============================================================================
-- A case that is not a table
-- =============================================================================

T["broken case"] = MiniTest.new_set()

T["broken case"]["is reported and left out of a motion"] = function()
	local said = messages(function()
		motions().register_motion("Q", {
			collector = "lines",
			extractor = "words",
			visualizer = "hint_start",
			action = "jump",
			when = {
				visual = true,
				insert = "no",
				normal = false,
				count = true,
				filetype = { lua = true, text = { options = {} } },
			},
		})
	end)

	for _, name in ipairs({ "when.visual", "when.insert", "when.filetype.lua" }) do
		expect.equality({ name, said:find(name, 1, true) ~= nil }, { name, true })
	end
	expect.equality(motions().by_name.Q.when, { normal = false, count = true, filetype = { text = { options = {} } } })
	expect.no_error(function()
		resolve({ motion = motions().by_name.Q, motion_key = "Q" }, "v")
	end)
end

T["broken case"]["a count must be a table, true or a function"] = function()
	local said = messages(function()
		run({ when = { count = 3 } })
	end)

	expect.equality(said:find("when.count", 1, true) ~= nil, true)
	expect.equality(motions().by_name.Q.when.count, nil)
end

T["broken case"]["leaves a textobject usable"] = function()
	local said = messages(function()
		motions().register_textobject("Z", {
			collector = "lines",
			extractor = "words",
			visualizer = "hint_start",
			when = { inside = true, around = false },
		})
	end)

	expect.equality(said:find("when.inside", 1, true) ~= nil, true)
	expect.equality(motions().textobjects.Z.when, { inside = {}, around = false })
end

-- =============================================================================
-- setup() again
-- =============================================================================

T["second setup"] = MiniTest.new_set()

local ALL = {}
for _, name in ipairs({
	"words", "lines", "search", "delete", "yank", "change", "paste", "misc",
	"surround", "objects", "subwords", "treesitter", "diagnostics", "git", "quickfix", "marks",
}) do
	ALL[name] = true
end

local function setup_again(presets)
	package.loaded["smart-motion.config"].validated = nil
	require("smart-motion").setup(vim.tbl_extend("force", helpers.test_config, { presets = presets }))
end

local function is_mapped(key, mode)
	return vim.fn.maparg(key, mode or "n") ~= "" or vim.fn.maparg(key, mode or "n", false, true).callback ~= nil
end

local function words_motion(extra)
	return vim.tbl_extend("force", {
		collector = "lines",
		extractor = "words",
		visualizer = "hint_start",
		action = "jump",
		map = true,
	}, extra or {})
end

T["second setup"]["is quiet"] = function()
	setup_again(ALL)

	expect.equality(messages(function()
		setup_again(ALL)
	end), "")
end

T["second setup"]["uses the new settings of a preset"] = function()
	setup_again({ words = { w = { keys = "ab" } } })
	expect.equality(motions().by_name.w.options.label_keys, "ab")

	setup_again({ words = { w = { keys = "cd" } } })

	expect.equality(motions().by_name.w.options.label_keys, "cd")
	expect.equality(is_mapped("w"), true)
end

T["second setup"]["removes what is turned off now"] = function()
	setup_again(ALL)

	setup_again({ words = { b = false }, surround = { ["("] = false } })

	expect.equality({ motions().by_name.b, motions().by_name.j }, {})
	expect.equality(motions().get_textobject("("), nil)
	expect.equality(motions().get_textobject("c"), nil)
	expect.equality(
		{ is_mapped("w"), is_mapped("b"), is_mapped("j"), is_mapped(";"), is_mapped("gs"), is_mapped("S", "x") },
		-- S is the surround preset's, which stays on
		{ true, false, false, false, false, true }
	)
	expect.equality({ is_mapped("i", "o"), is_mapped("a", "x") }, { true, true })
end

T["second setup"]["keeps the user's own motions, textobjects and keymaps"] = function()
	setup_again(ALL)
	motions().register_motion("w", words_motion({ metadata = { label = "Mine" } }))
	motions().register_motion("own", words_motion({ trigger_key = "b" }))
	motions().register_textobject("(", { collector = "lines", extractor = "words", visualizer = "hint_start" })

	local said = messages(function()
		setup_again(ALL)
	end)

	expect.equality(said, "")
	expect.equality(motions().by_name.w.metadata.label, "Mine")
	expect.equality(motions().by_key.b.name, "own")
	expect.equality(motions().textobjects["("].extractor, "words")

	vim.keymap.set("n", "j", "gj")
	setup_again({})
	expect.equality(vim.fn.maparg("j", "n"), "gj")
	expect.equality(is_mapped("w"), true)
	vim.keymap.del("n", "j")
end

T["second setup"]["two motions of the user with one name still warn"] = function()
	motions().register_many_motions({ mine = words_motion() })

	local said = messages(function()
		motions().register_many_motions({ mine = words_motion() })
	end)

	expect.equality(said:find("already-registered motion: mine", 1, true) ~= nil, true)
end

return T
