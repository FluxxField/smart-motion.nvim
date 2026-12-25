--- Reads a key, and lists what it can be when the user waits.
--- which-key cannot do this: it only knows mappings, and these keys are read by SmartMotion.
local input = require("smart-motion.core.input")

local M = {}

---@class SmartMotionKeyHelpItem
---@field key string
---@field label string

--- The colors of which-key when it is there.
---@param name string
---@param fallback string
---@return string
local function color(name, fallback)
	return vim.fn.hlexists(name) == 1 and name or fallback
end

--- Keys that do the same go together, like ( ) and b.
---@param items SmartMotionKeyHelpItem[]
---@return SmartMotionKeyHelpItem[]
function M.merge_equal(items)
	local merged, by_label = {}, {}
	for _, item in ipairs(items) do
		local first = by_label[item.label]
		if first then
			first.key = first.key .. " " .. item.key
		else
			first = { key = item.key, label = item.label }
			by_label[item.label] = first
			table.insert(merged, first)
		end
	end
	return merged
end

--- Put the items in columns, from top to bottom.
---@param items SmartMotionKeyHelpItem[]
---@param width integer
---@return string[] lines
---@return { row: integer, col: integer, end_col: integer }[] keys Where the keys are
local function layout(items, width)
	local cells, cell_width = {}, 0
	for i, item in ipairs(items) do
		cells[i] = item.key .. " " .. item.label
		cell_width = math.max(cell_width, vim.api.nvim_strwidth(cells[i]))
	end
	cell_width = cell_width + 3

	local columns = math.max(1, math.floor((width - 1) / cell_width))
	local height = math.ceil(#items / columns)
	local lines, keys = {}, {}

	for row = 1, height do
		local line = " "
		for i = row, #items, height do
			table.insert(keys, { row = row - 1, col = #line, end_col = #line + #items[i].key })
			line = line .. cells[i] .. (" "):rep(cell_width - vim.api.nvim_strwidth(cells[i]))
		end
		lines[row] = (line:gsub("%s+$", ""))
	end
	return lines, keys
end

---@param title string
---@param items SmartMotionKeyHelpItem[]
---@return fun() close
local function open(title, items)
	items = M.merge_equal(items)
	local lines, keys = layout(items, vim.o.columns)
	local height = math.min(#lines, math.max(1, math.floor(vim.o.lines / 2)))

	local bufnr = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
	local ns = vim.api.nvim_create_namespace("smart_motion_key_help")
	for _, at in ipairs(keys) do
		vim.api.nvim_buf_set_extmark(bufnr, ns, at.row, at.col, {
			end_col = at.end_col,
			hl_group = color("WhichKey", "Function"),
		})
	end

	local winid = vim.api.nvim_open_win(bufnr, false, {
		relative = "editor",
		row = vim.o.lines - vim.o.cmdheight - height - 2,
		col = 0,
		width = vim.o.columns,
		height = height,
		style = "minimal",
		border = { "", "─", "", "", "", "", "", "" },
		title = " " .. title .. " ",
		focusable = false,
		noautocmd = true,
		zindex = 200,
	})
	vim.wo[winid].winhighlight = "Normal:"
		.. color("WhichKeyNormal", "NormalFloat")
		.. ",FloatTitle:"
		.. color("WhichKeyTitle", "FloatTitle")
	vim.cmd("redraw")

	return function()
		pcall(vim.api.nvim_win_close, winid, true)
		pcall(vim.api.nvim_buf_delete, bufnr, { force = true })
		vim.cmd("redraw")
	end
end

--- Wait for a key, until it is time to show the list.
---@return string? key
---@return boolean is_late
function M.read_in_time()
	local cfg = require("smart-motion.config").validated
	return input.read_within(cfg and cfg.key_help_delay_ms or nil)
end

--- Show the list, and wait for a key.
---@param title string
---@param items SmartMotionKeyHelpItem[]
---@return string? key Nil after Ctrl-C
function M.show_and_read(title, items)
	local close = #items > 0 and open(title, items)
	local key = input.read()
	if close then
		close()
	end
	return key
end

--- Wait for a key, and show the list when it takes long.
---@param title string
---@param get_items fun(): SmartMotionKeyHelpItem[]
---@return string? key Nil after Ctrl-C
function M.read(title, get_items)
	local key, is_late = M.read_in_time()
	if is_late then
		return M.show_and_read(title, get_items())
	end
	return key
end

--- The textobjects for one case.
---@param case "inside"|"around"|"surround"
---@return SmartMotionKeyHelpItem[]
function M.textobjects(case)
	local motions = require("smart-motion.motions")
	local items = {}
	for key in pairs(motions.textobjects) do
		local entry = motions.get_textobject(key, case)
		-- Only pairs and calls have something around them that ds can take away
		if entry and (case ~= "surround" or not vim.tbl_isempty(entry.when.surround or {})) then
			table.insert(items, { key = key, label = entry.metadata.label })
		end
	end
	return M.sort(items)
end

--- The motions that can follow an operator, except for keys that already mean something else.
---@param taken? SmartMotionKeyHelpItem[]
---@return SmartMotionKeyHelpItem[]
function M.composables(taken)
	local is_taken = {}
	for _, item in ipairs(taken or {}) do
		is_taken[item.key] = true
	end

	local items = {}
	for key, motion in pairs(require("smart-motion.motions").by_key) do
		if motion.composable and not is_taken[key] then
			table.insert(items, { key = key, label = (motion.metadata.label:gsub("^Jump to ", "")) })
		end
	end
	return M.sort(items)
end

---@param items SmartMotionKeyHelpItem[]
---@return SmartMotionKeyHelpItem[]
function M.sort(items)
	table.sort(items, function(a, b)
		local lower_a, lower_b = a.key:lower(), b.key:lower()
		if lower_a ~= lower_b then
			return lower_a < lower_b
		end
		return a.key > b.key
	end)
	return items
end

return M
