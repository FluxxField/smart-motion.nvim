local consts = require("smart-motion.consts")
local log = require("smart-motion.core.log")

local HISTORY_MAX_SIZE = consts.HISTORY_MAX_SIZE
local HISTORY_VERSION = 2
local HISTORY_MAX_AGE_DAYS_DEFAULT = 30

--- Returns the max age in seconds, reading from config if available.
---@return number
local function get_max_age_secs()
	local config = require("smart-motion.config")
	local days = config.validated and config.validated.history_max_age_days or HISTORY_MAX_AGE_DAYS_DEFAULT
	return days * 24 * 3600
end
local GLOBAL_PINS_MAX = 26 -- A-Z

local M = {
	entries = {},
	pins = {},
	global_pins = {}, -- Cross-project pins keyed by letter A-Z
	-- Pins as this session last read or wrote them, which tells what it changed itself
	_synced_pins = {},
	_synced_global_pins = {},
	max_size = HISTORY_MAX_SIZE,
	max_pins = consts.PINS_MAX_SIZE,
}

--- Returns a dedup key for an entry based on filepath and position.
---@param entry table
---@return string
function M._entry_key(entry)
	local fp = entry.filepath or ""
	local row = entry.target and entry.target.start_pos and entry.target.start_pos.row or 0
	local col = entry.target and entry.target.start_pos and entry.target.start_pos.col or 0
	return fp .. ":" .. row .. ":" .. col
end

-- These are named by a message or by their whole line, not by the text they cover
local NAMED_TARGETS = { diagnostic = true, quickfix = true, mark = true, git_hunk = true }
-- A word or a pin does not move into the middle of another word
local WORD_TARGETS = { words = true, pin = true, global_pin = true }

--- Notes the lines of a target whose text does not say what it covers.
---@param entry table
local function remember_covered(entry)
	local target, motion = entry.target, entry.motion
	-- An operator other than yank has changed them by now
	local changed = motion and motion.infer and motion.trigger_key ~= "y"
	if changed or not (target and NAMED_TARGETS[target.type] and target.start_pos) then
		return
	end

	local bufnr = target.metadata and target.metadata.bufnr
	if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
		local last = (target.end_pos or target.start_pos).row
		local lines = vim.api.nvim_buf_get_lines(bufnr, target.start_pos.row, last + 1, false)
		target.covered = #lines > 0 and lines or nil
	end
end

