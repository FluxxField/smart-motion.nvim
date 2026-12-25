--- How a module says what the engine should do next: return one of consts.EXIT_TYPE.
--- Throwing it with M.throw works too, from anywhere inside a collector, extractor, filter or visualizer.
local consts = require("smart-motion.consts")

local M = {}

local EXIT_FLAG = "__smart_motion_exit__"

function M.throw(exit_type)
	error({ [EXIT_FLAG] = true, exit_type = exit_type }, 0)
end

function M.throw_if(cond, exit_type)
	if cond then
		M.throw(exit_type)
	end
end

function M.wrap(fn)
	local ok, result = pcall(fn)

	if not ok and type(result) == "table" and result[EXIT_FLAG] then
		return result.exit_type
	elseif not ok then
		error(result, 0)
	end

	return nil
end

--- What a module said to do next, by returning or by throwing it. Other return values mean nothing.
---@param fn fun(): any
---@return string? next_step
function M.step_from(fn)
	local returned
	local thrown = M.wrap(function()
		returned = fn()
	end)
	local next_step = thrown or returned

	return vim.tbl_contains(vim.tbl_values(consts.EXIT_TYPE), next_step) and next_step or nil
end

--- Wraps a pcall or coroutine.resume-style result
--- Re-throws exit events; rethrows actual errors
function M.protect(ok, result, ...)
	if not ok and type(result) == "table" and result[EXIT_FLAG] then
		M.throw(result.exit_type)
	elseif not ok then
		error(result, 0)
	end

	return result, ...
end

function M.safe(ok, result, ...)
	if not ok and type(result) == "table" and result[EXIT_FLAG] then
		M.throw(result.exit_type)
	end

	return ok, result, ...
end

return M
