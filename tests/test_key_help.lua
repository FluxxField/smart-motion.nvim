-- The list of keys that shows when the user waits
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

-- Notes the last list that showed, and what shows at the end. It keeps looking, because a busy machine can take long
-- to show the list.
local WATCH = [[
	vim.o.timeoutlen = 50
	local function shown()
		for _, win in ipairs(vim.api.nvim_list_wins()) do
			if vim.api.nvim_win_get_config(win).relative ~= "" then
				return table.concat(vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false), " ")
			end
		end
		return "nothing"
	end
	_G.messages = { "nothing", "nothing" }
	vim.uv.new_timer():start(0, 10, vim.schedule_wrap(function()
		local text = shown()
		_G.messages[1] = text ~= "nothing" and text or _G.messages[1]
		_G.messages[2] = text
	end))
]]

---@param cases table[] keys, what is in the list, and what is not
---@param config? table
local function check(cases, config)
	local results = helpers.type_all(vim.tbl_map(function(case)
		return {
			steps = { case[1], "<Esc>" },
			opts = {
				lines = { "one two (three)" },
				cursor = { 1, 0 },
				before = WATCH,
				pause = 700,
				config = vim.tbl_deep_extend("force", {
					key_help_delay_ms = 20,
					presets = { surround = true, delete = true, words = true, search = true, objects = true },
				}, config or {}),
			},
		}
	end, cases))
	for i, case in ipairs(cases) do
		local while_waiting, after = unpack(results[i].messages)
		for _, text in ipairs(case[2]) do
			expect.equality({ case[1], text, while_waiting:find(text, 1, true) ~= nil }, { case[1], text, true })
		end
		for _, text in ipairs(case[3] or {}) do
			expect.equality({ case[1], text, while_waiting:find(text, 1, true) ~= nil }, { case[1], text, false })
		end
		expect.equality({ case[1], after, results[i].errmsg }, { case[1], "nothing", "" })
	end
end

T["shows what can follow"] = function()
	check({
		{ "ds", { "( ) b Parentheses", "q Any quote", "t Tag" }, { "Indentation" } },
		{ "d", { "i inside", "a around", "w ", "d the line" } },
		{ "ys", { "i inside", "w ", "s the line" } },
		{ "di", { "( ) b Parentheses", "i Indentation" }, { "Function call" } },
		{ "ysi", { "( ) b Parentheses", "w " } },
		{ "vi", { "( ) b Parentheses", "i Indentation" } },
		{ "gUa", { "( ) b Parentheses" } },
		{ "ysiw<CR>", { "+ add the next one", "v grow to a label", "; grow to the syntax around it", "* pick more" }, { "undo", "back to" } },
		{ "vS", { "( ( word )", ") b (word)", "t <name>word</name>", "f name(word)" } },
		{ "gs*jk<CR>", { "d x delete", "S surround" } },
	})
end

T["does not show"] = function()
	check({
		-- In time
		{ "dsq", { "nothing" } },
	}, { key_help_delay_ms = 100 })
	check({ { "ds", { "nothing" } } }, { key_help_delay_ms = false })
end

T["the key after it still counts"] = function()
	local results = helpers.type_all(vim.tbl_map(function(steps)
		return {
			steps = steps,
			opts = {
				lines = { "one (two) three" },
				cursor = { 1, 5 },
				config = {
					key_help_delay_ms = 20,
					auto_select_target = true,
					presets = { surround = true, words = true, objects = true },
				},
			},
		}
	end, {
		{ "ds", "(" },
		{ "cs", "(", "]" },
		{ "ys", "i", "w<CR>", "+", ")" },
		{ "v", "i", "(", "S", "]" },
		{ "v", "i", "w", "S", "]" },
		{ "v2", "i", "w", "S", "]" },
		{ "gU", "i", "(" },
		{ "gU2", "i", "w" },
		{ "gU", "i", "w", "$", "." },
		{ "gU", "i", "<Esc>", "x" },
	}))
	local lines = vim.tbl_map(function(result)
		return result.lines[1]
	end, results)
	expect.equality(lines, {
		"one two three",
		"one [two] three",
		"one ((two) three)",
		"one ([two]) three",
		"one ([two]) three",
		"one ([two)] three",
		"one (TWO) three",
		"one (TWO) three",
		"one (TWO) THREE",
		"one (wo) three",
	})
end

return T
