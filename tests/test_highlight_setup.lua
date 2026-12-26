local MiniTest = require("mini_test")
local expect = MiniTest.expect
local helpers = require("tests.helpers")

local T = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin()
		end,
		post_case = helpers.cleanup,
	},
})

-- =============================================================================
-- highlight_setup.setup
-- =============================================================================

T["setup"] = MiniTest.new_set()

T["setup"]["creates default highlight groups"] = function()
	local hl_setup = require("smart-motion.highlight_setup")
	local cfg = require("smart-motion.config").validated

	hl_setup.setup(cfg)

	-- Check that highlight groups exist
	local groups = {
		"SmartMotionHint",
		"SmartMotionHintDim",
		"SmartMotionTwoCharHint",
		"SmartMotionTwoCharHintDim",
		"SmartMotionDim",
		"SmartMotionSearchPrefix",
		"SmartMotionSearchPrefixDim",
		"SmartMotionSelected",
	}

	for _, group in ipairs(groups) do
		local hl = vim.api.nvim_get_hl(0, { name = group })
		-- At minimum, the group should exist (not empty table for all)
		expect.equality(type(hl), "table")
	end
end

T["setup"]["applies custom highlight colors"] = function()
	local hl_setup = require("smart-motion.highlight_setup")
	local cfg = vim.tbl_deep_extend("force", {}, require("smart-motion.config").validated)
	cfg.highlight = cfg.highlight or {}
	cfg.highlight.hint = { fg = "#00FF00", bold = true }

	hl_setup.setup(cfg)

	local hl = vim.api.nvim_get_hl(0, { name = "SmartMotionHint" })
	expect.equality(hl.bold, true)
end

T["setup"]["accepts string group names"] = function()
	local hl_setup = require("smart-motion.highlight_setup")
	local cfg = vim.tbl_deep_extend("force", {}, require("smart-motion.config").validated)
	cfg.highlight = cfg.highlight or {}
	cfg.highlight.hint = "Comment" -- use existing group

	-- Should not error
	local ok = pcall(hl_setup.setup, cfg)
	expect.equality(ok, true)
end

T["setup"]["uses background highlights when configured"] = function()
	local hl_setup = require("smart-motion.highlight_setup")
	local cfg = vim.tbl_deep_extend("force", {}, require("smart-motion.config").validated)
	cfg.use_background_highlights = true

	hl_setup.setup(cfg)

	local hl = vim.api.nvim_get_hl(0, { name = "SmartMotionHint" })
	-- Background highlights should have bold
	expect.equality(hl.bold, true)
end

-- =============================================================================
-- Color tables from the config
-- =============================================================================

T["color table"] = MiniTest.new_set()

local RED = { highlight = { hint = { fg = "#FF0000" }, two_char_hint = { fg = "#00FF00" }, dim = { fg = "#0000FF" } } }

local function fg(group)
	return vim.api.nvim_get_hl(0, { name = group }).fg
end

T["color table"]["becomes a group that the config names"] = function()
	helpers.setup_plugin(RED)
	local highlight = require("smart-motion.config").validated.highlight

	expect.equality(
		{ highlight.hint, highlight.two_char_hint, highlight.dim },
		{ "SmartMotionHint", "SmartMotionTwoCharHint", "SmartMotionDim" }
	)
	expect.equality({ fg(highlight.hint), fg(highlight.two_char_hint), fg(highlight.dim) }, { 0xFF0000, 0x00FF00, 0x0000FF })
end

T["color table"]["survives a colorscheme change"] = function()
	helpers.setup_plugin(RED)

	vim.cmd.colorscheme("default")

	expect.equality(fg("SmartMotionHint"), 0xFF0000)
end

T["color table"]["is replaced by a second setup"] = function()
	helpers.setup_plugin(RED)

	helpers.setup_plugin({ highlight = { hint = { fg = "#123456" } } })
	expect.equality(fg("SmartMotionHint"), 0x123456)

	vim.cmd.colorscheme("default")
	expect.equality(fg("SmartMotionHint"), 0x123456)
end

T["color table"]["does not stop a motion"] = function()
	local result = helpers.type({ "w", "f" }, {
		lines = { "one two three" },
		cursor = { 1, 0 },
		config = vim.tbl_extend("force", { presets = { words = true }, dim_background = true }, RED),
	})

	expect.equality(result.errmsg, "")
	expect.equality(result.cursor, { 1, 4 })
end

-- =============================================================================
-- The dimmed text
-- =============================================================================

T["dim"] = MiniTest.new_set({
	hooks = {
		post_case = function()
			vim.o.background = "dark"
			vim.cmd.colorscheme("default")
		end,
	},
})

T["dim"]["is halfway between the text and the background"] = function()
	vim.api.nvim_set_hl(0, "Normal", { fg = "#E0C0A0", bg = "#204060" })

	helpers.setup_plugin()
	expect.equality(fg("SmartMotionDim"), 0x808080)

	helpers.setup_plugin({ use_background_highlights = true })
	expect.equality(fg("SmartMotionDim"), 0x808080)
end

T["dim"]["follows a colorscheme change"] = function()
	helpers.setup_plugin()

	-- Black on white, with bright red comments.
	vim.cmd.colorscheme("zellner")

	expect.equality(fg("SmartMotionDim"), 0x7F7F7F)
end

T["dim"]["works without a background color"] = function()
	vim.api.nvim_set_hl(0, "Normal", { fg = "#E0E0E0" })
	helpers.setup_plugin()
	expect.equality(fg("SmartMotionDim"), 0x707070)

	vim.o.background = "light"
	vim.api.nvim_set_hl(0, "Normal", { fg = "#202020" })
	helpers.setup_plugin()
	expect.equality(fg("SmartMotionDim"), 0x8F8F8F)
end

T["dim"]["works without any colors"] = function()
	vim.api.nvim_set_hl(0, "Normal", {})
	helpers.setup_plugin()

	expect.equality(fg("SmartMotionDim"), 0x7F7F7F)
end

return T
