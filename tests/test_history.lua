local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin()
			-- Reset history state
			local history = require("smart-motion.core.history")
			history.entries = {}
			history.pins = {}
			history.global_pins = {}
		end,
		post_case = helpers.cleanup,
	},
})

-- =============================================================================
-- _entry_key
-- =============================================================================

T["_entry_key"] = MiniTest.new_set()

T["_entry_key"]["generates key from filepath and position"] = function()
	local history = require("smart-motion.core.history")

	local key = history._entry_key({
		filepath = "/test/file.lua",
		target = { start_pos = { row = 5, col = 10 } },
	})

	expect.equality(key, "/test/file.lua:5:10")
end

T["_entry_key"]["handles missing filepath"] = function()
	local history = require("smart-motion.core.history")

	local key = history._entry_key({
		target = { start_pos = { row = 0, col = 0 } },
	})

	expect.equality(key, ":0:0")
end

T["_entry_key"]["handles missing target"] = function()
	local history = require("smart-motion.core.history")

	local key = history._entry_key({ filepath = "/test.lua" })
	expect.equality(key, "/test.lua:0:0")
end

-- =============================================================================
-- add / last / clear
-- =============================================================================

T["add"] = MiniTest.new_set()

T["add"]["adds entry to front"] = function()
	local history = require("smart-motion.core.history")

	history.add({
		target = { start_pos = { row = 1, col = 0 }, text = "first" },
		metadata = { time_stamp = os.time() },
	})

	local last = history.last()
	expect.no_equality(last, nil)
	expect.equality(last.target.text, "first")
end

