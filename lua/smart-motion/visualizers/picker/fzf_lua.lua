---@class SmartMotion.picker.fzf_lua: SmartMotionPicker
local M = {}

function M.is_available()
	return (pcall(require, "fzf-lua"))
end

M.is_enabled = M.is_available

function M.open(entries, opts)
	-- fzf only gives the line back, so each starts with the number of its entry, which is not shown
	local function entry_of(line)
		return entries[tonumber((line or ""):match("^%d+"))]
	end

	local Previewer = require("fzf-lua.previewer.builtin").buffer_or_file:extend()

	function Previewer:new(o, previewer_opts, fzf_win)
		Previewer.super.new(self, o, previewer_opts, fzf_win)
		setmetatable(self, Previewer)
		return self
	end

	function Previewer:parse_entry(line)
		local entry = entry_of(line)
		if not entry then
			return {}
		end
		return { bufnr = entry.bufnr, path = entry.path, line = entry.lnum, col = entry.col + 1 }
	end

	local lines = {}
	for i, entry in ipairs(entries) do
		lines[i] = ("%d\t%s:%d  %s"):format(i, entry.name, entry.lnum, (entry.text:gsub("\t", " ")))
	end

	require("fzf-lua").fzf_exec(lines, {
		prompt = "> ",
		winopts = { title = (" %s "):format(opts.title) },
		fzf_opts = { ["--delimiter"] = "\t", ["--with-nth"] = "2..", ["--no-multi"] = true },
		previewer = Previewer,
		actions = {
			["default"] = function(selected)
				opts.on_pick(entry_of(selected and selected[1]))
			end,
		},
	})
end

return M
