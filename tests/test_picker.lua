-- The picker visualizer, with each picker that is on this machine.
-- Pickers are looked for in deps/plugins and in the plugin folder of lazy.nvim. The tests on GitHub have all.
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

local ROOT = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h")

---@param name string
---@return string? path
local function plugin(name)
	return vim.iter({ ROOT .. "/deps/plugins/", vim.fn.expand("~/.local/share/nvim/lazy/") })
		:map(function(folder)
			return folder .. name
		end)
		:find(function(path)
			return vim.uv.fs_stat(path) ~= nil
		end)
end

--- What each picker needs to run, "" for Neovim's own list
local PICKERS = {
	snacks = { plugins = { "snacks.nvim" }, setup = [[require("snacks").setup({ picker = {} })]] },
	telescope = { plugins = { "plenary.nvim", "telescope.nvim" }, setup = [[require("telescope").setup({})]] },
	["fzf-lua"] = { plugins = { "fzf-lua" }, setup = [[require("fzf-lua").setup({})]] },
}

local LINES = { "local function one()", "end", "local function two()", "end", "local function three()", "end", "" }

--- Type in a Lua buffer with this picker set up.
---@param name string
---@param steps string[]
---@param opts? { config?: table, before?: string, lines?: string[] }
local function type_with(name, steps, opts)
	opts = opts or {}
	local before = { "vim.bo.filetype = 'lua'" }
	for _, dependency in ipairs(PICKERS[name].plugins) do
		table.insert(before, ("vim.opt.runtimepath:append(%q)"):format(plugin(dependency)))
	end
	table.insert(before, PICKERS[name].setup)
	table.insert(before, opts.before or "")

	return helpers.type(steps, {
		lines = opts.lines or LINES,
		cursor = { 7, 0 },
		pause = 400,
		config = vim.tbl_deep_extend("force", { presets = { misc = true } }, opts.config or {}),
		before = table.concat(before, "\n"),
	})
end

for name, picker in pairs(PICKERS) do
	T[name] = MiniTest.new_set()

	--- Skipped without the plugin, so it is clear what was not tested
	local function case(description, test)
		T[name][description] = function()
			if not vim.iter(picker.plugins):all(plugin) then
				MiniTest.skip(name .. " is not installed")
			end
			test()
		end
	end

	case("picks the target that is searched", function()
		local result = type_with(name, { "gTf", "two", "<CR>" })
		expect.equality(result.cursor, { 3, 0 })
		expect.equality({ result.mode, result.messages, result.errmsg }, { "n", {}, "" })
	end)

	case("changes nothing when it is closed", function()
		local result = type_with(name, { "gTf", "<Esc>", "<Esc>" })
		expect.equality(result.cursor, { 7, 0 })
		expect.equality({ result.lines, result.mode, result.messages, result.errmsg }, { LINES, "n", {}, "" })
	end)

	case("shows one target instead of jumping to it", function()
		local result = type_with(name, { "gTf", "<Esc>", "<Esc>" }, {
			lines = { "local function one()", "end", "", "", "", "", "" },
			config = { auto_select_target = true },
		})
		expect.equality(result.cursor, { 7, 0 })
	end)

	case("runs the action of an operator, and . repeats it", function()
		local result = type_with(name, { "dQ", "two", "<CR>", "." }, {
			config = { presets = { delete = true } },
			before = [[
				require("smart-motion").motions.register("Q", {
					composable = true, collector = "treesitter", extractor = "pass_through", visualizer = "picker",
					action = "jump", map = true, modes = { "n" },
					options = { ts_node_types = { "function_declaration" } },
				})
			]],
		})
		expect.equality(result.lines, { "local function one()", "end", "", "", "" })
		expect.equality({ result.messages, result.errmsg }, { {}, "" })
	end)

	case("extends the selection in visual mode", function()
		local result = type_with(name, { "vQ", "two", "<CR>", "d" }, {
			before = [[
				require("smart-motion").motions.register("Q", {
					collector = "treesitter", extractor = "pass_through", visualizer = "picker",
					action = "jump", map = true, modes = { "x" },
					options = { ts_node_types = { "function_declaration" } },
				})
			]],
		})
		expect.equality(result.lines, { "local function one()", "end", "" })
	end)
end

T["choice"] = MiniTest.new_set()

--- The picker that opens with these plugins, which only have what is needed to be found.
---@param loaded string Lua code
---@param picker? string
local function chosen(loaded, picker)
	return helpers.type({ "gTf" }, {
		lines = LINES,
		cursor = { 7, 0 },
		config = { presets = { misc = true }, picker = picker },
		before = [[
			vim.bo.filetype = "lua"
			local function used(name) return function() vim.api.nvim_buf_set_lines(0, 0, -1, false, { name }) end end
			vim.ui.select = used("select")
		]] .. loaded,
	}).lines[1]
end

local SNACKS =
	[[package.loaded.snacks = { config = { picker = { enabled = true } }, picker = { pick = used("snacks") } }
]]
local SNACKS_OFF = [[package.loaded.snacks = { config = {}, picker = { pick = used("snacks") } }
]]

T["choice"]["is the picker that is there"] = function()
	expect.equality(chosen(""), "select")
	expect.equality(chosen(SNACKS), "snacks")
end

T["choice"]["is not snacks when its picker is off, unless asked"] = function()
	expect.equality(chosen(SNACKS_OFF), "select")
	expect.equality(chosen(SNACKS_OFF, "snacks"), "snacks")
end

T["choice"]["follows the config, if that picker is there"] = function()
	expect.equality(chosen(SNACKS, "select"), "select")
	expect.equality(chosen(SNACKS, "telescope"), "snacks")
	expect.equality(chosen(SNACKS, "nonsense"), "snacks")
end

return T