T["add"]["deduplicates by position"] = function()
	local history = require("smart-motion.core.history")

	history.add({
		filepath = "/a.lua",
		target = { start_pos = { row = 1, col = 0 }, text = "first" },
		metadata = { time_stamp = os.time() },
	})

	history.add({
		filepath = "/b.lua",
		target = { start_pos = { row = 2, col = 0 }, text = "second" },
		metadata = { time_stamp = os.time() },
	})

	-- Add at same position as first
	history.add({
		filepath = "/a.lua",
		target = { start_pos = { row = 1, col = 0 }, text = "updated first" },
		metadata = { time_stamp = os.time() },
	})

	-- Should have 2 entries (deduped), with updated at front
	expect.equality(#history.entries, 2)
	expect.equality(history.last().target.text, "updated first")
end

T["add"]["consecutive dedup replaces same motion key"] = function()
	local history = require("smart-motion.core.history")

	history.add({
		filepath = "/a.lua",
		target = { start_pos = { row = 1, col = 0 }, text = "first" },
		motion = { trigger_key = "j" },
		metadata = { time_stamp = os.time() },
	})

	history.add({
		filepath = "/a.lua",
		target = { start_pos = { row = 2, col = 0 }, text = "second" },
		motion = { trigger_key = "j" },
		metadata = { time_stamp = os.time() },
	})

	-- Same trigger key consecutively, should replace
	expect.equality(history.last().target.text, "second")
end

T["add"]["increments visit_count on dedup"] = function()
	local history = require("smart-motion.core.history")

	history.add({
		filepath = "/c.lua",
		target = { start_pos = { row = 5, col = 0 }, text = "visit" },
		metadata = { time_stamp = os.time() },
	})

	-- First add: visit_count should be 1
	expect.equality(history.last().visit_count, 1)

	-- Add at same position again
	history.add({
		filepath = "/c.lua",
		target = { start_pos = { row = 5, col = 0 }, text = "visit again" },
		metadata = { time_stamp = os.time() },
	})

	expect.equality(history.last().visit_count, 2)
end

T["add"]["respects max_size"] = function()
	local history = require("smart-motion.core.history")
	local original_max = history.max_size
	history.max_size = 3

	for i = 1, 5 do
		history.add({
			filepath = "/f" .. i .. ".lua",
			target = { start_pos = { row = i, col = 0 }, text = "entry" .. i },
			metadata = { time_stamp = os.time() },
		})
	end

	expect.equality(#history.entries, 3)
	history.max_size = original_max
end

T["clear"] = MiniTest.new_set()

T["clear"]["removes all entries"] = function()
	local history = require("smart-motion.core.history")

	history.add({
		target = { start_pos = { row = 0, col = 0 }, text = "test" },
		metadata = { time_stamp = os.time() },
	})

	history.clear()
	expect.equality(#history.entries, 0)
	expect.equality(history.last(), nil)
end

-- =============================================================================
-- _frecency_score
-- =============================================================================

T["_frecency_score"] = MiniTest.new_set()

T["_frecency_score"]["recent entry scores high"] = function()
	local history = require("smart-motion.core.history")

	local score = history._frecency_score({
		visit_count = 5,
		metadata = { time_stamp = os.time() }, -- just now
	})

	-- decay = 1.0, visit_count * 1.0 = 5
	expect.equality(score, 5.0)
end

T["_frecency_score"]["old entry scores lower"] = function()
	local history = require("smart-motion.core.history")

	local score = history._frecency_score({
		visit_count = 5,
		metadata = { time_stamp = os.time() - 700000 }, -- > 1 week
	})

	-- decay = 0.3, visit_count * 0.3 = 1.5
	expect.equality(score, 1.5)
end

T["_frecency_score"]["defaults visit_count to 1"] = function()
	local history = require("smart-motion.core.history")

	local score = history._frecency_score({
		metadata = { time_stamp = os.time() },
	})

	expect.equality(score, 1.0)
end

-- =============================================================================
-- Serialization
-- =============================================================================

T["serialization"] = MiniTest.new_set()

T["serialization"]["serialize_entry preserves key fields"] = function()
	local history = require("smart-motion.core.history")

	local entry = {
		motion = { trigger_key = "w" },
		target = {
			text = "hello",
			start_pos = { row = 5, col = 3 },
			end_pos = { row = 5, col = 8 },
			type = "word",
			metadata = { filetype = "lua" },
		},
		filepath = "/test.lua",
		visit_count = 3,
		metadata = { time_stamp = 12345 },
	}

	local s = history._serialize_entry(entry)
	expect.no_equality(s, nil)
	expect.equality(s.motion.trigger_key, "w")
	expect.equality(s.target.text, "hello")
	expect.equality(s.filepath, "/test.lua")
	expect.equality(s.visit_count, 3)
end

T["serialization"]["deserialize_entry reconstructs entry"] = function()
	local history = require("smart-motion.core.history")

	local raw = {
		motion = { trigger_key = "j" },
		target = {
			text = "line",
			start_pos = { row = 2, col = 0 },
			end_pos = { row = 2, col = 4 },
			type = "line",
			metadata = { filetype = "python" },
		},
		filepath = "/test.py",
		visit_count = 2,
		metadata = { time_stamp = 99999 },
	}

	local entry = history._deserialize_entry(raw)
	expect.no_equality(entry, nil)
	expect.equality(entry.motion.trigger_key, "j")
	expect.equality(entry.target.text, "line")
	expect.equality(entry.filepath, "/test.py")
	expect.equality(entry.visit_count, 2)
end

T["serialization"]["serialize_pin preserves pin fields"] = function()
	local history = require("smart-motion.core.history")

	local pin = {
		filepath = "/pin.lua",
		target = {
			text = "pinned",
			start_pos = { row = 10, col = 2 },
			end_pos = { row = 10, col = 8 },
			type = "pin",
			metadata = { pinned = true, filetype = "lua" },
		},
		metadata = { time_stamp = 55555 },
	}

	local s = history._serialize_pin(pin)
	expect.no_equality(s, nil)
	expect.equality(s.filepath, "/pin.lua")
	expect.equality(s.target.text, "pinned")
	expect.equality(s.target.metadata.pinned, true)
end

-- =============================================================================
-- get_pin
-- =============================================================================

T["get_pin"] = MiniTest.new_set()

T["get_pin"]["returns nil for invalid index"] = function()
	local history = require("smart-motion.core.history")

	expect.equality(history.get_pin(0), nil)
	expect.equality(history.get_pin(1), nil) -- no pins
	expect.equality(history.get_pin(-1), nil)
end

T["get_pin"]["returns pin at valid index"] = function()
	local history = require("smart-motion.core.history")

	table.insert(history.pins, {
		filepath = "/test.lua",
		target = { text = "pin1", start_pos = { row = 0, col = 0 } },
	})

	local pin = history.get_pin(1)
	expect.no_equality(pin, nil)
	expect.equality(pin.target.text, "pin1")
end

-- =============================================================================
-- setup
-- =============================================================================

T["setup"] = MiniTest.new_set()

T["setup"]["applies config overrides"] = function()
	local history = require("smart-motion.core.history")
	local original_max = history.max_size
	local original_pins = history.max_pins

	history.setup({ history_max_size = 50, max_pins = 5 })

	expect.equality(history.max_size, 50)
	expect.equality(history.max_pins, 5)

	history.max_size = original_max
	history.max_pins = original_pins
end

-- =============================================================================
-- History browser actions
-- =============================================================================

local function open_file(lines)
	local path = vim.fn.tempname() .. ".txt"
	vim.fn.writefile(lines, path)
	vim.cmd("edit " .. vim.fn.fnameescape(path))
	return path
end

local function act(action, entry)
	require("smart-motion.actions.history_browse")._execute_action(action, entry)
end

--- An entry for a target in the current buffer, as a motion records it
local function record(type, text, row, col, end_row, end_col)
	local history = require("smart-motion.core.history")
	history.add({
		motion = { trigger_key = "w" },
		target = {
			type = type,
			text = text,
			start_pos = { row = row, col = col },
			end_pos = { row = end_row or row, col = end_col or col + #text },
			metadata = { bufnr = vim.api.nvim_get_current_buf() },
		},
		metadata = { time_stamp = os.time() },
	})
	return history.last()
end

local function notices_of(fn)
	local messages, notify = {}, vim.notify
	vim.notify = function(message)
		table.insert(messages, message)
	end
	fn()
	vim.notify = notify
	return messages
end

local GONE = "SmartMotion: this text is not there any more"

T["actions"] = MiniTest.new_set()

T["actions"]["on a pin set in the middle of a word take the whole word"] = function()
	local history = require("smart-motion.core.history")
	open_file({ "one twelve three" })
	helpers.set_cursor(1, 6)
	history.toggle_pin()

	act("yank", history.pins[1])
	expect.equality(helpers.get_register('"'), "twelve")

	act("delete", history.pins[1])
	expect.equality(helpers.get_buf_lines(), { "one  three" })
end

T["actions"]["work on a pin in the last word of a line"] = function()
	local history = require("smart-motion.core.history")
	open_file({ "one twelve" })
	helpers.set_cursor(1, 8)
	history.set_pin_at(1)

	act("delete", history.pins[1])
	expect.equality(helpers.get_buf_lines(), { "one " })
end

T["actions"]["follow a word after lines are added above"] = function()
	open_file({ "alpha beta", "gamma" })
	local entry = record("words", "beta", 0, 6)
	vim.api.nvim_buf_set_lines(0, 0, 0, false, { "new line here", "another one" })

	act("delete", entry)
	expect.equality(helpers.get_buf_lines(), { "new line here", "another one", "alpha ", "gamma" })
end

T["actions"]["follow a word after lines are removed above"] = function()
	open_file({ "x", "y", "alpha beta" })
	local entry = record("words", "beta", 2, 6)
	vim.api.nvim_buf_set_lines(0, 0, 2, false, {})

	act("delete", entry)
	expect.equality(helpers.get_buf_lines(), { "alpha " })
end

T["actions"]["look on the same line first, for a whole word"] = function()
	open_file({ "cat", "concatenate cat" })
	local entry = record("words", "cat", 1, 0)

	act("delete", entry)
	expect.equality(helpers.get_buf_lines(), { "cat", "concatenate " })
end

T["actions"]["follow whole lines"] = function()
	open_file({ "keep", "  drop me", "  and me", "end" })
	local entry = record("lines", "  drop me\n  and me", 1, 2, 2, 8)
	vim.api.nvim_buf_set_lines(0, 0, 0, false, { "above" })

	act("delete", entry)
	expect.equality(helpers.get_buf_lines(), { "above", "keep", "end" })
end

T["actions"]["follow text of several lines"] = function()
	open_file({ "call(a,", "  b) tail" })
	local entry = record("treesitter", "(a,\n  b)", 0, 4, 1, 4)
	vim.api.nvim_buf_set_lines(0, 0, 0, false, { "above" })

	act("delete", entry)
	expect.equality(helpers.get_buf_lines(), { "above", "call tail" })
end

T["actions"]["do nothing when the text is gone"] = function()
	open_file({ "alpha beta" })
	local entry = record("words", "beta", 0, 6)
	vim.api.nvim_buf_set_lines(0, 0, -1, false, { "something else entirely" })
	helpers.set_cursor(1, 0)

	for _, action in ipairs({ "delete", "yank", "change" }) do
		vim.fn.setreg('"', "untouched")
		local messages = notices_of(function()
			act(action, entry)
		end)
		expect.equality(messages, { GONE })
		expect.equality(helpers.get_buf_lines(), { "something else entirely" })
		expect.equality(helpers.get_register('"'), "untouched")
	end
end

T["actions"]["follow a target that is named by a message"] = function()
	local history = require("smart-motion.core.history")
	open_file({ "local x = nope" })
	record("diagnostic", "undefined global", 0, 10, 0, 14)
	local saved = history._deserialize_entry(history._serialize_entry(history.last()))
	vim.api.nvim_buf_set_lines(0, 0, 0, false, { "-- above" })

	act("delete", saved)
	expect.equality(helpers.get_buf_lines(), { "-- above", "local x = " })

	local messages = notices_of(function()
		act("delete", saved)
	end)
	expect.equality(messages, { GONE })
end

T["actions"]["change types where the text was"] = function()
	local cases = {
		{ name = "at the end of a line", col = 4, text = "two", expected = "one Xend" },
		{ name = "inside a line", col = 0, text = "one", expected = "Xend two" },
	}

	for _, case in ipairs(cases) do
		local result = helpers.type({
			":lua require('smart-motion.actions.history_browse')._execute_action('change', _G.entry)<CR>",
			"Xend",
			"<Esc>",
		}, {
			lines = { "one two" },
			cursor = { 1, 0 },
			before = string.format(
				[[
				vim.api.nvim_buf_set_name(0, vim.fn.tempname())
				vim.cmd("silent write")
				_G.entry = {
					filepath = vim.api.nvim_buf_get_name(0),
					target = {
						type = "words",
						text = %q,
						start_pos = { row = 0, col = %d },
						end_pos = { row = 0, col = %d },
					},
				}
				]],
				case.text,
				case.col,
				case.col + #case.text
			),
		})
		expect.equality({ case.name, result.lines }, { case.name, { case.expected } })
	end
end

-- =============================================================================
-- History browser search
-- =============================================================================

--- Stands in for nui.nvim, which the tests do not have
local FAKE_NUI = [[
	local function popup()
		return { bufnr = vim.api.nvim_create_buf(false, true), winid = -1 }
	end
	package.loaded["nui.popup"] = popup
	package.loaded["nui.layout"] = setmetatable({ Box = function() end }, {
		__call = function()
			return { mount = function() end, unmount = function() end }
		end,
	})
]]

local BROWSE = ":lua require('smart-motion.actions.history_browse').run()<CR>"

--- Search for the typed text, then take the first match
---@param typed string
---@return integer[] cursor
local function search_and_pick(typed)
	return helpers.press(BROWSE .. "/" .. typed .. "<CR>f", {
		lines = { "start", "naïve", "alpha" },
		cursor = { 1, 0 },
		before = FAKE_NUI .. [[
			local history = require("smart-motion.core.history")
			for row, text in ipairs({ "naïve", "alpha" }) do
				history.add({
					motion = { trigger_key = "w" .. row },
					target = {
						type = "words",
						text = text,
						start_pos = { row = row, col = 0 },
						end_pos = { row = row, col = #text },
						metadata = { bufnr = vim.api.nvim_get_current_buf() },
					},
					metadata = { time_stamp = os.time() },
				})
			end
		]],
	}).cursor
end

T["search"] = MiniTest.new_set()

T["search"]["backspace takes back a key"] = function()
	expect.equality(search_and_pick("naz<BS>"), { 2, 0 })
end

T["search"]["backspace takes back a whole character"] = function()
	expect.equality(search_and_pick("ï€<BS>"), { 2, 0 })
end

-- =============================================================================
-- History collector
-- =============================================================================

local COLLECT = [[
	local sm = require("smart-motion")
	sm.motions.register("gz", {
		collector = "history",
		extractor = "pass_through",
		visualizer = "hint_start",
		action = "jump",
		map = true,
	})
	local history = require("smart-motion.core.history")
	local function add(key, text, row, col, filepath)
		history.add({
			motion = { trigger_key = key },
			filepath = filepath,
			target = {
				type = "words",
				text = text,
				start_pos = { row = row, col = col },
				end_pos = { row = row, col = col + #text },
				metadata = not filepath and { bufnr = vim.api.nvim_get_current_buf() } or nil,
			},
			metadata = { time_stamp = os.time() },
		})
	end
]]

T["collector"] = MiniTest.new_set()

T["collector"]["labels the entries of this buffer where their text is now"] = function()
	local result = helpers.press("gzf", {
		lines = { "added", "one two", "three four" },
		cursor = { 3, 0 },
		before = COLLECT .. [[
			add("a", "four", 1, 6)
			add("b", "elsewhere", 0, 0, "/somewhere/else.txt")
			add("c", "vanished", 1, 0)
			add("d", "added", 0, 0)
		]],
	})
	-- The newest entry that is there gets the first label, and the second label the next one
	expect.equality(result.cursor, { 1, 0 })

	local second = helpers.press("gzj", {
		lines = { "added", "one two", "three four" },
		cursor = { 2, 0 },
		before = COLLECT .. [[
			add("a", "four", 1, 6)
			add("b", "elsewhere", 0, 0, "/somewhere/else.txt")
			add("c", "vanished", 1, 0)
			add("d", "added", 0, 0)
			add("e", "added", 1, 0) -- The same word by now, which gets one label
		]],
	})
	expect.equality(second.cursor, { 3, 6 })
end

T["collector"]["does nothing without an entry to show"] = function()
	local result = helpers.press("gzf", {
		lines = { "one two" },
		cursor = { 1, 0 },
		before = COLLECT .. [[
			add("b", "elsewhere", 0, 0, "/somewhere/else.txt")
		]],
	})
	expect.equality(result.cursor, { 1, 0 })
	expect.equality(result.lines, { "one two" })
end

T["collector"]["gives every entry to a motion that runs one again"] = function()
	helpers.create_buf({ "one two" })
	local history = require("smart-motion.core.history")
	history.add({
		motion = { trigger_key = "w" },
		filepath = "/somewhere/else.txt",
		target = { text = "far", start_pos = { row = 40, col = 0 }, end_pos = { row = 40, col = 3 } },
		metadata = { time_stamp = os.time() },
	})

	local generator = require("smart-motion.collectors.history").run()
	local ok, item = coroutine.resume(generator, helpers.build_ctx(), {}, {
		motion = { action = "run_motion", visualizer = "pass_through" },
	})

	expect.equality(ok, true)
	expect.equality(item.motion.trigger_key, "w")
	expect.equality(item.start_pos, { row = 40, col = 0 })
end

return T
