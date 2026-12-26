---@class SmartMotion.picker.telescope: SmartMotionPicker
local M = {}

function M.is_available()
	return (pcall(require, "telescope.pickers"))
end

M.is_enabled = M.is_available

--- The buffer as it is now, with the target in view. Telescope's own previewers read the file.
local function previewer()
	local namespace = vim.api.nvim_create_namespace("smart_motion_picker")

	return require("telescope.previewers").new_buffer_previewer({
		title = "Preview",
		define_preview = function(self, line)
			local entry, bufnr, winid = line.value, self.state.bufnr, self.state.winid
			vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.api.nvim_buf_get_lines(entry.bufnr, 0, -1, false))
			require("telescope.previewers.utils").highlighter(bufnr, vim.bo[entry.bufnr].filetype, {})
			vim.api.nvim_buf_clear_namespace(bufnr, namespace, 0, -1)
			vim.api.nvim_buf_set_extmark(bufnr, namespace, entry.lnum - 1, 0, { line_hl_group = "TelescopePreviewLine" })

			vim.schedule(function()
				if vim.api.nvim_win_is_valid(winid) and vim.api.nvim_win_get_buf(winid) == bufnr then
					vim.api.nvim_win_set_cursor(winid, { entry.lnum, entry.col })
					vim.api.nvim_win_call(winid, function()
						vim.cmd("normal! zz")
					end)
				end
			end)
		end,
	})
end

function M.open(entries, opts)
	local actions = require("telescope.actions")

	require("telescope.pickers")
		.new({}, {
			prompt_title = opts.title,
			finder = require("telescope.finders").new_table({
				results = entries,
				entry_maker = function(entry)
					return {
						value = entry,
						display = ("%s:%d  %s"):format(entry.name, entry.lnum, entry.text),
						ordinal = entry.text .. " " .. entry.name,
						filename = entry.path ~= "" and entry.path or nil,
						bufnr = entry.bufnr,
						lnum = entry.lnum,
						col = entry.col + 1,
					}
				end,
			}),
			sorter = require("telescope.config").values.generic_sorter({}),
			previewer = previewer(),
			attach_mappings = function(prompt_bufnr)
				actions.select_default:replace(function()
					local line = require("telescope.actions.state").get_selected_entry()
					actions.close(prompt_bufnr)
					opts.on_pick(line and line.value)
				end)
				return true
			end,
		})
		:find()
end

return M
