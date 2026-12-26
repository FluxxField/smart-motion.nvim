--- The searchable list of every key, for `g/` and `:SmartMotionKeys`.
--- It reads the keymaps and the registry, so it always shows what is really turned on.
local expansion = require("smart-motion.core.expansion")
local key_help = require("smart-motion.core.key_help")

local M = {}

---@class SmartMotionKeyListItem: SmartMotionKeyHelpItem
---@field where string When the key works
---@field first_key? string The first of a series, like the g1 of g1 ... g9
---@field run? string What to type to use it right away

local MODES = {
	{ mode = "n", where = "normal" },
	{ mode = "x", where = "visual" },
	{ mode = "o", where = "after an operator" },
}

local ROOT = debug.getinfo(1, "S").source:match("^@(.*)actions[/\\]key_list%.lua$")

--- Whether a keymap was made by this plugin. The text objects behind i and a have their own lines.
---@param map vim.api.keyset.get_keymap
---@return boolean
local function is_ours(map)
	local source = map.callback and debug.getinfo(map.callback, "S").source or ""
	return vim.startswith(source, "@" .. ROOT) and not source:find("textobject_keymaps", 1, true)
end

---@return SmartMotionKeyListItem[]
local function mapped_keys()
	local items, by_line = {}, {}
	for _, entry in ipairs(MODES) do
		for _, map in ipairs(vim.api.nvim_get_keymap(entry.mode)) do
			if is_ours(map) then
				local label = map.desc or ""
				local line = map.lhs .. "\n" .. label
				local item = by_line[line]
				if item then
					item.where = item.where .. ", " .. entry.where
				else
					item = { key = map.lhs, label = label, where = entry.where }
					item.run = entry.mode == "n" and map.lhs or nil
					by_line[line] = item
					table.insert(items, item)
				end
			end
		end
	end
	return items
end

--- Make one line of keys that only differ in the last character, like g1 to g9.
---@param items SmartMotionKeyListItem[] Sorted
---@return SmartMotionKeyListItem[]
local function join_series(items)
	local result, series = {}, {}
	for _, item in ipairs(items) do
		local last = item.key:sub(-1)
		local name = item.label:match("^(.* )" .. vim.pesc(last) .. "$")
		local id = name and (name .. item.key:sub(1, -2))
		if id and series[id] then
			local first = series[id]
			first.key = first.first_key .. " ... " .. item.key
			first.label = name .. first.first_key:sub(-1) .. "-" .. last
			first.run = nil
		else
			if id then
				item.first_key = item.key
				series[id] = item
			end
			table.insert(result, item)
		end
	end
	return result
end

---@param case "inside"|"around"|"surround"
---@param prefix string
---@param name string
---@param where string
---@param run_prefix string
---@return SmartMotionKeyListItem[]
local function textobjects(case, prefix, name, where, run_prefix)
	return vim.tbl_map(function(item)
		return {
			key = (item.key:gsub("%S+", function(key)
				return prefix .. key
			end)),
			label = name .. " " .. item.label,
			where = where,
			run = run_prefix .. prefix .. item.key:match("^%S+"),
		}
	end, key_help.merge_equal(key_help.textobjects(case)))
end

---@return SmartMotionKeyListItem[]
local function all()
	local mapped = mapped_keys()
	key_help.sort(mapped)
	local items = join_series(mapped)

	for _, item in ipairs(mapped) do
		local motion = item.run and require("smart-motion.motions").by_key[item.key]
		local options = motion and motion.metadata.label == item.label and motion.options or {}
		if options.line_key then
			local keys = item.key .. options.line_key
			table.insert(items, { key = keys, label = item.label .. ": the line", where = "normal", run = keys })
		end
		if options.textobject_key then
			vim.list_extend(items, textobjects(options.textobject_key, item.key, item.label .. ":", "normal", ""))
		end
	end

	if vim.fn.maparg("i", "x", false, true).desc == "Smart-motion inside text object" then
		local where = "after an operator or v"
		vim.list_extend(items, textobjects("inside", "i", "inside", where, "v"))
		vim.list_extend(items, textobjects("around", "a", "around", where, "v"))
	end

	for _, item in ipairs(expansion.all_keys(require("smart-motion.config").validated)) do
		table.insert(items, { key = item.key, label = item.label, where = "after picking a target" })
	end
	return items
end

---@param item SmartMotionKeyListItem
local function use(item)
	if item.run then
		vim.api.nvim_feedkeys(vim.keycode(item.run), "mt", false)
	else
		vim.notify(("SmartMotion: you can only use %s %s"):format(item.key, (item.where:gsub("^visual", "in visual mode"))))
	end
end

--- Show the list, and use the key the user picks.
---@param search? string Only the lines that have all of these words
function M.run(search)
	local words = vim.split((search or ""):lower(), "%s+", { trimempty = true })
	local items = vim.tbl_filter(function(item)
		local line = (item.key .. " " .. item.label .. " " .. item.where):lower()
		return vim.iter(words):all(function(word)
			return line:find(word, 1, true) ~= nil
		end)
	end, all())
	if #items == 0 then
		return vim.notify(("SmartMotion: no key found for '%s'"):format(search or ""))
	end

	local key_width, label_width = 0, 0
	for _, item in ipairs(items) do
		key_width = math.max(key_width, vim.api.nvim_strwidth(item.key))
		label_width = math.max(label_width, vim.api.nvim_strwidth(item.label))
	end

	vim.ui.select(items, {
		prompt = "SmartMotion keys",
		kind = "smart_motion_keys",
		format_item = function(item)
			local key = item.key .. (" "):rep(key_width - vim.api.nvim_strwidth(item.key))
			local label = item.label .. (" "):rep(label_width - vim.api.nvim_strwidth(item.label))
			return key .. "  " .. label .. "  " .. item.where
		end,
	}, function(item)
		if item then
			use(item)
		end
	end)
end

return M
