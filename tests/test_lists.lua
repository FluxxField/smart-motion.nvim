-- Motions that show their targets in a list: the quickfix list
local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set()

--- Press keys in a Lua buffer, and return the quickfix list that is there afterwards.
---@param keys string
---@param opts { lines: string[], config?: table, before?: string }
---@return { text: string, lnum: integer, col: integer }[] list
---@return integer[] cursor
local function quickfix_after(keys, opts)
	local result = helpers.press(keys .. ":lua Report()<CR>", {
		lines = opts.lines,
		cursor = { #opts.lines, 0 },
		config = vim.tbl_deep_extend("force", { presets = { misc = true } }, opts.config or {}),
		before = [[
			vim.bo.filetype = "lua"
			local origin = vim.api.nvim_get_current_win()
			function Report()
				local list = vim.tbl_map(function(entry)
					return { text = entry.text, lnum = entry.lnum, col = entry.col }
				end, vim.fn.getqflist())
				vim.fn.setreg('"', vim.json.encode({ list = list, cursor = vim.api.nvim_win_get_cursor(origin) }))
			end
		]] .. (opts.before or ""),
	})
	local report = vim.json.decode(result.register)
	return report.list, report.cursor
end

local ONE = { "local function one()", "  return 1", "end", "" }

T["quickfix"] = MiniTest.new_set()

T["quickfix"]["one target is listed, not jumped to"] = function()
	local list, cursor = quickfix_after("gQf", { lines = ONE, config = { auto_select_target = true } })
	expect.equality(list, { { text = "local function one()", lnum = 1, col = 1 } })
	expect.equality(cursor, { 4, 0 })
end

T["quickfix"]["is shown in flow too"] = function()
	local list, cursor = quickfix_after("gQf", {
		lines = ONE,
		config = { flow_state_timeout_ms = 5000 },
		before = [[
			local flow = require("smart-motion.core.flow_state")
			flow.start_flow()
		]],
	})
	expect.equality(#list, 1)
	expect.equality(cursor, { 4, 0 })
end

T["quickfix"]["shows the line of code, not all of the function"] = function()
	local list = quickfix_after("gQf", {
		lines = { "local x = {", "  run = function()", "    return 1", "  end,", "}", "" },
	})
	expect.equality(list, { { text = "run = function()", lnum = 2, col = 9 } })
end

T["quickfix"]["shows the message of a diagnostic, on one line"] = function()
	local list = quickfix_after("gQd", {
		lines = ONE,
		before = [[
			vim.diagnostic.set(vim.api.nvim_create_namespace("test"), 0, {
				{ lnum = 1, col = 2, message = "wrong number\nexpected 2", severity = 1 },
			})
		]],
	})
	expect.equality(list, { { text = "wrong number expected 2", lnum = 2, col = 3 } })
end

T["quickfix"]["waits for the end of a search"] = function()
	local result = helpers.type({ "Q", "on", "" }, {
		lines = { "one only off" },
		cursor = { 1, 0 },
		pause = 150,
		before = [[
			require("smart-motion").motions.register("Q", {
				collector = "lines", extractor = "live_search", visualizer = "quickfix", action = "jump",
				map = true, modes = { "n" },
			})
			vim.api.nvim_create_autocmd("FileType", { pattern = "qf", callback = function()
				vim.schedule(function() vim.cmd.wincmd("p"); vim.api.nvim_buf_set_lines(0, 0, -1, false, { #vim.fn.getqflist() .. " found" }) end)
			end })
		]],
	})
	expect.equality(result.lines, { "2 found" })
end

return T
