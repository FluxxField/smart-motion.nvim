--- Draws the pictures in the README and the docs, in the colors of a theme:
---   nvim --clean --headless -l scripts/pictures.lua <folder of the theme> <colorscheme>
--- The ones in this repo use projekt0n/github-nvim-theme with github_dark.
--- It runs the real plugin and copies the screen each time SmartMotion waits for a key.
vim.opt.rtp:prepend(vim.uv.cwd())

local COLUMNS = 64
local CELL_WIDTH, LINE_HEIGHT, FONT_SIZE, MARGIN = 9.6, 22, 16, 18

vim.o.termguicolors = true
if arg[1] then
	vim.opt.rtp:prepend(arg[1])
end
vim.cmd.colorscheme(arg[2] or "default")

--- The color of the first of these highlight groups that has one.
---@param part "fg"|"bg"
---@param ... string
---@return string
local function theme_color(part, ...)
	for _, name in ipairs({ ... }) do
		local color = vim.api.nvim_get_hl(0, { name = name, link = false })[part]
		if color then
			return ("#%06x"):format(color)
		end
	end
	error("The theme has no color for " .. table.concat({ ... }, ", "))
end

local BACKGROUND, TEXT = theme_color("bg", "Normal"), theme_color("fg", "Normal")
local SOFT, PANEL = theme_color("fg", "Comment"), theme_color("bg", "CursorLine", "NormalFloat")

local TOTAL = {
	"local function total(items, tax)",
	"  local sum = 0",
	"  for _, item in ipairs(items) do",
	"    sum = sum + item.price * (1 + tax)",
	"  end",
	"  -- never never round up",
	"  return math.floor(sum)",
	"end",
}
local COLORS = {
	"local colors = { red, green, blue }",
	"",
	"for _, color in ipairs(colors) do",
	"  print(color)",
	"end",
}
local SHAPES = {
	"local function area(width, height)",
	"  return width * height",
	"end",
	"",
	"local function old_area(size)",
	"  return size.width * size.height",
	"end",
	"",
	"print(area(3, 4))",
}
local CALL = {
	'local label = join(first, last, " ")',
	"print(label, width + 2)",
}

---@class Step
---@field keys? string Keys to press, one by one. "<wait>" waits until SmartMotion lists the next keys
---@field pick? string Press the label of the target that starts with this text
---@field show? string What to say below the picture. A step without it goes by quickly

---@class Picture
---@field name string
---@field code string[]
---@field cursor? integer[]
---@field rows? integer
---@field before? fun()
---@field steps Step[]

