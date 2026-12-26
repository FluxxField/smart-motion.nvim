-- Operators on a target in another split, with real keys in a separate Neovim

local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local SPLIT_SCRIPT = [[
local opts = vim.json.decode(vim.env.SMART_MOTION_PRESS)
vim.opt.runtimepath:prepend(opts.root)
vim.o.swapfile = false
require("smart-motion").setup(opts.config)

local here = vim.api.nvim_get_current_win()
vim.api.nvim_buf_set_lines(0, 0, -1, false, opts.here)
vim.cmd("vsplit")
if opts.there then
	vim.cmd("enew")
	vim.api.nvim_buf_set_lines(0, 0, -1, false, opts.there)
end
local there = vim.api.nvim_get_current_win()
vim.api.nvim_set_current_win(here)
vim.api.nvim_win_set_cursor(here, opts.cursor)

vim.api.nvim_feedkeys(vim.keycode(opts.keys), "tx", false)
local function lines(win)
	return vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
end
io.stdout:write("RESULT" .. vim.json.encode({
	here = lines(here),
	there = lines(there),
	register = vim.fn.getreg('"'),
	stayed = vim.api.nvim_get_current_win() == here,
	cursor = vim.api.nvim_win_get_cursor(here),
}))
]]

local HERE = { "a one", "a two", "a three", "a four" }
local THERE = { "b one", "b two", "b goal b", "b four" }

local function press(keys, opts)
	return helpers.run_child(
		SPLIT_SCRIPT,
		vim.tbl_extend("force", {
			config = vim.tbl_extend("force", vim.deepcopy(helpers.test_config), {
				presets = { search = true, delete = true, yank = true, change = true },
				search_timeout_ms = 20,
			}),
			keys = keys,
			here = HERE,
			there = THERE,
			cursor = { 1, 2 },
		}, opts or {})
	)
end

local T = MiniTest.new_set()

T["a match in another file"] = MiniTest.new_set({ parametrize = { { "s" }, { "S" } } })

T["a match in another file"]["is all that d takes"] = function(search)
	local result = press("d" .. search .. "goal<CR>f")
	expect.equality(result.there, { "b one", "b two", "b  b", "b four" })
	expect.equality(result.here, HERE)
	expect.equality(result.register, "goal")
end

T["a match in another file"]["is all that c takes"] = function(search)
	local result = press("c" .. search .. "goal<CR>fnew<Esc>")
	expect.equality(result.there, { "b one", "b two", "b new b", "b four" })
	expect.equality(result.here, HERE)
end

T["a match in another file"]["is all that y takes, and the cursor stays"] = function(search)
	local result = press("y" .. search .. "goal<CR>f")
	expect.equality(result.register, "goal")
	expect.equality(result.there, THERE)
	expect.equality(result.stayed, true)
	expect.equality(result.cursor, { 1, 2 })
end

T["in the same file, d still goes from the cursor through the match"] = function()
	local result = press("dsthree<CR>f", { there = false })
	expect.equality(result.here, { "a ", "a four" })
end

T["one label for a match shown in two windows"] = function()
	-- The first two labels are f and d. With one match there is no d.
	expect.equality(press("dsthree<CR>dx", { there = false }).here, { "a ne", "a two", "a three", "a four" }) -- x at the cursor
	expect.equality(press("sthree<CR>d", { there = false }).cursor, { 1, 2 })
end

return T
