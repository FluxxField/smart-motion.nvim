--- Changing text: whether it is allowed, and typing in one or several places afterwards.

local NS = vim.api.nvim_create_namespace("smart_motion_edit")
local AUGROUP = "SmartMotionEdit"

local M = {}

---@class SmartMotionPlace
---@field start_pos { row: integer, col: integer }
---@field end_pos { row: integer, col: integer } Exclusive

--- Whether a buffer can change. If not, the user sees the same error as from Vim.
---@param bufnr integer
---@return boolean
function M.is_allowed(bufnr)
	if vim.bo[bufnr].modifiable then
		return true
	end
	vim.api.nvim_echo({ { "E21: Cannot make changes, 'modifiable' is off" } }, true, { err = true })
	return false
end

---@param a { row: integer, col: integer }
---@param b { row: integer, col: integer }
---@return boolean
function M.is_before(a, b)
	return a.row < b.row or (a.row == b.row and a.col < b.col)
end

--- Places in one buffer, in order, where those that overlap or have nothing between them are one.
---@param places SmartMotionPlace[]
---@return SmartMotionPlace[]
function M.join(places)
	local sorted = vim.list_extend({}, places)
	table.sort(sorted, function(a, b)
		return M.is_before(a.start_pos, b.start_pos)
	end)

	local joined = {}
	for _, place in ipairs(sorted) do
		local last = joined[#joined]
		if not last or M.is_before(last.end_pos, place.start_pos) then
			table.insert(joined, { start_pos = place.start_pos, end_pos = place.end_pos })
		elseif M.is_before(last.end_pos, place.end_pos) then
			last.end_pos = place.end_pos
		end
	end
	return joined
end

--- Replace the text in several places, which do not overlap.
---@param bufnr integer
---@param edits { start_pos: { row: integer, col: integer }, end_pos: { row: integer, col: integer }, text?: string }[]
function M.replace(bufnr, edits)
	local sorted = vim.list_extend({}, edits)
	table.sort(sorted, function(a, b)
		return M.is_before(b.start_pos, a.start_pos)
	end)

	-- The last one first, because a change moves everything after it
	for _, edit in ipairs(sorted) do
		local first, last = edit.start_pos, edit.end_pos
		vim.api.nvim_buf_set_text(bufnr, first.row, first.col, last.row, last.col, { edit.text or "" })
	end
end

--- Go on in insert mode, where one undo takes back what was deleted and what is typed.
---@param winid integer
---@param pos { row: integer, col: integer }
---@param on_leave? fun() Runs when insert mode ends
---@return integer augroup For what else has to stop when insert mode ends
function M.start_insert(winid, pos, on_leave)
	if winid ~= 0 and winid ~= vim.api.nvim_get_current_win() then
		vim.api.nvim_set_current_win(winid)
	end
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_win_set_cursor(0, { pos.row + 1, pos.col })

	local augroup = vim.api.nvim_create_augroup(AUGROUP, { clear = true })
	-- Vim starts a new undo step for the first character, so join it from there
	vim.api.nvim_create_autocmd("InsertCharPre", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			pcall(vim.cmd, "undojoin")
		end,
	})
	vim.api.nvim_create_autocmd("InsertLeave", {
		group = augroup,
		buffer = bufnr,
		once = true,
		callback = function()
			vim.api.nvim_del_augroup_by_id(augroup)
			if on_leave then
				on_leave()
			end
		end,
	})

	-- Past the last character, only `startinsert!` types at the end of the line
	local is_line_end = pos.col >= #vim.api.nvim_get_current_line()
	vim.cmd(is_line_end and "startinsert!" or "startinsert")
	return augroup
end

--- Delete the text in several places and type in the first one. The others get the same while the user types.
---@param winid integer
---@param places SmartMotionPlace[] In the buffer of the window
---@param opts? { pattern?: string, on_leave?: fun(text: string) } The pattern takes a part of what is typed
function M.type_in_all(winid, places, opts)
	opts = opts or {}
	local bufnr = vim.api.nvim_win_get_buf(winid)
	places = M.join(places)
	local first_row = places[1].start_pos.row

	-- Each mark grows with the text that goes in it
	local marks = {}
	for i, place in ipairs(places) do
		local start_pos, end_pos = place.start_pos, place.end_pos
		marks[i] = vim.api.nvim_buf_set_extmark(bufnr, NS, start_pos.row, start_pos.col, {
			end_row = end_pos.row,
			end_col = end_pos.col,
			right_gravity = false,
			end_right_gravity = true,
			hl_group = i > 1 and "SmartMotionSelected" or nil,
		})
		if start_pos.row ~= first_row then
			-- Shows where the text goes, also while there is none
			vim.api.nvim_buf_set_extmark(bufnr, NS, end_pos.row, end_pos.col, {
				virt_text = { { "|", "SmartMotionSelected" } },
				virt_text_pos = "inline",
			})
		end
	end
	M.replace(bufnr, places)

	---@param i integer
	---@return SmartMotionPlace
	local function place_of(i)
		local row, col, details = unpack(vim.api.nvim_buf_get_extmark_by_id(bufnr, NS, marks[i], { details = true }))
		return { start_pos = { row = row, col = col }, end_pos = { row = details.end_row, col = details.end_col } }
	end

	---@return string[]
	local function typed()
		local place = place_of(1)
		local first, last = place.start_pos, place.end_pos
		local lines = vim.api.nvim_buf_get_text(bufnr, first.row, first.col, last.row, last.col, {})
		return opts.pattern and { lines[1]:match(opts.pattern) or "" } or lines
	end

	local synced = { "" }
	local function sync()
		local lines = typed()
		if vim.deep_equal(lines, synced) then
			return
		end
		synced = lines

		for i = #marks, 2, -1 do
			local place = place_of(i)
			local first, last = place.start_pos, place.end_pos
			pcall(vim.cmd, "undojoin")
			vim.api.nvim_buf_set_text(bufnr, first.row, first.col, last.row, last.col, lines)
		end
	end

	local augroup = M.start_insert(winid, places[1].start_pos, function()
		-- Vim skips TextChangedI for keys that come in fast
		sync()
		vim.api.nvim_buf_clear_namespace(bufnr, NS, 0, -1)
		if opts.on_leave then
			opts.on_leave(table.concat(synced, "\n"))
		end
	end)
	vim.api.nvim_create_autocmd({ "TextChangedI", "TextChangedP" }, {
		group = augroup,
		buffer = bufnr,
		callback = sync,
	})
end

return M
