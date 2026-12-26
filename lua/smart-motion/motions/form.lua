--- How a motion or textobject is written:
---
---   collector, extractor, ...   its parts
---   options                     its rules
---   when                        what differs in some cases, each written like a motion with only
---                               the parts and options that are different
---
---   when = {
---     operator_pending = { options = { exclude_target = true } },
---     count = { range = "until_word" },
---   }
---
--- The engine reads only this form. `read` turns the older ways to say the same into it.
local M = {}

M.PARTS = { "collector", "extractor", "modifier", "filter", "visualizer", "action", "selection", "range" }

--- The cases of `when`, in the order the engine applies them
M.MOTION_CASES = { "filetype", "normal", "visual", "operator_pending", "insert", "count" }
M.TEXTOBJECT_CASES = { "filetype", "inside", "around", "surround", "count" }

--- By the names a keymap uses (the older form had these) and what mode() returns
local CASE_BY_MODE = {
	n = "normal",
	v = "visual", x = "visual", s = "visual",
	V = "visual", S = "visual", ["\22"] = "visual", ["\19"] = "visual",
	o = "operator_pending", no = "operator_pending",
	i = "insert",
}

--- The case for what mode() returns.
---@param mode string
---@return string?
function M.mode_case(mode)
	return CASE_BY_MODE[mode:sub(1, 2)] or CASE_BY_MODE[mode:sub(1, 1)]
end

---@param old? table
---@param new? table
---@return table?
local function merged(old, new)
	return old and new and vim.tbl_deep_extend("force", old, new) or new or old
end

--- `modes = { "n", o = { ... } }` was a list of modes and what differs in one of them.
---@param modes table
---@param when table
---@return string[]
local function read_modes(modes, when)
	local list = {}
	for _, mode in ipairs(modes) do
		table.insert(list, mode)
	end
	for mode, options in pairs(modes) do
		if type(mode) == "string" then
			table.insert(list, mode)
			local case = CASE_BY_MODE[mode] or mode
			if type(options) == "table" and when[case] ~= false then
				when[case] = merged({ options = options }, when[case])
			end
		end
	end
	return list
end

---@param overrides table<string, table>
---@return table<string, table>
local function read_filetypes(overrides)
	return vim.tbl_map(function(override)
		local case = vim.tbl_extend("force", { options = override.motion_state }, override)
		case.motion_state = nil
		return case
	end, overrides)
end

--- A copy of an entry in the new form. The entry can be a part of one, like what a user changes
--- about a preset. Where both forms say something, the new one wins.
---@param entry table
---@return table
function M.read(entry)
	entry = vim.tbl_extend("force", {}, entry)
	local when = vim.tbl_extend("force", {}, entry.when or {})

	if entry.metadata and entry.metadata.motion_state then
		entry.options = merged(entry.metadata.motion_state, entry.options)
		entry.metadata = vim.tbl_extend("force", {}, entry.metadata)
		entry.metadata.motion_state = nil
	end

	if entry.options and entry.options.filetype_overrides then
		when.filetype = merged(read_filetypes(entry.options.filetype_overrides), when.filetype)
		entry.options = vim.tbl_extend("force", {}, entry.options)
		entry.options.filetype_overrides = nil
	end

	if entry.modes then
		entry.modes = read_modes(entry.modes, when)
	end

	if entry.count_passthrough ~= nil and when.count == nil then
		when.count = entry.count_passthrough
	end
	entry.count_passthrough = nil

	for _, scope in ipairs({ "inside", "around", "surround" }) do
		if entry[scope] then
			when[scope] = merged({ options = entry[scope] }, when[scope])
			entry[scope] = nil
		end
	end

	entry.when = when
	return entry
end

--- An entry with a user's changes. Both can be in either form.
---@param entry table
---@param changes table
---@return table
function M.change(entry, changes)
	entry, changes = M.read(entry), M.read(changes)
	-- "A count works" says nothing about what it does, so what the entry says stays
	if changes.when.count == true and entry.when.count then
		changes.when.count = entry.when.count
	end
	return vim.tbl_deep_extend("force", entry, changes)
end

---@param case table
---@return string[] fields Those that do nothing in a case
local function unknown_fields(case)
	return vim.tbl_filter(function(field)
		return field ~= "options" and not vim.tbl_contains(M.PARTS, field)
	end, vim.tbl_keys(case))
end

--- A case is a table, or false for none. `when.count` can also be true or a function.
---@param name string?
---@param case any
---@return boolean
local function is_case(name, case)
	if name == "count" and (case == true or type(case) == "function") then
		return true
	end
	return case == false or type(case) == "table"
end

--- Take out of `when` what cannot be a case, so that the rest still works.
---@param when table
---@param cases string[] The cases it can have
---@return string[] mistakes What was taken out, for people to read
function M.remove_broken(when, cases)
	local found = {}
	local function report(name, value)
		table.insert(found, ("`when.%s` must be a table, not %s, so it is left out"):format(name, vim.inspect(value)))
	end

	for _, name in ipairs(cases) do
		local case = when[name]
		if name == "filetype" and type(case) == "table" then
			local kept = {}
			for filetype, for_filetype in pairs(case) do
				if is_case(nil, for_filetype) then
					kept[filetype] = for_filetype
				else
					report("filetype." .. filetype, for_filetype)
				end
			end
			when.filetype = kept
		elseif case ~= nil and not is_case(name, case) then
			report(name, case)
			when[name] = nil
		end
	end
	return found
end

--- What is wrong with the `when` of an entry, for people to read.
---@param when table
---@param cases string[] The cases it can have
---@return string[]
function M.mistakes(when, cases)
	local found = {}
	local function check(name, case)
		for _, field in ipairs(type(case) == "table" and unknown_fields(case) or {}) do
			table.insert(
				found,
				("`when.%s.%s` does nothing. Rules go in `when.%s.options`, and parts are: %s"):format(
					name, field, name, table.concat(M.PARTS, ", ")
				)
			)
		end
	end

	for name, case in pairs(when) do
		if not vim.tbl_contains(cases, name) then
			table.insert(found, ("there is no `when.%s`. It can have: %s"):format(name, table.concat(cases, ", ")))
		elseif name == "filetype" then
			for filetype, for_filetype in pairs(case or {}) do
				check("filetype." .. filetype, for_filetype)
			end
		else
			check(name, case)
		end
	end
	return found
end

return M
