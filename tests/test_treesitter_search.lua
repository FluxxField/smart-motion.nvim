local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local LINES = { "local a = 1", "local b = 2", "print(zed)", "tail()" }

--- Press keys in a Lua file. `<CR>` ends the typing, and the first label is the smallest syntax.
---@param keys string
---@param opts? table
local function press(keys, opts)
	opts = opts or {}
	return helpers.press(keys, {
		lines = opts.lines or LINES,
		cursor = opts.cursor or { 1, 0 },
		config = { presets = { treesitter = true, delete = true, yank = true, change = true } },
		before = "vim.treesitter.start(0, 'lua'); vim.bo.filetype = 'lua'\n" .. (opts.before or ""),
	})
end

T["dR deletes only the syntax that was picked"] = function()
	local result = press("dRzed<CR>ff")
	expect.equality(result.lines, { "local a = 1", "local b = 2", "print", "tail()" })
	expect.equality(result.register, "(zed)")
end

T["dR works for text before the cursor"] = function()
	expect.equality(
		press("dRzed<CR>ff", { cursor = { 4, 3 } }).lines,
		{ "local a = 1", "local b = 2", "print", "tail()" }
	)
end

T["yR yanks the syntax and leaves the text alone"] = function()
	local result = press("yRzed<CR>ff")
	expect.equality(result.lines, LINES)
	expect.equality(result.register, "(zed)")
end

T["cR changes the syntax"] = function()
	expect.equality(press("cRzed<CR>ff[x]<Esc>").lines, { "local a = 1", "local b = 2", "print[x]", "tail()" })
end

T["R works after an operator that SmartMotion does not have"] = function()
	expect.equality(press("gURzed<CR>ff").lines, { "local a = 1", "local b = 2", "print(ZED)", "tail()" })
end

T["R selects the syntax"] = function()
	expect.equality(press("Rzed<CR>ffd").lines, { "local a = 1", "local b = 2", "print", "tail()" })
end

T["R in visual mode selects the syntax instead"] = function()
	expect.equality(press("vjRzed<CR>ffd").lines, { "local a = 1", "local b = 2", "print", "tail()" })
	expect.equality(press("VRzed<CR>ffd").lines, { "local a = 1", "local b = 2", "print", "tail()" })
end

T["R takes the whole syntax when the selection option is exclusive"] = function()
	for _, keys in ipairs({ "Rzed<CR>ffd", "vRzed<CR>ffd", "dRzed<CR>ff" }) do
		expect.equality(press(keys, { before = "vim.o.selection = 'exclusive'" }).lines[3], "print")
	end
end

T["R uses the register that was asked for, and no other"] = function()
	local before = [[
		_G.copied = 0
		local function copy() _G.copied = _G.copied + 1 end
		local function paste() return { { tostring(_G.copied) }, "v" } end
		vim.g.clipboard = {
			name = "test",
			copy = { ["+"] = copy, ["*"] = copy },
			paste = { ["+"] = paste, ["*"] = paste },
		}
	]]
	local put = press('yRzed<CR>ffG0"+p', { before = before })
	expect.equality(put.lines[4], "t0ail()")
	expect.equality(press('"ayRzed<CR>ffG$"ap').lines[4], "tail()(zed)")
end

T["leaving R does nothing, also after an operator"] = function()
	for _, keys in ipairs({ "dRzed<Esc>", "cRzed<Esc>", "cRzed<CR><Esc>", "cRzed<CR>f<Esc>", "cRnothing<CR>" }) do
		-- The x shows that c did not start to insert
		local result = press(keys .. "x")
		expect.equality({ keys, result.lines }, { keys, { "ocal a = 1", unpack(LINES, 2) } })
	end
end

return T
