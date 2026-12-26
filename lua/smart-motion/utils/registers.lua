--- Puts text in the registers that Vim would use for the same edit.
local M = {}

local BLACK_HOLE = "_"

---@param flag "unnamed"|"unnamedplus"
---@return boolean
local function has_clipboard(flag)
	return vim.tbl_contains(vim.split(vim.o.clipboard, ","), flag)
end

--- The register the user typed before the keys that run now, as in "ad. Nil without one.
---@return string?
function M.typed()
	local register = vim.v.register
	local is_default = register == '"'
		or (register == "+" and has_clipboard("unnamedplus"))
		or (register == "*" and has_clipboard("unnamed"))
	return not is_default and register or nil
end

--- What to type for a register before an operator of Vim.
---@param register? string
---@return string
function M.prefix(register)
	return register and ('"' .. register) or ""
end

---@param register string
---@param contents { regcontents: string|string[], regtype: string }
---@param is_unnamed? boolean Whether p without a register takes it from here
local function set(register, contents, is_unnamed)
	vim.fn.setreg(register, vim.tbl_extend("force", contents, { isunnamed = is_unnamed }))
end

--- Deletes move up: 1 to 2, 2 to 3, and so on.
local function shift_deletes()
	for i = 9, 2, -1 do
		vim.fn.setreg(tostring(i), vim.fn.getreginfo(tostring(i - 1)))
	end
end

--- Yanks go to register 0, and deletes to 1 or, within a line, to the small delete register.
--- A typed register comes on top of that for deletes of lines, and replaces it for the rest.
---@param lines string[]
---@param regtype "l"|"c"
---@param operator "y"|"d"|"c"
---@param register? string
function M.store(lines, regtype, operator, register)
	if register == BLACK_HOLE then
		return
	end

	-- A list appends to a register ("A) as a new line
	local contents = { regcontents = regtype == "c" and table.concat(lines, "\n") or lines, regtype = regtype }
	if register then
		set(register, contents, true)
	end

	local is_delete = operator ~= "y"
	if is_delete and (regtype == "l" or #lines > 1) then
		shift_deletes()
		set("1", contents, not register)
	elseif not register then
		set(is_delete and "-" or "0", contents, true)
	end

	if not register then
		if has_clipboard("unnamedplus") then
			set("+", contents)
		end
		if has_clipboard("unnamed") then
			set("*", contents)
		end
	end
end

return M
