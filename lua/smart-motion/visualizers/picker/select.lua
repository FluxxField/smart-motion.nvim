--- Neovim's own list. Plugins like mini.pick and telescope-ui-select can take it over.
---@class SmartMotion.picker.select: SmartMotionPicker
local M = {}

function M.is_available()
	return true
end

M.is_enabled = M.is_available

function M.open(entries, opts)
	vim.ui.select(entries, {
		prompt = opts.title,
		kind = "smart_motion",
		format_item = function(entry)
			return ("%s:%d  %s"):format(entry.name, entry.lnum, entry.text)
		end,
	}, opts.on_pick)
end

return M