--- Whether the lines from `row` (1-based) are exactly `block`.
local function is_block(lines, row, block)
	return vim.deep_equal(vim.list_slice(lines, row, row + #block - 1), block)
end

--- Byte columns of line `row` where the text starts that is split into `parts`, one per line.
---@return integer[]
local function columns_of(lines, row, parts)
	local line, first, columns = lines[row], parts[1], {}

	if #parts == 1 then
		local from = line:find(first, 1, true)
		while from do
			table.insert(columns, from - 1)
			from = line:find(first, from + 1, true)
		end
		return columns
	end

	local col = #line - #first
	local last = lines[row + #parts - 1]
	if
		col >= 0
		and line:sub(col + 1) == first
		and is_block(lines, row + 1, vim.list_slice(parts, 2, #parts - 1))
		and last
		and vim.startswith(last, parts[#parts])
	then
		columns = { col }
	end
	return columns
end

--- Whether the character next to a text goes on with the same word.
local function is_glued(outside, edge)
	local class = vim.fn.charclass(edge)
	return outside ~= "" and class ~= 0 and vim.fn.charclass(outside) == class
end

local function is_whole_word(line, col, text)
	return not is_glued(vim.fn.matchstr(line:sub(1, col), ".$"), text)
		and not is_glued(line:sub(col + #text + 1), vim.fn.matchstr(text, ".$"))
end

--- The column closest to `col`. A text that covers `col` counts as there.
---@return integer?
local function closest_column(columns, col, length)
	local closest, closest_distance
	for _, from in ipairs(columns) do
		local distance = from <= col and col < from + length and 0 or math.abs(from - col)
		if not closest or distance < closest_distance then
			closest, closest_distance = from, distance
		end
	end
	return closest
end

--- Looks at `row`, then at the rows below and above it, further and further away.
---@param count integer Number of rows
---@param row integer 1-based
---@param matches fun(row: integer): boolean
---@return integer?
local function nearest_row(count, row, matches)
	row = math.max(1, math.min(row, count))
	for offset = 0, count - 1 do
		if row + offset <= count and matches(row + offset) then
			return row + offset
		end
		if offset > 0 and row - offset >= 1 and matches(row - offset) then
			return row - offset
		end
	end
end

--- A 0-based position that is inside its line
local function position(lines, row, col)
	return { row = row, col = math.max(0, math.min(col, #(lines[row + 1] or ""))) }
end

--- Finds where the text of an entry is now, as the buffer may have changed since it was recorded.
---@param bufnr integer
---@param entry table
---@param lines? string[] All lines of the buffer, when the caller has them
---@return { start_pos: { row: integer, col: integer }, end_pos: { row: integer, col: integer } }? range
function M.locate(bufnr, entry, lines)
	local target = entry.target
	local start, stop = target.start_pos, target.end_pos or target.start_pos
	local text = target.text or ""
	lines = lines or vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)

	local block = target.covered
	if not block and target.type == "lines" then
		block = vim.split(text, "\n", { plain = true })
	end

	if block then
		local row = nearest_row(#lines, start.row + 1, function(row)
			return is_block(lines, row, block)
		end)
		if row then
			return {
				start_pos = position(lines, row - 1, start.col),
				end_pos = position(lines, row - 1 + stop.row - start.row, stop.col),
			}
		end
		return nil
	end

	if NAMED_TARGETS[target.type] then
		return nil
	end

	if text == "" then
		if start.row < #lines then
			return { start_pos = position(lines, start.row, start.col), end_pos = position(lines, start.row, start.col) }
		end
		return nil
	end

	local parts = vim.split(text, "\n", { plain = true })
	local whole = WORD_TARGETS[target.type] and #parts == 1
	-- A pin is recorded at the cursor, which can be anywhere in its word
	local is_pin = target.type == "pin" or target.type == "global_pin"
	local row, col = start.row + 1, nil

	-- Where it was recorded, it counts even as a part of a longer word
	if not is_pin and lines[row] and vim.tbl_contains(columns_of(lines, row, parts), start.col) then
		col = start.col
	else
		row = nearest_row(#lines, row, function(candidate)
			local columns = columns_of(lines, candidate, parts)
			if whole then
				columns = vim.tbl_filter(function(from)
					return is_whole_word(lines[candidate], from, text)
				end, columns)
			end
			col = closest_column(columns, start.col, #parts[1])
			return col ~= nil
		end)
	end

	if not row then
		return nil
	end

	local end_col = #parts == 1 and col + #text or #parts[#parts]
	return {
		start_pos = { row = row - 1, col = col },
		end_pos = { row = row + #parts - 2, col = end_col },
	}
end

function M.add(entry)
	entry.project = M._current_root()
	remember_covered(entry)

	-- Store filepath so we can reopen closed buffers later
	if entry.target and entry.target.metadata and entry.target.metadata.bufnr then
		local ok, name = pcall(vim.api.nvim_buf_get_name, entry.target.metadata.bufnr)
		if ok and name ~= "" then
			entry.filepath = name
		end
	end

	-- Consecutive dedup: if the most recent entry has the same trigger key,
	-- replace it instead of adding a new one (e.g., jjjjj → just keep final j)
	local trigger_key = entry.motion and entry.motion.trigger_key
	if trigger_key and #M.entries > 0 then
		local last_entry = M.entries[1]
		local last_trigger_key = last_entry.motion and last_entry.motion.trigger_key
		if last_trigger_key == trigger_key and last_entry.project == entry.project then
			-- Same motion key as previous — replace it
			-- Carry forward visit_count from the entry we're replacing
			entry.visit_count = (last_entry.visit_count or 1)
			table.remove(M.entries, 1)
			table.insert(M.entries, 1, entry)
			return
		end
	end

	-- Deduplicate: remove existing entry at same location, carry forward visit_count
	local key = M._entry_key(entry)
	local carried_visit_count = 0
	for i = #M.entries, 1, -1 do
		if M._entry_key(M.entries[i]) == key then
			carried_visit_count = M.entries[i].visit_count or 1
			table.remove(M.entries, i)
			break
		end
	end

	entry.visit_count = carried_visit_count + 1

	table.insert(M.entries, 1, entry)

	if #M.entries > M.max_size then
		table.remove(M.entries)
	end
end

function M.last()
	return M.entries[1]
end

function M.clear()
	M.entries = {}
end

--- Computes a frecency score for an entry (higher = more relevant).
---@param entry table
---@return number
function M._frecency_score(entry)
	local visit_count = entry.visit_count or 1
	local elapsed = os.time() - (entry.metadata and entry.metadata.time_stamp or 0)
	local decay
	if elapsed < 3600 then
		decay = 1.0 -- < 1 hour
	elseif elapsed < 86400 then
		decay = 0.8 -- < 1 day
	elseif elapsed < 604800 then
		decay = 0.5 -- < 1 week
	else
		decay = 0.3 -- older
	end
	return visit_count * decay
end

--- Toggles a pin at the current cursor position.
function M.toggle_pin()
	local filepath = vim.api.nvim_buf_get_name(0)
	if filepath == "" then
		vim.notify("Cannot pin: buffer has no file", vim.log.levels.WARN)
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local row = cursor[1] - 1 -- 0-indexed
	local col = cursor[2]
	local cword = vim.fn.expand("<cword>")

	-- Build a pin entry
	local pin_entry = {
		filepath = filepath,
		project = M._current_root(),
		target = {
			text = cword,
			type = "pin",
			start_pos = { row = row, col = col },
			end_pos = { row = row, col = col + #cword },
			metadata = {
				pinned = true,
				filetype = vim.bo.filetype,
			},
		},
		metadata = { time_stamp = os.time() },
	}

	local key = M._entry_key(pin_entry)

	-- Check if already pinned at this location
	for i, pin in ipairs(M.pins) do
		if M._entry_key(pin) == key then
			table.remove(M.pins, i)
			vim.notify("Unpinned", vim.log.levels.INFO)
			return
		end
	end

	-- Check max pins
	if #M.pins >= M.max_pins then
		vim.notify("Max pins reached (" .. M.max_pins .. "). Unpin one first.", vim.log.levels.WARN)
		return
	end

	table.insert(M.pins, pin_entry)
	vim.notify("Pinned (" .. #M.pins .. "/" .. M.max_pins .. ")", vim.log.levels.INFO)
end

--- Gets a pin by index (1-based).
---@param n number
---@return table|nil
function M.get_pin(n)
	if n < 1 or n > #M.pins then
		return nil
	end
	return M.pins[n]
end

--- Jumps to pin at index n (1-based).
---@param n number
function M.jump_to_pin(n)
	local pin = M.get_pin(n)
	if not pin then
		vim.notify("No pin at slot " .. n, vim.log.levels.WARN)
		return
	end

	local filepath = pin.filepath
	local target = pin.target
	if not filepath or not target or not target.start_pos then
		vim.notify("Invalid pin data", vim.log.levels.WARN)
		return
	end

	-- Save to jumplist
	local config = require("smart-motion.config")
	if not config.validated or config.validated.save_to_jumplist then
		vim.cmd("normal! m'")
	end

	-- Open file if needed
	local current_file = vim.api.nvim_buf_get_name(0)
	if current_file ~= filepath then
		if vim.fn.filereadable(filepath) == 0 then
			vim.notify("Pin file no longer exists: " .. vim.fn.fnamemodify(filepath, ":t"), vim.log.levels.WARN)
			return
		end
		vim.cmd("edit " .. vim.fn.fnameescape(filepath))
	end

	-- Jump to position
	local row = target.start_pos.row + 1 -- Convert to 1-indexed
	local col = target.start_pos.col
	local line_count = vim.api.nvim_buf_line_count(0)
	if row > line_count then
		row = line_count
	end
	vim.api.nvim_win_set_cursor(0, { row, col })
	local config = require("smart-motion.config")
	if not config.validated or config.validated.open_folds_on_jump then
		vim.cmd("normal! zv") -- Open folds
	end
end

--- Jumps to the most recent history entry.
function M.jump_to_recent()
	local entry = M.entries[1]
	if not entry then
		vim.notify("No history entries", vim.log.levels.WARN)
		return
	end

	local filepath = entry.filepath
	local target = entry.target
	if not filepath or not target or not target.start_pos then
		vim.notify("Invalid history entry", vim.log.levels.WARN)
		return
	end

	-- Save to jumplist
	local config = require("smart-motion.config")
	if not config.validated or config.validated.save_to_jumplist then
		vim.cmd("normal! m'")
	end

	-- Open file if needed
	local current_file = vim.api.nvim_buf_get_name(0)
	if current_file ~= filepath then
		if vim.fn.filereadable(filepath) == 0 then
			vim.notify("History file no longer exists: " .. vim.fn.fnamemodify(filepath, ":t"), vim.log.levels.WARN)
			return
		end
		vim.cmd("edit " .. vim.fn.fnameescape(filepath))
	end

	-- Jump to position
	local row = target.start_pos.row + 1 -- Convert to 1-indexed
	local col = target.start_pos.col
	local line_count = vim.api.nvim_buf_line_count(0)
	if row > line_count then
		row = line_count
	end
	vim.api.nvim_win_set_cursor(0, { row, col })
	local config = require("smart-motion.config")
	if not config.validated or config.validated.open_folds_on_jump then
		vim.cmd("normal! zv") -- Open folds
	end
end

--- Sets the current cursor location as pin at slot n (1-based).
--- If n > current pin count, appends to end.
--- Replaces existing pin at slot n.
---@param n number
function M.set_pin_at(n)
	if n < 1 or n > M.max_pins then
		vim.notify("Pin slot must be 1-" .. M.max_pins, vim.log.levels.WARN)
		return
	end

	local filepath = vim.api.nvim_buf_get_name(0)
	if filepath == "" then
		vim.notify("Cannot pin: buffer has no file", vim.log.levels.WARN)
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local row = cursor[1] - 1 -- 0-indexed
	local col = cursor[2]
	local cword = vim.fn.expand("<cword>")

	local pin_entry = {
		filepath = filepath,
		project = M._current_root(),
		target = {
			text = cword,
			type = "pin",
			start_pos = { row = row, col = col },
			end_pos = { row = row, col = col + #cword },
			metadata = {
				pinned = true,
				filetype = vim.bo.filetype,
			},
		},
		metadata = { time_stamp = os.time() },
	}

	-- Remove any existing pin at same location (dedup)
	local key = M._entry_key(pin_entry)
	for i, pin in ipairs(M.pins) do
		if M._entry_key(pin) == key then
			table.remove(M.pins, i)
			break
		end
	end

	-- Insert at slot n (or append if n > current count)
	if n > #M.pins + 1 then
		n = #M.pins + 1
	end

	-- Remove existing pin at slot n if it exists
	if M.pins[n] then
		table.remove(M.pins, n)
	end

	table.insert(M.pins, n, pin_entry)

	-- Trim if over max
	while #M.pins > M.max_pins do
		table.remove(M.pins)
	end

	vim.notify("Pin " .. n .. " set (" .. #M.pins .. "/" .. M.max_pins .. ")", vim.log.levels.INFO)
end

-- ============================================================================
-- Global Pins (Cross-Project)
-- ============================================================================

--- Validates a global pin letter (A-Z).
---@param letter string
---@return boolean
local function is_valid_global_pin_letter(letter)
	return type(letter) == "string" and #letter == 1 and letter:match("^[A-Z]$") ~= nil
end

--- Gets the filepath for global pins storage.
---@return string
function M._get_global_pins_filepath()
	return vim.fn.stdpath("data") .. "/smart-motion/global_pins.json"
end

--- Toggles a global pin at the current cursor position.
--- Prompts for a letter A-Z.
function M.toggle_global_pin()
	local filepath = vim.api.nvim_buf_get_name(0)
	if filepath == "" then
		vim.notify("Cannot pin: buffer has no file", vim.log.levels.WARN)
		return
	end

	vim.ui.input({ prompt = "Global pin letter (A-Z): " }, function(input)
		if not input or input == "" then
			return
		end

		local letter = input:upper()
		if not is_valid_global_pin_letter(letter) then
			vim.notify("Invalid pin letter. Use A-Z.", vim.log.levels.WARN)
			return
		end

		local cursor = vim.api.nvim_win_get_cursor(0)
		local row = cursor[1] - 1 -- 0-indexed
		local col = cursor[2]
		local cword = vim.fn.expand("<cword>")

		-- Check if already pinned at this exact location with this letter
		local existing = M.global_pins[letter]
		if existing then
			local existing_key = M._entry_key(existing)
			local current_key = filepath .. ":" .. row .. ":" .. col
			if existing_key == current_key then
				-- Unpin
				M.global_pins[letter] = nil
				M._save_global_pins()
				vim.notify("Global pin " .. letter .. " removed", vim.log.levels.INFO)
				return
			end
		end

		-- Set the global pin
		M.global_pins[letter] = {
			filepath = filepath,
			target = {
				text = cword,
				type = "global_pin",
				start_pos = { row = row, col = col },
				end_pos = { row = row, col = col + #cword },
				metadata = {
					pinned = true,
					global = true,
					filetype = vim.bo.filetype,
				},
			},
			metadata = { time_stamp = os.time() },
		}

		M._save_global_pins()
		vim.notify("Global pin " .. letter .. " set", vim.log.levels.INFO)
	end)
end

--- Sets a global pin at letter without prompting.
---@param letter string
function M.set_global_pin(letter)
	letter = letter:upper()
	if not is_valid_global_pin_letter(letter) then
		vim.notify("Invalid pin letter. Use A-Z.", vim.log.levels.WARN)
		return
	end

	local filepath = vim.api.nvim_buf_get_name(0)
	if filepath == "" then
		vim.notify("Cannot pin: buffer has no file", vim.log.levels.WARN)
		return
	end

	local cursor = vim.api.nvim_win_get_cursor(0)
	local row = cursor[1] - 1
	local col = cursor[2]
	local cword = vim.fn.expand("<cword>")

	M.global_pins[letter] = {
		filepath = filepath,
		target = {
			text = cword,
			type = "global_pin",
			start_pos = { row = row, col = col },
			end_pos = { row = row, col = col + #cword },
			metadata = {
				pinned = true,
				global = true,
				filetype = vim.bo.filetype,
			},
		},
		metadata = { time_stamp = os.time() },
	}

	M._save_global_pins()
	vim.notify("Global pin " .. letter .. " set", vim.log.levels.INFO)
end

--- Jumps to a global pin by letter.
---@param letter string
function M.jump_to_global_pin(letter)
	letter = letter:upper()
	if not is_valid_global_pin_letter(letter) then
		vim.notify("Invalid pin letter. Use A-Z.", vim.log.levels.WARN)
		return
	end

	local pin = M.global_pins[letter]
	if not pin then
		vim.notify("No global pin at " .. letter, vim.log.levels.WARN)
		return
	end

	local filepath = pin.filepath
	local target = pin.target
	if not filepath or not target or not target.start_pos then
		vim.notify("Invalid global pin data", vim.log.levels.WARN)
		return
	end

	-- Save to jumplist
	local config = require("smart-motion.config")
	if not config.validated or config.validated.save_to_jumplist then
		vim.cmd("normal! m'")
	end

	-- Open file if needed
	local current_file = vim.api.nvim_buf_get_name(0)
	if current_file ~= filepath then
		if vim.fn.filereadable(filepath) == 0 then
			vim.notify("Global pin file no longer exists: " .. filepath, vim.log.levels.WARN)
			return
		end
		vim.cmd("edit " .. vim.fn.fnameescape(filepath))
	end

	-- Jump to position
	local row = target.start_pos.row + 1
	local col = target.start_pos.col
	local line_count = vim.api.nvim_buf_line_count(0)
	if row > line_count then
		row = line_count
	end
	vim.api.nvim_win_set_cursor(0, { row, col })
	local config = require("smart-motion.config")
	if not config.validated or config.validated.open_folds_on_jump then
		vim.cmd("normal! zv")
	end
end

--- Saves global pins to disk. Other sessions share the file, so only the letters that this one
--- set or removed are changed in it.
function M._save_global_pins()
	local filepath = M._get_global_pins_filepath()
	local dir = vim.fn.stdpath("data") .. "/smart-motion"

	vim.fn.mkdir(dir, "p")

	local pins = M._read_global_pins() or vim.tbl_extend("force", {}, M.global_pins)
	for letter in pairs(vim.tbl_extend("keep", M.global_pins, M._synced_global_pins)) do
		if M.global_pins[letter] ~= M._synced_global_pins[letter] then
			pins[letter] = M.global_pins[letter]
		end
	end

	local serialized = {}
	for letter, pin in pairs(pins) do
		serialized[letter] = M._serialize_pin(pin)
	end

	local data = {
		version = 1,
		pins = serialized,
	}

	local ok, json = pcall(vim.fn.json_encode, data)
	if not ok then
		log.warn("Failed to encode global pins: " .. tostring(json))
		return
	end

	local write_ok, err = pcall(function()
		local f = io.open(filepath, "w")
		if not f then
			error("Cannot open file for writing: " .. filepath)
		end
		f:write(json)
		f:close()
	end)

	if write_ok then
		M._synced_global_pins = vim.tbl_extend("force", {}, M.global_pins)
	else
		log.warn("Failed to save global pins: " .. tostring(err))
	end
end

--- Reads the global pins that are on disk.
---@return table<string, table>? pins By letter, nil when there is no file that can be read
function M._read_global_pins()
	local filepath = M._get_global_pins_filepath()

	local f = io.open(filepath, "r")
	if not f then
		return nil -- No file yet
	end

	local ok, content = pcall(function()
		local c = f:read("*a")
		f:close()
		return c
	end)

	if not ok or not content or content == "" then
		pcall(function()
			f:close()
		end)
		return nil
	end

	local decode_ok, data = pcall(vim.fn.json_decode, content)
	if not decode_ok or type(data) ~= "table" then
		log.warn("Corrupt global pins file, starting fresh")
		return nil
	end

	if data.version ~= 1 then
		log.warn("Global pins version mismatch, starting fresh")
		return nil
	end

	if type(data.pins) ~= "table" then
		return nil
	end

	local pins = {}
	for letter, raw in pairs(data.pins) do
		if is_valid_global_pin_letter(letter) then
			pins[letter] = M._deserialize_entry(raw)
		end
	end

	return pins
end

--- Loads global pins from disk.
function M._load_global_pins()
	for letter, pin in pairs(M._read_global_pins() or {}) do
		-- Stale check: skip if file doesn't exist
		if pin.filepath and pin.filepath ~= "" and vim.fn.filereadable(pin.filepath) == 1 then
			M.global_pins[letter] = pin
			M._synced_global_pins[letter] = pin
		end
	end
end

--- Gets the project root via git, falling back to cwd.
---@return string
function M._get_project_root()
	local result = vim.fn.system("git rev-parse --show-toplevel 2>/dev/null")
	if vim.v.shell_error == 0 and result and result ~= "" then
		return vim.trim(result)
	end
	return vim.fn.getcwd()
end

local roots = {} -- By working folder, as finding the project runs git

--- The project that what is done now belongs to.
---@return string
function M._current_root()
	local cwd = vim.fn.getcwd()
	roots[cwd] = roots[cwd] or M._get_project_root()
	return roots[cwd]
end

--- Gets the directory for storing history files.
---@return string
function M._get_history_dir()
	return vim.fn.stdpath("data") .. "/smart-motion/history"
end

--- Gets the filepath for a project's history file.
---@param root? string The current project by default
---@return string
function M._get_history_filepath(root)
	root = root or M._get_project_root()
	local hash = vim.fn.sha256(root)
	return M._get_history_dir() .. "/" .. hash .. ".json"
end

--- Serializes a history entry for persistence, stripping session-specific fields.
---@param entry table
---@return table|nil
function M._serialize_entry(entry)
	local ok, result = pcall(function()
		local target = entry.target or {}
		return {
			motion = { trigger_key = entry.motion and entry.motion.trigger_key or "?" },
			target = {
				text = target.text,
				start_pos = target.start_pos,
				end_pos = target.end_pos,
				type = target.type,
				metadata = {
					filetype = target.metadata and target.metadata.filetype or nil,
				},
				covered = target.covered,
			},
			filepath = entry.filepath,
			visit_count = entry.visit_count or 1,
			metadata = { time_stamp = entry.metadata and entry.metadata.time_stamp or os.time() },
		}
	end)
	if ok then
		return result
	end
	return nil
end

--- Deserializes a persisted entry back into a format compatible with history_browse.
---@param data table
---@return table|nil
function M._deserialize_entry(data)
	local ok, result = pcall(function()
		return {
			motion = data.motion or { trigger_key = "?" },
			target = {
				text = data.target and data.target.text or "",
				start_pos = data.target and data.target.start_pos or nil,
				end_pos = data.target and data.target.end_pos or nil,
				type = data.target and data.target.type or nil,
				metadata = {
					filetype = data.target and data.target.metadata and data.target.metadata.filetype or nil,
				},
				covered = data.target and data.target.covered or nil,
			},
			filepath = data.filepath,
			visit_count = data.visit_count or 1,
			metadata = data.metadata or { time_stamp = os.time() },
		}
	end)
	if ok then
		return result
	end
	return nil
end

--- Serializes a pin entry for persistence.
---@param pin table
---@return table|nil
function M._serialize_pin(pin)
	local ok, result = pcall(function()
		local target = pin.target or {}
		return {
			target = {
				text = target.text,
				start_pos = target.start_pos,
				end_pos = target.end_pos,
				type = target.type,
				metadata = {
					pinned = true,
					filetype = target.metadata and target.metadata.filetype or nil,
				},
			},
			filepath = pin.filepath,
			metadata = { time_stamp = pin.metadata and pin.metadata.time_stamp or os.time() },
		}
	end)
	if ok then
		return result
	end
	return nil
end

--- The pins to write for a project. Its file is shared with other sessions, so only what this
--- one set or removed is changed. The order is this session's as soon as it changed a pin.
---@param pins table[] This session's
---@param synced table[] This session's, as last read or written
---@param on_disk table[]
---@return table[]
local function merge_pins(pins, synced, on_disk)
	local changed = #pins ~= #synced
	for i, pin in ipairs(pins) do
		changed = changed or pin ~= synced[i]
	end
	if not changed then
		return on_disk
	end

	local disk_by_key, seen, merged = {}, {}, {}
	for _, pin in ipairs(on_disk) do
		disk_by_key[M._entry_key(pin)] = pin
	end
	for _, pin in ipairs(synced) do
		seen[M._entry_key(pin)] = true
	end

	for _, pin in ipairs(pins) do
		local key = M._entry_key(pin)
		seen[key] = true
		-- One that this session did not touch is as the file has it, or gone
		if vim.tbl_contains(synced, pin) then
			pin = disk_by_key[key]
		end
		if pin then
			table.insert(merged, pin)
		end
	end

	for _, pin in ipairs(on_disk) do
		if not seen[M._entry_key(pin)] then
			table.insert(merged, pin)
		end
	end

	return merged
end

--- Merges in-memory entries with existing disk entries for concurrent session support.
--- Returns { entries = ..., pins = ... }
---@param filepath? string The current project's file by default
---@param entries? table[] All of this session's by default
---@param pins? table[] All of this session's by default
---@param synced? table[] All of this session's by default
---@return table
function M._merge_with_disk(filepath, entries, pins, synced)
	filepath = filepath or M._get_history_filepath()
	entries = entries or M.entries
	pins = pins or M.pins
	synced = synced or M._synced_pins

	local f = io.open(filepath, "r")
	if not f then
		return { entries = entries, pins = pins }
	end

	local read_ok, content = pcall(function()
		local c = f:read("*a")
		f:close()
		return c
	end)

	if not read_ok or not content or content == "" then
		pcall(function() f:close() end)
		return { entries = entries, pins = pins }
	end

	local decode_ok, data = pcall(vim.fn.json_decode, content)
	if not decode_ok or type(data) ~= "table" then
		return { entries = entries, pins = pins }
	end

	-- Accept version 1 or 2
	if data.version ~= 1 and data.version ~= 2 then
		return { entries = entries, pins = pins }
	end

	-- Merge entries
	local seen = {}
	local merged = {}

	for _, entry in ipairs(entries) do
		local key = M._entry_key(entry)
		if not seen[key] then
			seen[key] = true
			table.insert(merged, entry)
		end
	end

	local now = os.time()
	for _, raw in ipairs(data.entries or {}) do
		local entry = M._deserialize_entry(raw)
		if entry then
			local key = M._entry_key(entry)
			if not seen[key] then
				local ts = entry.metadata and entry.metadata.time_stamp or 0
				if (now - ts) <= get_max_age_secs() then
					seen[key] = true
					table.insert(merged, entry)
				end
			else
				-- Disk duplicate: take max visit_count
				for _, mem_entry in ipairs(merged) do
					if M._entry_key(mem_entry) == key then
						local disk_vc = entry.visit_count or 1
						local mem_vc = mem_entry.visit_count or 1
						mem_entry.visit_count = math.max(disk_vc, mem_vc)
						break
					end
				end
			end
		end
	end

	table.sort(merged, function(a, b)
		local ta = a.metadata and a.metadata.time_stamp or 0
		local tb = b.metadata and b.metadata.time_stamp or 0
		return ta > tb
	end)

	while #merged > M.max_size do
		table.remove(merged)
	end

	-- Merge pins
	local merged_pins = pins
	if data.version == 2 and type(data.pins) == "table" then
		local on_disk = {}
		for _, raw in ipairs(data.pins) do
			local pin = M._deserialize_entry(raw)
			if pin then
				table.insert(on_disk, pin)
			end
		end
		merged_pins = merge_pins(pins, synced, on_disk)
	end

	-- Trim pins to max
	while #merged_pins > M.max_pins do
		table.remove(merged_pins)
	end

	return { entries = merged, pins = merged_pins }
end

--- Saves one project's history file.
--- Merges with existing disk entries to preserve other sessions' history.
---@param root string
---@param entries table[]
---@param pins table[]
---@param synced table[]
---@return boolean saved
local function save_project(root, entries, pins, synced)
	local filepath = M._get_history_filepath(root)
	local dir = M._get_history_dir()

	-- Ensure directory exists
	vim.fn.mkdir(dir, "p")

	-- Merge with disk for concurrent session support
	local merged = M._merge_with_disk(filepath, entries, pins, synced)

	local serialized_entries = {}
	for _, entry in ipairs(merged.entries) do
		local s = M._serialize_entry(entry)
		if s then
			table.insert(serialized_entries, s)
		end
	end

	local serialized_pins = {}
	for _, pin in ipairs(merged.pins) do
		local s = M._serialize_pin(pin)
		if s then
			table.insert(serialized_pins, s)
		end
	end

	local data = {
		version = HISTORY_VERSION,
		project_root = root,
		entries = serialized_entries,
		pins = serialized_pins,
	}

	local ok, json = pcall(vim.fn.json_encode, data)
	if not ok then
		log.warn("Failed to encode history: " .. tostring(json))
		return false
	end

	local write_ok, err = pcall(function()
		local f = io.open(filepath, "w")
		if not f then
			error("Cannot open file for writing: " .. filepath)
		end
		f:write(json)
		f:close()
	end)

	if not write_ok then
		log.warn("Failed to save history: " .. tostring(err))
	end
	return write_ok
end

--- Saves all history entries to disk as JSON, each to the project it was loaded for or made in.
function M._save()
	local current = M._current_root()
	local projects = {}
	local function project(root)
		projects[root] = projects[root] or { entries = {}, pins = {}, synced = {} }
		return projects[root]
	end
	project(current)

	-- A project whose pins were all removed is written too
	for kind, items in pairs({ entries = M.entries, pins = M.pins, synced = M._synced_pins }) do
		for _, item in ipairs(items) do
			table.insert(project(item.project or current)[kind], item)
		end
	end

	local synced = {}
	for root, own in pairs(projects) do
		local saved = save_project(root, own.entries, own.pins, own.synced)
		vim.list_extend(synced, saved and own.pins or own.synced)
	end
	M._synced_pins = synced
end

--- Loads history entries from disk.
function M._load()
	local root = M._current_root()
	local filepath = M._get_history_filepath(root)

	local f = io.open(filepath, "r")
	if not f then
		return -- First run or no history file, silent no-op
	end

	local ok, content = pcall(function()
		local c = f:read("*a")
		f:close()
		return c
	end)

	if not ok or not content or content == "" then
		pcall(function() f:close() end)
		return
	end

	local decode_ok, data = pcall(vim.fn.json_decode, content)
	if not decode_ok or type(data) ~= "table" then
		log.warn("Corrupt history file, starting fresh")
		return
	end

	-- Accept version 1 or 2 (backward compat)
	if data.version ~= 1 and data.version ~= 2 then
		log.warn("History file version mismatch (expected " .. HISTORY_VERSION .. "), starting fresh")
		return
	end

	if type(data.entries) ~= "table" then
		return
	end

	local now = os.time()

	-- Load entries
	local loaded = {}
	for _, raw in ipairs(data.entries) do
		local entry = M._deserialize_entry(raw)
		if entry then
			-- Expiry: skip entries older than history_max_age_days
			local ts = entry.metadata and entry.metadata.time_stamp or 0
			if (now - ts) > get_max_age_secs() then
				goto continue_entry
			end

			-- Stale pruning: skip entries for files that no longer exist
			if entry.filepath and entry.filepath ~= "" and vim.fn.filereadable(entry.filepath) == 0 then
				goto continue_entry
			end

			entry.project = root
			table.insert(loaded, entry)
		end
		::continue_entry::
	end

	while #loaded > M.max_size do
		table.remove(loaded)
	end

	M.entries = loaded

	-- Load pins (version 2 only)
	if data.version == 2 and type(data.pins) == "table" then
		local loaded_pins = {}
		for _, raw in ipairs(data.pins) do
			local pin = M._deserialize_entry(raw)
			if pin then
				-- Stale pruning: skip pins for files that no longer exist
				if pin.filepath and pin.filepath ~= "" and vim.fn.filereadable(pin.filepath) == 0 then
					goto continue_pin
				end

				pin.project = root
				table.insert(loaded_pins, pin)
			end
			::continue_pin::
		end

		while #loaded_pins > M.max_pins do
			table.remove(loaded_pins)
		end

		M.pins = loaded_pins
		M._synced_pins = vim.list_extend({}, loaded_pins)
	end
end

--- Sets up VimLeavePre autocmd to save history on exit.
function M._setup_autocmds()
	local group = vim.api.nvim_create_augroup("SmartMotionHistory", { clear = true })
	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = group,
		callback = function()
			M._save()
		end,
	})
end

local is_set_up = false

--- Initialize history persistence: apply config, load from disk, set up autocmds.
---@param cfg SmartMotionConfig
function M.setup(cfg)
	if cfg.history_max_size and type(cfg.history_max_size) == "number" then
		M.max_size = cfg.history_max_size
	end

	if cfg.max_pins and type(cfg.max_pins) == "number" and cfg.max_pins >= 1 then
		M.max_pins = cfg.max_pins
	end

	-- Loading replaces what is there, like what happened since an earlier setup
	if is_set_up then
		M._save()
	end
	is_set_up = true

	M._load()
	M._load_global_pins()
	M._setup_autocmds()
end

return M