---@type Picture[]
local PICTURES = {
	{
		name = "delete-word",
		code = TOTAL,
		steps = {
			{ keys = "", show = 'You want to delete the extra "never" in the comment.' },
			{ keys = "d" },
			{ keys = "w", show = "labels every word after the cursor. Find the one you want." },
			{ pick = "never round", show = "Press its label, and the word is deleted." },
		},
	},
	{
		name = "jump-word",
		code = TOTAL,
		rows = 14, -- w puts the line in the middle, which would scroll a small window
		steps = {
			{ keys = "", show = "You want to go to floor." },
			{ keys = "w", show = "labels the words after the cursor." },
			{ pick = "floor", show = "Press its label, and the cursor jumps there." },
		},
	},
	{
		name = "flow",
		code = TOTAL,
		steps = {
			{ keys = "", show = "You want to go to item, and then keep moving." },
			{ keys = "w", show = "labels the words after the cursor." },
			{ pick = "item in", show = "Press its label, and the cursor jumps there." },
			{ keys = "w", show = "moves to the next word, without labels, like in Vim." },
			{ keys = "w", show = "Press w again. As long as you keep moving, there are no labels." },
			{ keys = "j", show = "moves down a line. You can mix motions." },
		},
	},
	{
		name = "search",
		code = SHAPES,
		steps = {
			{ keys = "", show = "You want to go to height, on the second line." },
			{ keys = "s", show = "starts a search. Type the word you want to go to." },
			{ keys = "h", show = "The matches get labels while you type." },
			{ keys = "e", show = "Fewer matches are left. A label is never the next letter of a match." },
			{ pick = "height\n", show = "Press its label, and the cursor jumps there." },
		},
	},
	{
		name = "delete-function",
		code = SHAPES,
		cursor = { 9, 0 },
		steps = {
			{ keys = "", show = "You want to delete the function old_area." },
			{ keys = "d" },
			{ keys = "a" },
			{ keys = "f", show = "labels every function. The cursor can be anywhere." },
			{ pick = "local function old_area", show = "Press its label, and the function is deleted." },
		},
	},
	{
		name = "change-pair",
		code = TOTAL,
		steps = {
			{ keys = "", show = "You want to change the ( ) around 1 + tax to [ ]." },
			{ keys = "cs" },
			{ keys = "(", show = "labels every pair of parentheses." },
			{ pick = "(1 + tax)", show = "Press its label to pick that pair." },
			{ keys = "]", show = "Press ], and the pair is changed." },
		},
	},
	{
		name = "grow",
		code = CALL,
		cursor = { 2, 13 },
		steps = {
			{ keys = "", show = "You want to put ( ) around width + 2. The cursor is on width." },
			{ keys = "ys" },
			{ keys = "i" },
			{ keys = "w", show = "labels the words. For the word at the cursor, you can skip the label." },
			{ keys = ";", show = "grows the selection to the code around the word." },
			{ keys = ")", show = "puts ( ) around the selection." },
		},
	},
	{
		name = "several-words",
		code = COLORS,
		steps = {
			{ keys = "", show = "You want to put quotes around three words, with one command." },
			{ keys = "ys" },
			{ keys = "i" },
			{ keys = "w", show = "labels the words." },
			{ pick = "red", show = "Press a label to pick the first word." },
			{ keys = "*", show = "lets you pick more words. The labels come back." },
			{ pick = "green", show = "Pick the second word." },
			{ pick = "blue", show = "Pick the third word." },
			{ keys = "\r" },
			{ keys = '"', show = 'Press Enter and ", and each word gets its own quotes.' },
		},
	},
	{
		name = "swap-arguments",
		code = CALL,
		steps = {
			{ keys = "", show = "You want to swap the arguments first and last." },
			{ keys = "saa", show = "labels every argument." },
			{ pick = "first", show = "Pick the first argument." },
			{ pick = "last", show = "Pick the second one, and they swap places." },
		},
	},
	{
		name = "windows",
		code = { "function area(size)", "  local width = size.x", "  return width * size.y", "end" },
		rows = 8,
		before = function()
			vim.cmd("rightbelow vnew")
			vim.api.nvim_buf_set_lines(
				0,
				0,
				-1,
				false,
				{ "# Shapes", "", "The area is the", "width times the height." }
			)
			vim.cmd("wincmd p")
		end,
		steps = {
			{ keys = "", show = "You want to go to width, in the other window." },
			{ keys = "s" },
			{ keys = "w" },
			{ keys = "i", show = "The matches in every window get labels." },
			{ pick = "width times", show = "Press a label, and the cursor jumps to that window." },
		},
	},
	{
		name = "next-keys",
		code = TOTAL,
		rows = 11,
		steps = {
			{ keys = "", show = "You want to delete the text inside something." },
			{ keys = "d" },
			{ keys = "i" },
			{ keys = "<wait>", show = "Wait half a second, and a list shows the keys you can press next." },
		},
	},
}

local input = require("smart-motion.core.input")

---@class Cell
---@field text string
---@field fg string
---@field bg? string
---@field bold? boolean
---@field italic? boolean

---@class Frame
---@field screen Cell[][]
---@field keys string[] The keys that are pressed so far
---@field show? string

---@param color? integer
---@return string?
local function hex(color)
	return color and ("#%06x"):format(color)
end

---@param grid integer
---@param row integer
---@param col integer
---@return Cell?
local function read_cell(grid, row, col)
	local ok, cell = pcall(vim.api.nvim__inspect_cell, grid, row, col)
	if not ok or not cell[1] then
		return nil
	end
	local attrs = cell[2] or {}
	local fg, bg = hex(attrs.foreground), hex(attrs.background)
	if attrs.reverse then
		fg, bg = bg or BACKGROUND, fg or TEXT
	end
	return { text = cell[1], fg = fg or TEXT, bg = bg, bold = attrs.bold, italic = attrs.italic }
end

