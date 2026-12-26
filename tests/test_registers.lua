-- Which registers the operators use, compared with Vim itself
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local LINES = { "one two three", "four five six", "seven eight nine" }
local PRESETS = { words = true, lines = true, delete = true, yank = true, change = true, paste = true }

-- Leaves the registers in the buffer, where press can see them
local SHOW = [[
	_G.show = function()
		local shown = {}
		for _, name in ipairs({ '"', "a", "0", "-", "1", "2" }) do
			table.insert(shown, name .. "=" .. vim.fn.getreg(name):gsub("\n", "/"))
		end
		vim.api.nvim_buf_set_lines(0, 0, -1, false, shown)
	end
]]

---@param keys string
---@param before? string
---@return string[]
local function registers_after(keys, before)
	return helpers.press(keys .. "<Cmd>lua show()<CR>", {
		lines = LINES,
		cursor = { 1, 0 },
		config = { presets = PRESETS },
		before = SHOW .. (before or ""),
	}).lines
end

--- Our keys leave the registers like these keys of Vim do.
---@param ours string
---@param vims string
local function check_same(ours, vims)
	-- A quote in a :normal string needs no escape inside [[ ]]
	local native = registers_after("", ("vim.cmd([[exe 'normal! %s']])"):format((vims:gsub("<Esc>", "\27"))))
	expect.equality({ ours, registers_after(ours) }, { ours, native })
end

T["a yank goes to register 0, a delete does not"] = function()
	check_same("yww", "ye")
	check_same("yy+dww", "yyjde")
	check_same("yy+cwwX<Esc>", "yyjcwX<Esc>")
end

T["deleted lines go to register 1 and move the older ones up"] = function()
	check_same("djjdjj", "dddd")
	check_same("d2j", "d2j")
	check_same("djjdww", "ddde")
end

T["a typed register is used"] = function()
	check_same('"ayww', '"aye')
	check_same('"adww', '"ade')
	check_same('"acwwX<Esc>', '"acwX<Esc>')
	check_same('"adjj', '"add')
	check_same('"adww+"Adww', '"ade+"Ade')
end

T["a typed register is used when Vim does the rest"] = function()
	check_same('"add', '"add')
	check_same('"ad$', '"ad$')
	check_same('"a2dd', '"a2dd')
	check_same('"adiw', '"adiw')
	check_same('"ayG', '"ayG')
	check_same('"ad2w', '"ad2w')
end

T["the black hole register keeps the others"] = function()
	check_same('yww"_dww', 'ye"_de')
	check_same('yww"_dd', 'ye"_dd')
end

T["a dot uses the typed register again"] = function()
	check_same('"adww+.', '"ade+.')
end

T["paste takes a register and a count"] = function()
	local function paste(keys)
		return helpers.press(keys, { lines = { "ab cd", "ef" }, cursor = { 1, 0 }, config = { presets = PRESETS } }).lines
	end
	expect.equality(paste('"ayl+"byl-$"aPbf'), { "ab acd", "ef" })
	expect.equality(paste("yl3p$"), { "aaaab cd", "ef" })
	expect.equality(paste("yl3Pl"), { "aaaab cd", "ef" })
	expect.equality(paste("yy2ppx"), { "ab cd", "b cd", "ab cd", "ef" })
end

T["the clipboard option decides which registers get a copy"] = function()
	local before = [[
		_G.copied = {}
		local function copy(name) return function(lines) _G.copied[name] = lines[1] end end
		local function paste() return { { "" }, "v" } end
		vim.g.clipboard = { name = "test", copy = { ["+"] = copy("+"), ["*"] = copy("*") }, paste = { ["+"] = paste, ["*"] = paste } }
		_G.show = function()
			vim.api.nvim_buf_set_lines(0, 0, -1, false, { "+" .. (_G.copied["+"] or ""), "*" .. (_G.copied["*"] or "") })
		end
		vim.o.clipboard = ]]
	expect.equality(registers_after("yww", before .. "'unnamedplus'"), { "+one", "*" })
	expect.equality(registers_after("yww", before .. "'unnamed'"), { "+", "*one" })
	expect.equality(registers_after("yww", before .. "''"), { "+", "*" })
	expect.equality(registers_after('"ayww', before .. "'unnamedplus'"), { "+", "*" })
end

return T
