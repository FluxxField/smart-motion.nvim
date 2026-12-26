local log = require("smart-motion.core.log")

---@class SmartMotion.collectors.GitHunks: SmartMotionCollectorModuleEntry
local M = {}

--- Try to get hunks from gitsigns.nvim (most common git integration)
--- @param bufnr number
--- @return table[]|nil hunks List of hunks or nil if gitsigns not available
local function get_gitsigns_hunks(bufnr)
	local ok, gitsigns = pcall(require, "gitsigns")
	if not ok then
		return nil
	end

	-- gitsigns.get_hunks() returns hunks for current buffer
	-- Each hunk has: added, removed, head, lines, start, vend
	local hunks = gitsigns.get_hunks(bufnr)
	if not hunks or #hunks == 0 then
		return nil
	end

	return hunks
end

--- A version of the file as git would check it out.
--- @param dir string
--- @param object string Like `:./name` for the staged one
--- @return string? Nil when git has none, or there is no git
local function read_object(dir, object)
	local ok, git = pcall(vim.system, { "git", "-C", dir, "cat-file", "--filters", object })
	local done = ok and git:wait()
	return done and done.code == 0 and done.stdout or nil
end

--- The text of a file version, written like the buffer's text.
--- @param bufnr number
--- @param text string
--- @return string
local function as_buffer_text(bufnr, text)
	local bo = vim.bo[bufnr]
	if bo.fileencoding ~= "" and bo.fileencoding ~= "utf-8" then
		text = vim.iconv(text, bo.fileencoding, "utf-8") or text
	end
	if bo.bomb then
		text = text:gsub("^\239\187\191", "")
	end
	if bo.fileformat == "dos" then
		text = text:gsub("\r\n", "\n")
	end
	if text ~= "" and text:sub(-1) ~= "\n" then
		text = text .. "\n"
	end
	return text
end

--- Fallback: compare the buffer with what git has of the file
--- @param bufnr number
--- @return table[]|nil hunks List of hunks or nil if not a git repo
local function get_git_diff_hunks(bufnr)
	local filepath = vim.api.nvim_buf_get_name(bufnr)
	if filepath == "" then
		return nil
	end
	filepath = vim.uv.fs_realpath(filepath) or filepath

	local dir = vim.fn.fnamemodify(filepath, ":h")
	local name = vim.fn.fnamemodify(filepath, ":t")

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local text = (#lines > 1 or lines[1] ~= "") and table.concat(lines, "\n") .. "\n" or ""

	local function diff(old)
		return vim.text.diff(as_buffer_text(bufnr, old), text, { result_type = "indices", indent_heuristic = true })
	end

	local staged = read_object(dir, ":./" .. name)
	local changes = staged and diff(staged) or {}
	if #changes == 0 then
		-- Then what is staged. A file with a merge conflict has no staged version either.
		local committed = read_object(dir, "HEAD:./" .. name)
		if committed or staged then
			changes = diff(committed or "")
		end
	end

	local hunks = {}
	for _, change in ipairs(changes --[[@as integer[][] ]]) do
		local _, old_count, new_start, new_count = unpack(change)
		-- Deleted lines leave none, so the line before them stands for them
		local start = math.max(new_start, 1)
		table.insert(hunks, {
			start = start,
			vend = start + math.max(new_count, 1) - 1,
			type = old_count == 0 and "add" or new_count == 0 and "delete" or "change",
		})
	end

	return #hunks > 0 and hunks or nil
end

--- Determine hunk type from gitsigns hunk data
--- @param hunk table
--- @return string "add"|"delete"|"change"
local function get_hunk_type(hunk)
	if hunk.type then
		return hunk.type
	end
	-- Gitsigns format
	if hunk.added and hunk.removed then
		if hunk.added.count > 0 and hunk.removed.count > 0 then
			return "change"
		elseif hunk.added.count > 0 then
			return "add"
		else
			return "delete"
		end
	end
	return "change"
end

--- Collects git hunks (changed regions) as targets.
--- Supports gitsigns.nvim if available, falls back to comparing with git.
--- @return thread A coroutine generator yielding target-like objects
function M.run()
	return coroutine.create(function(ctx, cfg, motion_state)
		local bufnr = ctx.bufnr

		-- Try gitsigns first (most common and accurate)
		local hunks = get_gitsigns_hunks(bufnr)

		-- Fallback to git diff parsing
		if not hunks then
			hunks = get_git_diff_hunks(bufnr)
		end

		if not hunks or #hunks == 0 then
			log.debug("Git hunks collector: no hunks in buffer " .. tostring(bufnr))
			return
		end

		for _, hunk in ipairs(hunks) do
			-- Gitsigns has line 0 for lines deleted at the top
			local start_line = math.max(hunk.start or (hunk.added and hunk.added.start) or 1, 1)
			local end_line = math.max(hunk.vend or hunk["end"] or start_line, start_line)

			-- Get first non-blank column on the start line for better positioning
			local line_text = vim.api.nvim_buf_get_lines(bufnr, start_line - 1, start_line, false)[1] or ""
			local first_col = line_text:find("%S") or 1
			first_col = first_col - 1 -- Convert to 0-indexed

			local last_line = vim.api.nvim_buf_get_lines(bufnr, end_line - 1, end_line, false)[1] or ""
			local hunk_type = get_hunk_type(hunk)

			coroutine.yield({
				text = line_text,
				start_pos = { row = start_line - 1, col = first_col }, -- 0-indexed
				end_pos = { row = end_line - 1, col = #last_line },
				type = "git_hunk",
				metadata = {
					hunk_type = hunk_type,
					start_line = start_line,
					end_line = end_line,
				},
			})
		end
	end)
end

M.metadata = {
	label = "Git Hunks Collector",
	description = "Collects git changed regions (hunks) as jump targets. Supports gitsigns.nvim or falls back to git.",
}

return M