--- What is on the screen, with the floating window on top.
---@return Cell[][]
local function read_screen()
	vim.cmd("redraw!")
	local screen = {}
	for row = 1, vim.o.lines - 1 do
		screen[row] = {}
		for col = 1, COLUMNS do
			screen[row][col] = read_cell(1, row - 1, col - 1)
		end
	end

	for _, win in ipairs(vim.api.nvim_list_wins()) do
		local config = vim.api.nvim_win_get_config(win)
		if config.relative ~= "" then
			local title = config.title and config.title[1][1] or ""
			for col = 1, COLUMNS do
				local char = title:sub(col, col)
				screen[config.row + 1][col] = { text = char == "" and "─" or char, fg = SOFT }
			end
			local lines = vim.api.nvim_buf_get_lines(vim.api.nvim_win_get_buf(win), 0, -1, false)
			local marks = vim.api.nvim_buf_get_extmarks(vim.api.nvim_win_get_buf(win), -1, 0, -1, { details = true })
			for row, line in ipairs(lines) do
				for col = 1, COLUMNS do
					local char = vim.fn.strcharpart(line, col - 1, 1)
					screen[config.row + 1 + row][col] = { text = char == "" and " " or char, fg = TEXT }
				end
				for _, mark in ipairs(marks) do
					if mark[2] == row - 1 then
						for col = mark[3] + 1, mark[4].end_col do
							screen[config.row + 1 + row][col].fg = theme_color("fg", mark[4].hl_group)
						end
					end
				end
			end
		end
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local at = vim.fn.screenpos(0, cursor[1], cursor[2] + 1)
	local cell = screen[at.row][at.col]
	cell.fg, cell.bg = BACKGROUND, TEXT
	return screen
end

--- Label by "bufnr:row:col" of the target, for what is on the screen now.
---@type table<string, string>
local labels = {}

local highlight = require("smart-motion.core.highlight")
for _, name in ipairs({ "apply_single_hint_label", "apply_double_hint_label" }) do
	local apply = highlight[name]
	highlight[name] = function(ctx, cfg, motion_state, target, label, ...)
		local bufnr = target.metadata and target.metadata.bufnr or ctx.bufnr
		labels[("%d:%d:%d"):format(bufnr, target.start_pos.row, target.start_pos.col)] = label
		return apply(ctx, cfg, motion_state, target, label, ...)
	end
end
local clear = highlight.clear
highlight.clear = function(...)
	labels = {}
	return clear(...)
end

--- The label of the target that starts with `text`.
---@param text string
---@return string
local function label_of(text)
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		local bufnr = vim.api.nvim_win_get_buf(win)
		for row, line in ipairs(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)) do
			local col = (line .. "\n"):find(text, 1, true)
			local label = col and labels[("%d:%d:%d"):format(bufnr, row - 1, col - 1)]
			if label then
				return label
			end
		end
	end
	error("No label on " .. text .. ": " .. vim.inspect(labels))
end

