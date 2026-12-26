---@class SmartMotion.picker.snacks: SmartMotionPicker
local M = {}

function M.is_available()
	return (pcall(require, "snacks"))
end

--- Many people have snacks for other things than its picker
function M.is_enabled()
	return M.is_available() and (require("snacks").config.picker or {}).enabled == true
end

function M.open(entries, opts)
	require("snacks").picker.pick({
		title = opts.title,
		items = vim.tbl_map(function(entry)
			return {
				entry = entry,
				text = entry.text .. " " .. entry.name,
				buf = entry.bufnr,
				file = entry.path ~= "" and entry.path or nil,
				pos = { entry.lnum, entry.col },
				end_pos = { entry.end_lnum, entry.end_col },
			}
		end, entries),
		preview = "file",
		format = function(item)
			local entry = item.entry
			return {
				{ entry.name, "SnacksPickerFile" },
				{ (":%d  "):format(entry.lnum), "SnacksPickerRow" },
				{ entry.text },
			}
		end,
		confirm = function(picker, item)
			picker:close()
			opts.on_pick(item and item.entry)
		end,
	})
end

return M
