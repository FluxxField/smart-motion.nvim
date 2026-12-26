-- With a count, w b e j k cover exactly what they cover in Vim, for every operator.
-- Each case runs on random text and is compared with the same keys in plain Vim.
-- "gz" and "gy" are operators Vim does not have, so nothing here can pass by handing keys to Vim.

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

-- Runs in a child Neovim. Reports every case where SmartMotion and Vim differ.
local COMPARE_SCRIPT = [[
local opts = vim.json.decode(vim.env.SMART_MOTION_PRESS)
vim.opt.runtimepath:prepend(opts.root)
vim.o.swapfile = false
vim.o.report = 9999
require("smart-motion").setup(opts.config)

local function operator(key, action)
	require("smart-motion.motions").register_motion(key, {
		infer = true, collector = "lines", modifier = "weight_distance", filter = "filter_visible",
		visualizer = "hint_start", action = action, map = true, modes = { "n" },
	})
end
operator("gz", "delete_jump")
operator("gy", "yank_jump")

local PIECES = { "one", "two", "x", "a_b", "(", ")", ".", "->", "é", "漢字かな", " ", " ", "  ", "\t" }
math.randomseed(tonumber(vim.env.SMART_MOTION_SEED) or opts.seed)

local AROUND_FOLD = { "aa bb cc", "dd ee ff", "gg hh ii" }

local function random_line()
	local kind = math.random(10)
	if kind <= 2 then return "" end
	if kind == 3 then return ("  "):rep(math.random(2)) end
	local line = {}
	for _ = 1, math.random(6) do
		line[#line + 1] = PIECES[math.random(#PIECES)]
	end
	return table.concat(line)
end

local function reset(lines, cursor, fold)
	-- Something else for "." to repeat when the operator is cancelled
	vim.cmd("normal! ix\27")
	vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
	vim.cmd("normal! zE")
	if fold then
		vim.cmd(("%d,%dfold"):format(fold[1], fold[2]))
	end
	vim.api.nvim_win_set_cursor(0, cursor)
	vim.fn.setreg('"', "unset")
end

local function result(before)
	local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	-- When a motion fails, Vim cancels the operator but still moves the cursor. SmartMotion leaves it.
	local changed = not vim.deep_equal(lines, before)
	return {
		lines = lines,
		-- Vim does not agree with itself on whether an empty range empties the register
		register = vim.fn.getreg('"') ~= "" and vim.fn.getreg('"') or "unset",
		linewise = vim.fn.getregtype('"') == "V",
		cursor = opts.compare_cursor and (changed or opts.operator == "") and vim.api.nvim_win_get_cursor(0) or nil,
	}
end

local differences, total = {}, 0
for _ = 1, opts.cases do
	local lines = {}
	for i = 1, math.random(6) do lines[i] = random_line() end
	local row = math.random(#lines)
	local starts = vim.str_utf_pos(lines[row])
	local cursor = { row, #starts > 0 and starts[math.random(#starts)] - 1 or 0 }
	local count, motion = math.random(opts.max_count), opts.motions[math.random(#opts.motions)]
	local tail = opts.tail or ""
	local fold
	if opts.folds then
		-- With enough around the fold, because Vim stops halfway when a count runs out of text next to one
		local first = math.random(#lines)
		fold = { first + 3, math.random(first + 1, #lines + 1) + 3 }
		lines = vim.iter({ AROUND_FOLD, lines, "last", AROUND_FOLD }):flatten():totable()
		cursor[1] = cursor[1] + 3
	end

	reset(lines, cursor, fold)
	vim.cmd("silent! normal! " .. opts.vim_operator .. count .. motion .. tail)
	local once = vim.api.nvim_buf_get_lines(0, 0, -1, false)
	local did_something = not vim.deep_equal(once, lines)
	if opts.repeat_with and did_something then
		vim.cmd("silent! normal! " .. opts.repeat_with)
	end
	local expected = result(lines)
	-- After the error for a c with nothing to repeat, Neovim waits a second before the next insert.
	-- test_dot_repeat.lua covers that.
	if opts.repeat_with and tail ~= "" and vim.deep_equal(expected.lines, once) then goto continue end -- SKIP

	reset(lines, cursor, fold)
	vim.api.nvim_feedkeys(vim.keycode(opts.operator .. count .. motion .. tail), "tx", false)
	if opts.repeat_with and did_something then
		vim.api.nvim_feedkeys(opts.repeat_with, "tx", false)
	end
	vim.cmd.redraw() -- or messages pile up until Neovim waits for Enter
	local actual = result(lines)

	total = total + 1
	if not vim.deep_equal(actual, expected) then
		differences[#differences + 1] = {
			keys = opts.operator .. count .. motion, lines = lines, fold = fold, cursor = cursor, expected = expected, actual = actual,
		}
	end
	::continue::
end
io.stdout:write("RESULT" .. vim.json.encode({ total = total, differences = #differences, first = differences[1] or vim.NIL }))
]]

local T = MiniTest.new_set()

--- @param opts { operator: string, vim_operator?: string, motions: string[], tail?: string, compare_cursor?: boolean, folds?: boolean }
local function same_as_vim(opts)
	return function()
		local presets = { words = true, lines = true, delete = true, yank = true, change = true }
		local result = helpers.run_child(
			COMPARE_SCRIPT,
			vim.tbl_extend("force", {
				config = vim.tbl_extend("force", vim.deepcopy(helpers.test_config), { presets = presets }),
				vim_operator = opts.operator,
				seed = 1,
				cases = tonumber(vim.env.SMART_MOTION_CASES) or 400,
				max_count = 5,
				compare_cursor = true,
			}, opts)
		)
		expect.equality(result.first, vim.NIL)
	end
end

-- Text for the change to type. When Vim cancels the c, a digit does nothing in normal mode.
local TAIL = "7\27"

for _, motion in ipairs({ "w", "b", "e", "j", "k" }) do
	T["d" .. motion] = same_as_vim({ operator = "d", motions = { motion } })
	T["y" .. motion] = same_as_vim({ operator = "y", motions = { motion }, compare_cursor = false })
	T["c" .. motion] = same_as_vim({ operator = "c", motions = { motion }, tail = TAIL })
	T["custom delete " .. motion] = same_as_vim({ operator = "gz", vim_operator = "d", motions = { motion } })
	T["custom yank " .. motion] =
		same_as_vim({ operator = "gy", vim_operator = "y", motions = { motion }, compare_cursor = false })
end

T["plain motions"] = same_as_vim({ operator = "", motions = { "w", "b", "e", "ge" } })
T["closed folds"] = same_as_vim({ operator = "", motions = { "w", "b", "e" }, folds = true })
T["d with closed folds"] =
	same_as_vim({ operator = "d", motions = { "w", "b", "e", "j", "k" }, folds = true, compare_cursor = false })
T["dge"] = same_as_vim({ operator = "d", motions = { "ge" } })
T["an operator only Vim has"] = same_as_vim({ operator = "gU", motions = { "w", "b", "e", "ge", "j", "k" } })

-- Without the cursor, because Vim also moves it when the repeat itself is cancelled
for _, keys in ipairs({ ".", "2." }) do
	T["d and " .. keys] = same_as_vim({
		operator = "d",
		motions = { "w", "b", "e", "j", "k" },
		repeat_with = keys,
		compare_cursor = false,
	})
	T["c and " .. keys] = same_as_vim({
		operator = "c",
		motions = { "w", "b", "e", "j", "k" },
		tail = TAIL,
		repeat_with = keys,
		compare_cursor = false,
	})
end

return T