---@param picture Picture
---@return Frame[]
local function run(picture)
	vim.cmd("silent! only | silent! %bwipeout!")
	require("smart-motion.core.flow_state").reset()
	vim.o.lines = (picture.rows or #picture.code + 1) + 1
	vim.api.nvim_buf_set_lines(0, 0, -1, false, picture.code)
	vim.bo.filetype = "lua"
	vim.treesitter.start(0, "lua")
	vim.api.nvim_win_set_cursor(0, picture.cursor or { 1, 0 })
	if picture.before then
		picture.before()
	end

	---@type Frame[], string[], string[]
	local frames, typed, queue = {}, {}, {}
	local step, is_done = 1, false
	local rest_of_label = ""

	---@param show? string
	local function add_frame(show)
		table.insert(frames, { screen = read_screen(), keys = vim.list_slice(typed), show = show })
	end

	--- Draws the step before, now that the next key is wanted
	---@return string?
	local function next_key()
		if #queue > 0 then
			return table.remove(queue, 1)
		end
		if rest_of_label ~= "" then
			-- Half of a label of two letters is pressed
			add_frame(("Only the labels that start with %s are left. Next: %s"):format(typed[#typed], rest_of_label))
			local key = rest_of_label
			table.insert(typed, key)
			rest_of_label = ""
			return key
		end
		local previous, current = picture.steps[step - 1], picture.steps[step]
		if previous and not is_done then
			add_frame(previous.show)
		end
		is_done = is_done or not current
		if is_done then
			return input.ESC
		end
		step = step + 1
		if current.keys == "<wait>" then
			return nil
		end

		local keys = current.keys
		if current.pick then
			local label = label_of(current.pick)
			keys, rest_of_label = label:sub(1, 1), label:sub(2)
		end
		---@cast keys string
		queue = vim.split(keys, "")
		for i, key in ipairs(queue) do
			table.insert(typed, key == "\r" and "⏎" or key)
			if i < #queue then
				add_frame()
			end
		end
		return next_key()
	end

	input.read = next_key
	input.read_within = function()
		local key = next_key()
		return key, key == nil
	end
	input.put_back = function(key)
		table.insert(queue, 1, key)
	end

	local keys = next_key()
	while not is_done do
		-- A mapping goes first, as a whole
		keys = keys .. table.concat(queue)
		queue = {}
		vim.api.nvim_feedkeys(keys, "mx", false)
		keys = next_key()
	end
	return frames
end

---@param text string
---@return string
local function escape(text)
	return (text:gsub("[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end

---@param screen Cell[][]
---@return string
local function draw_screen(screen)
	local out = {}
	for row = 1, #screen do
		local y = MARGIN + (row - 1) * LINE_HEIGHT
		local col = 1
		while col <= COLUMNS do
			local first = screen[row][col]
			local text, last = first.text, col
			while last < COLUMNS do
				local cell = screen[row][last + 1]
				local is_same = cell.fg == first.fg and cell.bg == first.bg
				if not is_same or cell.bold ~= first.bold or cell.italic ~= first.italic then
					break
				end
				text, last = text .. cell.text, last + 1
			end
			local x, width = MARGIN + (col - 1) * CELL_WIDTH, (last - col + 1) * CELL_WIDTH
			if first.bg then
				table.insert(
					out,
					('<rect x="%.1f" y="%d" width="%.1f" height="%d" fill="%s"/>'):format(
						x,
						y,
						width,
						LINE_HEIGHT,
						first.bg
					)
				)
			end
			if vim.trim(text) ~= "" then
				local spaces = #text:match("^ *")
				text = vim.trim(text)
				table.insert(
					out,
					('<text x="%.1f" y="%.1f" textLength="%.1f" fill="%s"%s%s>%s</text>'):format(
						x + spaces * CELL_WIDTH,
						y + LINE_HEIGHT * 0.73,
						vim.api.nvim_strwidth(text) * CELL_WIDTH,
						first.fg,
						first.bold and ' font-weight="bold"' or "",
						first.italic and ' font-style="italic"' or "",
						escape(text)
					)
				)
			end
			col = last + 1
		end
	end
	return table.concat(out, "\n")
end

--- How long a frame stays.
---@param frame Frame
---@param is_last boolean
---@return number
local function seconds(frame, is_last)
	return is_last and 3.5 or frame.show and 2.6 or 0.7
end

---@param frames Frame[]
---@return string
local function draw(frames)
	local width = MARGIN * 2 + COLUMNS * CELL_WIDTH
	local rows = #frames[1].screen
	local caption_y = MARGIN * 2 + rows * LINE_HEIGHT
	local height = caption_y + 44
	local total = 0
	for i, frame in ipairs(frames) do
		total = total + seconds(frame, i == #frames)
	end

	local out = {
		('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">'):format(
			width,
			height,
			width,
			height
		),
		"<style>",
		('text { font: %dpx ui-monospace, "JetBrains Mono", "SF Mono", Menlo, Consolas, "DejaVu Sans Mono", monospace;'):format(
			FONT_SIZE
		) .. " white-space: pre }",
		'.say { font: 15px system-ui, -apple-system, "Segoe UI", sans-serif }',
	}
	table.insert(out, (".frame { opacity: 0; animation: %.1fs step-end infinite }"):format(total))
	for i, frame in ipairs(frames) do
		local share = 100 * seconds(frame, i == #frames) / total
		table.insert(out, ("@keyframes show%d { 0%% { opacity: 1 } %.3f%%, 100%% { opacity: 0 } }"):format(i, share))
	end
	table.insert(out, "</style>")
	table.insert(out, ('<rect width="100%%" height="100%%" rx="10" fill="%s"/>'):format(BACKGROUND))
	table.insert(out, ('<path d="M0 %d H%d" stroke="%s"/>'):format(caption_y - 8, width, PANEL))

	local start = 0
	for i, frame in ipairs(frames) do
		table.insert(out, ('<g class="frame" style="animation-name:show%d;animation-delay:%.1fs">'):format(i, start))
		start = start + seconds(frame, i == #frames)
		table.insert(out, draw_screen(frame.screen))

		local x = MARGIN
		if #frame.keys > 0 then
			local key_width = #frame.keys * CELL_WIDTH + 16
			table.insert(
				out,
				('<rect x="%d" y="%d" width="%.1f" height="26" rx="5" fill="%s"/>'):format(
					x,
					caption_y + 3,
					key_width,
					PANEL
				)
			)
			for index, key in ipairs(frame.keys) do
				table.insert(
					out,
					('<text x="%.1f" y="%d" fill="%s" font-weight="bold">%s</text>'):format(
						x + 8 + (index - 1) * CELL_WIDTH,
						caption_y + 21,
						index == #frame.keys and "#ff2fd0" or TEXT,
						escape(key)
					)
				)
			end
			x = x + key_width + 12
		end
		if frame.show then
			local say = '<text class="say" x="%.1f" y="%d" fill="%s">%s</text>'
			table.insert(out, say:format(x, caption_y + 21, TEXT, escape(frame.show)))
		end
		table.insert(out, "</g>")
	end
	table.insert(out, "</svg>")
	return table.concat(out, "\n") .. "\n"
end

--- What each part of a motion does with one line, for dw with the cursor on the first word.
---@return string
local function draw_parts()
	local LINE = "never say never ever again"
	local DIM, HINT, PICKED, FOUND = SOFT, "#ff2fd0", "#2fd0ff", "#2c4a5a"
	local parts = {
		{ "Collector", "where to look", "lines" },
		{ "Extractor", "what to look for", "words" },
		{ "Filter", "which ones count", "after the cursor" },
		{ "Visualizer", "how to show them", "labels" },
		{ "Selection", "which one you want", "you press k" },
		{ "Action", "what to do with it", "delete" },
	}
	local words = { { 1, 5 }, { 7, 9 }, { 11, 15 }, { 17, 20 }, { 22, 26 } }
	local labels = { [7] = "f", [11] = "j", [17] = "k", [22] = "d" }

	local row_height, width = 40, MARGIN * 2 + 690
	local height = #parts * row_height + MARGIN * 2 - 8
	local out = {
		('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d">'):format(
			width,
			height,
			width,
			height
		),
		"<style>",
		('text { font: %dpx ui-monospace, "JetBrains Mono", "SF Mono", Menlo, Consolas, "DejaVu Sans Mono", monospace;'):format(
			FONT_SIZE
		) .. " white-space: pre }",
		'.say { font: 15px system-ui, -apple-system, "Segoe UI", sans-serif }',
		"</style>",
		('<rect width="100%%" height="100%%" rx="10" fill="%s"/>'):format(BACKGROUND),
	}

	for i, part in ipairs(parts) do
		local y = MARGIN + (i - 1) * row_height
		local say = '<text class="say" x="%d" y="%d" fill="%s"%s>%s</text>'
		table.insert(out, say:format(MARGIN, y + 16, TEXT, ' font-weight="bold"', part[1]))
		table.insert(out, say:format(MARGIN + 100, y + 16, SOFT, "", part[2]))
		table.insert(out, say:format(MARGIN + 270, y + 16, HINT, "", part[3]))

		local line = i == #parts and "never say never  again" or LINE
		local cells = {}
		for col = 1, #line do
			cells[col] = { text = line:sub(col, col), fg = i == #parts and TEXT or DIM }
		end
		for index, word in ipairs(i < #parts and words or {}) do
			local is_shown = i == 1 or i == 2 or index > 1
			for col = word[1], word[2] do
				if is_shown and i < 4 then
					cells[col].fg, cells[col].bg = TEXT, FOUND
				elseif i == 5 and word[1] == 17 then
					cells[col].fg, cells[col].bg = BACKGROUND, PICKED
				end
			end
			if i == 4 and labels[word[1]] then
				cells[word[1]] = { text = labels[word[1]], fg = HINT, bold = true }
			end
		end
		if i == 1 then
			for _, cell in ipairs(cells) do
				cell.fg, cell.bg = TEXT, FOUND
			end
		end
		for col, cell in ipairs(cells) do
			local x = MARGIN + 420 + (col - 1) * CELL_WIDTH
			if cell.bg then
				table.insert(
					out,
					('<rect x="%.1f" y="%d" width="%.1f" height="22" fill="%s"/>'):format(
						x,
						y,
						CELL_WIDTH + 0.2,
						cell.bg
					)
				)
			end
			if cell.text ~= " " then
				table.insert(
					out,
					('<text x="%.1f" y="%d" fill="%s"%s>%s</text>'):format(
						x,
						y + 16,
						cell.fg,
						cell.bold and ' font-weight="bold"' or "",
						cell.text
					)
				)
			end
		end
	end
	table.insert(out, "</svg>")
	return table.concat(out, "\n") .. "\n"
end

---@param name string
---@param svg string
local function save(name, svg)
	local file = assert(io.open("assets/" .. name .. ".svg", "w"))
	file:write(svg)
	file:close()
	print("assets/" .. name .. ".svg")
end

vim.o.columns = COLUMNS
vim.o.laststatus, vim.o.ruler, vim.o.showmode = 0, false, false
vim.o.fillchars = "eob: "

vim.o.shadafile = "NONE"
require("smart-motion").setup({
	presets = {
		words = true,
		lines = true,
		search = true,
		delete = true,
		change = true,
		surround = true,
		objects = true,
		treesitter = true,
	},
})

-- The first screen has other colors than the ones after it, so it is not used
run(PICTURES[1])

for _, picture in ipairs(PICTURES) do
	save(picture.name, draw(run(picture)))
end
save("parts", draw_parts())
