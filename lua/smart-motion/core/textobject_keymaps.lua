local input = require("smart-motion.core.input")
local key_help = require("smart-motion.core.key_help")

local M = {}

local registered = false

--- What the i or a keymap found, for run()
---@type { textobject: SmartMotionTextobjectEntry, textobject_key: string }?
local pending = nil

--- Runs the textobject the keymap found.
function M.run()
	local found = pending
	pending = nil

	if found then
		local count = vim.v.count > 0 and vim.v.count or nil
		require("smart-motion.core.engine").run_textobject(found.textobject, found.textobject_key, count)
	end
end

---@param name string A function of this module
---@return string
local function command(name)
	local keys = "<Cmd>lua require('smart-motion.core.textobject_keymaps')." .. name .. "()<CR>"
	return vim.api.nvim_replace_termcodes(keys, true, false, true)
end
local RUN = command("run")
local HELP = command("help")

---@param prefix "i"|"a"
---@return "inside"|"around"
local function case_of(prefix)
	return prefix == "i" and "inside" or "around"
end

--- The keys to run instead: ours for a textobject that SmartMotion has, and otherwise the same
--- two keys, which are then Vim's own textobject.
---@param prefix "i"|"a"
---@param key string
---@return string
local function resolve(prefix, key)
	local textobject_key = case_of(prefix)
	local textobject = require("smart-motion.motions").get_textobject(key, textobject_key)
	if not textobject then
		return prefix .. key
	end

	pending = { textobject = textobject, textobject_key = textobject_key }
	return RUN
end

--- What was typed before i or a. Vim forgets it when help() starts.
---@return string
local function typed_before()
	local mode = vim.fn.mode(1)
	local count = vim.v.count > 0 and tostring(vim.v.count) or ""
	if mode:sub(1, 2) ~= "no" then
		return count
	end
	-- After the operator there can be a v, V or Ctrl-V
	return '"' .. vim.v.register .. vim.v.operator .. mode:sub(3) .. count
end

---@type { prefix: "i"|"a", before: string }?
local waiting = nil

--- Lists the textobjects, and then types all the keys again with the one the user picks.
function M.help()
	local typed = waiting
	waiting = nil
	if not typed then
		return
	end

	local case = case_of(typed.prefix)
	local key = key_help.show_and_read(case, key_help.textobjects(case))
	if key and key ~= input.ESC then
		vim.api.nvim_feedkeys(typed.before .. resolve(typed.prefix, key), "in", false)
	end
end

--- Reads the key after i or a, and returns the keys to run.
---@param prefix "i"|"a"
---@return string
local function on_prefix(prefix)
	local key, is_late = key_help.read_in_time()
	if is_late then
		-- Vim does not allow a window here. An operator has to end before help() can open one.
		waiting = { prefix = prefix, before = typed_before() }
		return (vim.fn.mode(1):sub(1, 2) == "no" and input.ESC or "") .. HELP
	end
	return key and resolve(prefix, key) or input.ESC
end

--- Register i and a keymaps in visual and operator-pending modes.
---
--- Only registers once — safe to call multiple times.
function M.setup()
	if registered then
		return
	end
	registered = true

	for prefix, name in pairs({ i = "inside", a = "around" }) do
		vim.keymap.set({ "x", "o" }, prefix, function()
			return on_prefix(prefix)
		end, {
			desc = "Smart-motion " .. name .. " text object",
			expr = true,
			replace_keycodes = false,
			silent = true,
		})
	end
end

return M
