-- g/ and :SmartMotionKeys, the searchable list of every key
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

-- Notes the lines of the list, and picks the one that starts with _G.pick
local PICKER = [[
	vim.ui.select = function(items, opts, on_choice)
		local picked
		for _, item in ipairs(items) do
			local line = opts.format_item(item):gsub("%s+", " ")
			table.insert(_G.messages, line)
			if _G.pick and vim.startswith(line, _G.pick .. " ") then
				picked = item
			end
		end
		on_choice(picked)
	end
]]

local PRESETS = { surround = true, delete = true, words = true, search = true, misc = true, objects = true }

---@param steps string[]
---@param opts? { pick?: string, config?: table, before?: string }
local function open(steps, opts)
	opts = opts or {}
	return {
		steps = steps,
		opts = {
			lines = { "one (two) three" },
			cursor = { 1, 5 },
			before = PICKER .. ("_G.pick = %s\n"):format(vim.inspect(opts.pick)) .. (opts.before or ""),
			config = vim.tbl_extend("force", { auto_select_target = true, presets = PRESETS }, opts.config or {}),
		},
	}
end

T["lists what is turned on"] = function()
	local all, few, own = unpack(helpers.type_all({
		open({ "g/" }),
		open({ "g/" }, { config = { presets = { misc = { gmd = false } }, expansion_keys = { ["+"] = "", L = "expand_forward" } } }),
		open({ "g/" }, { before = "vim.keymap.set('n', 'w', 'W', { desc = 'My own' })" }),
	}))
	for _, line in ipairs({
		"d Delete Action normal",
		"w Jump to Start of Word after cursor normal, visual, after an operator",
		"S Fuzzy Search normal, after an operator",
		"S Surround visual selection visual",
		"i( i) ib inside Parentheses after an operator or v",
		"aq around Any quote after an operator or v",
		"ds( ds) dsb Delete Surround: Parentheses normal",
		"dsf Delete Surround: Function call normal",
		"yss Surround Add: the line normal",
		"g1 ... g9 Jump to pin 1-9 normal",
		"gPA ... gPZ Set global pin A-Z normal",
		"+ add the next one after picking a target",
		"g/ Search all SmartMotion keys normal",
	}) do
		expect.equality({ line, vim.tbl_contains(all.messages, line) }, { line, true })
	end
	expect.equality(all.errmsg, "")

	local text = table.concat(few.messages, "\n") .. "\n"
	for wanted, is_there in pairs({
		["gmy "] = true,
		["gmd "] = false,
		["ds( "] = false,
		["i( "] = false,
		["\n+ "] = false,
		["L add the next one"] = true,
	}) do
		expect.equality({ wanted, text:find(wanted, 1, true) ~= nil }, { wanted, is_there })
	end

	-- A key the user has taken for something else is not ours in that mode
	expect.equality(
		vim.tbl_contains(own.messages, "w Jump to Start of Word after cursor visual, after an operator"),
		true
	)
end

T["the command searches"] = function()
	local quote, none = unpack(helpers.type_all({
		open({ ":SmartMotionKeys QUOTE delete<CR>" }),
		open({ ":SmartMotionKeys nothinglikeit<CR>" }),
	}))
	expect.equality(quote.messages, {
		'ds" Delete Surround: Double quotes normal',
		"ds' Delete Surround: Single quotes normal",
		"dsq Delete Surround: Any quote normal",
	})
	expect.equality(none.messages, { "SmartMotion: no key found for 'nothinglikeit'" })
end

T["runs the one you pick"] = function()
	local surround, textobject, motion, later, cancelled = unpack(helpers.type_all({
		open({ "g/" }, { pick = "ds(" }),
		open({ "g/", "d" }, { pick = "i(" }),
		open({ "g/", "w<CR>" }, { pick = "d" }),
		open({ "g/" }, { pick = "+" }),
		open({ "g/" }),
	}))
	expect.equality(surround.lines, { "one two three" })
	expect.equality(textobject.lines, { "one () three" })
	expect.no_equality(motion.lines, { "one (two) three" })
	expect.equality(later.lines, { "one (two) three" })
	expect.equality(later.messages[#later.messages], "SmartMotion: you can only use + after picking a target")
	expect.equality(cancelled.lines, { "one (two) three" })
	expect.equality(cancelled.mode, "n")
end

return T
