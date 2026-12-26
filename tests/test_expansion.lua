local helpers = require("tests.helpers")
local MiniTest = require("mini_test")
local T = MiniTest.new_set()

-- Setup
T["expansion"] = MiniTest.new_set({
	hooks = {
		pre_case = function()
			helpers.setup_plugin({
				presets = { words = true, delete = true, yank = true, change = true },
			})
		end,
	},
})

-- =============================================================================
-- Module loading
-- =============================================================================

T["expansion"]["module loads"] = function()
	local expansion = require("smart-motion.core.expansion")
	MiniTest.expect.equality(type(expansion.run), "function")
end

-- =============================================================================
-- Config
-- =============================================================================

T["expansion"]["config has expansion_keys defaults"] = function()
	local config = require("smart-motion.config")
	local cfg = config.validated
	MiniTest.expect.equality(type(cfg.expansion_keys), "table")
	MiniTest.expect.equality(cfg.expansion_keys["+"], "expand_forward")
	MiniTest.expect.equality(cfg.expansion_keys["-"], "expand_backward")
	MiniTest.expect.equality(cfg.expansion_keys["<BS>"], "shrink")
end

T["expansion"]["config validates expansion_keys"] = function()
	helpers.setup_plugin({
		expansion_keys = {
			["<M-n>"] = "expand_forward",
			["<M-p>"] = "expand_backward",
		},
	})
	local config = require("smart-motion.config")
	MiniTest.expect.equality(config.validated.expansion_keys["<M-n>"], "expand_forward")
	MiniTest.expect.equality(config.validated.expansion_keys["<M-p>"], "expand_backward")
end

T["expansion"]["config expansion_keys = false disables"] = function()
	helpers.setup_plugin({ expansion_keys = false })
	local config = require("smart-motion.config")
	MiniTest.expect.equality(config.validated.expansion_keys, false)
end

-- =============================================================================
-- Expansion enabled on operators
-- =============================================================================

T["expansion"]["d/y/c do NOT have expansion_enabled"] = function()
	local motions = require("smart-motion.motions")
	MiniTest.expect.equality(motions.get_by_key("d").metadata.motion_state.expansion_enabled, nil)
	MiniTest.expect.equality(motions.get_by_key("y").metadata.motion_state.expansion_enabled, nil)
	MiniTest.expect.equality(motions.get_by_key("c").metadata.motion_state.expansion_enabled, nil)
end

T["expansion"]["surround presets have expansion_enabled"] = function()
	helpers.setup_plugin({
		presets = { words = true, surround = true },
	})
	local motions = require("smart-motion.motions")
	local ys = motions.get_by_key("ys")
	MiniTest.expect.equality(ys.metadata.motion_state.expansion_enabled, true)
	local gza = motions.get_by_key("gza")
	MiniTest.expect.equality(gza.metadata.motion_state.expansion_enabled, true)
end

-- =============================================================================
-- Expansion logic (unit tests on internals)
-- =============================================================================

T["expansion"]["skips when expansion_enabled is false"] = function()
	local expansion = require("smart-motion.core.expansion")
	local motion_state = {
		expansion_enabled = false,
		selected_jump_target = { start_pos = { row = 0, col = 0 }, end_pos = { row = 0, col = 3 } },
	}
	-- Should return immediately without blocking
	expansion.run({}, {}, motion_state)
	-- Target should be unchanged
	MiniTest.expect.equality(motion_state.selected_jump_target.start_pos.col, 0)
end

T["expansion"]["skips when no selected target"] = function()
	local expansion = require("smart-motion.core.expansion")
	local motion_state = {
		expansion_enabled = true,
		selected_jump_target = nil,
	}
	expansion.run({}, {}, motion_state)
	MiniTest.expect.equality(motion_state.selected_jump_target, nil)
end

T["expansion"]["skips when fewer than 2 targets"] = function()
	local expansion = require("smart-motion.core.expansion")
	local target = { start_pos = { row = 0, col = 0 }, end_pos = { row = 0, col = 3 } }
	local motion_state = {
		expansion_enabled = true,
		selected_jump_target = target,
		jump_targets = { target },
	}
	expansion.run({}, {}, motion_state)
	MiniTest.expect.equality(motion_state.selected_jump_target, target)
end

T["expansion"]["skips when no expansion_keys in config"] = function()
	local expansion = require("smart-motion.core.expansion")
	local target = {
		start_pos = { row = 0, col = 0 },
		end_pos = { row = 0, col = 3 },
		metadata = {},
	}
	local motion_state = {
		expansion_enabled = true,
		selected_jump_target = target,
		jump_targets = { target, { start_pos = { row = 0, col = 4 }, end_pos = { row = 0, col = 7 } } },
	}
	expansion.run({}, { expansion_keys = nil }, motion_state)
	MiniTest.expect.equality(motion_state.selected_jump_target, target)
end

-- =============================================================================
-- resolve_range with is_expanded_range
-- =============================================================================

T["expansion"]["resolve_range uses full range when is_expanded_range"] = function()
	local utils = require("smart-motion.actions.utils")
	local ctx = { cursor_line = 0, cursor_col = 0 }
	local motion_state = {
		is_expanded_range = true,
		exclude_target = true, -- would normally change behavior
		selected_jump_target = {
			start_pos = { row = 2, col = 5 },
			end_pos = { row = 2, col = 20 },
		},
	}
	local sr, sc, er, ec = utils.resolve_range(ctx, motion_state)
	MiniTest.expect.equality(sr, 2)
	MiniTest.expect.equality(sc, 5)
	MiniTest.expect.equality(er, 2)
	MiniTest.expect.equality(ec, 20)
end

T["expansion"]["resolve_range normal behavior without is_expanded_range"] = function()
	local utils = require("smart-motion.actions.utils")
	local ctx = { cursor_line = 0, cursor_col = 0 }
	local motion_state = {
		selected_jump_target = {
			start_pos = { row = 2, col = 5 },
			end_pos = { row = 2, col = 20 },
		},
	}
	local sr, sc, er, ec = utils.resolve_range(ctx, motion_state)
	MiniTest.expect.equality(sr, 2)
	MiniTest.expect.equality(sc, 5)
	MiniTest.expect.equality(er, 2)
	MiniTest.expect.equality(ec, 20)
end

-- =============================================================================
-- Integration into exit flow
-- =============================================================================

T["expansion"]["exit.lua loads expansion module"] = function()
	local exit = require("smart-motion.core.engine.exit")
	MiniTest.expect.equality(type(exit.run), "function")
	-- Verify expansion module is loadable
	local expansion = require("smart-motion.core.expansion")
	MiniTest.expect.equality(type(expansion.run), "function")
end

T["expansion"]["config has multi_select expansion key"] = function()
	local config = require("smart-motion.config")
	local cfg = config.validated
	MiniTest.expect.equality(cfg.expansion_keys["*"], "multi_select")
end

T["expansion"]["ds does NOT have expansion_enabled"] = function()
	helpers.setup_plugin({
		presets = { words = true, surround = true },
	})
	local motions = require("smart-motion.motions")
	local ds = motions.get_by_key("ds")
	MiniTest.expect.equality(ds.metadata.motion_state.expansion_enabled, nil)
end

T["expansion"]["cs has expansion_enabled"] = function()
	helpers.setup_plugin({
		presets = { words = true, surround = true },
	})
	local motions = require("smart-motion.motions")
	local cs = motions.get_by_key("cs")
	MiniTest.expect.equality(cs.metadata.motion_state.expansion_enabled, true)
end

T["expansion"]["gzp does NOT have expansion_enabled"] = function()
	helpers.setup_plugin({
		presets = { words = true, surround = true },
	})
	local motions = require("smart-motion.motions")
	local gzp = motions.get_by_key("gzp")
	MiniTest.expect.equality(gzp.metadata.motion_state.expansion_enabled, nil)
end

-- =============================================================================
-- Typed with real keys
-- =============================================================================

local WORDS = "one two three four five six" -- labels: two=j four=k six=l one=f three=d five=s
local CALL = "local x = foo(bar, baz.qux)"
local IN_BAZ = 19

--- Each case: keys, line before, cursor column, lines after
local function check(cases, before, config)
	local results = helpers.type_all(vim.tbl_map(function(case)
		return {
			steps = type(case[1]) == "table" and case[1] or { case[1] },
			opts = {
				lines = { case[2] },
				cursor = { 1, case[3] },
				before = before,
				config = vim.tbl_extend("force", {
					auto_select_target = true,
					presets = {
						words = true, search = true, delete = true, change = true, yank = true,
						lines = true, surround = true, treesitter = true,
					},
				}, config or {}),
			},
		}
	end, cases))
	for i, case in ipairs(cases) do
		local wanted = type(case[4]) == "table" and case[4] or { case[4] }
		MiniTest.expect.equality(
			{ case[1], results[i].lines, results[i].mode, results[i].errmsg },
			{ case[1], wanted, "n", "" }
		)
	end
end

local LUA_BUFFER = "vim.bo.filetype = 'lua'; vim.treesitter.start()"

T["growing"] = MiniTest.new_set()

T["growing"]["v and a label stretches to that target"] = function()
	check({
		{ "ysiwjvk)", WORDS, 0, "one (two three four) five six" },
		{ "ysiwkvj)", WORDS, 0, "one (two three four) five six" },
		{ "gzajvl)", WORDS, 0, "one (two three four five six)" },
		{ { "ysiwj", "v", "<Esc>", ")" }, WORDS, 0, "one (two) three four five six" },
	})
end

T["growing"]["works from the cursor without a first label"] = function()
	check({
		{ "ysiwvk)", WORDS, 0, "(one two three four) five six" },
		{ "ysiw+)", WORDS, 4, "one (two three) four five six" },
		{ "ysiw-)", WORDS, 4, "(one two) three four five six" },
		{ "gza++)", WORDS, 0, "(one two three) four five six" },
		{ "ysw+)", WORDS, 5, "one t(wo three) four five six" },
	})
end

T["growing"]["; and , follow the syntax tree"] = function()
	check({
		{ "ysiw;)", CALL, IN_BAZ, "local x = foo(bar, (baz.qux))" },
		{ "ysiw;;]", CALL, IN_BAZ, "local x = foo[(bar, baz.qux)]" },
		{ "ysiw;;;)", CALL, IN_BAZ, "local x = (foo(bar, baz.qux))" },
		{ "ysiw;;;,,)", CALL, IN_BAZ, "local x = foo(bar, (baz.qux))" },
		{ "ysiw,)", CALL, IN_BAZ, "local x = foo(bar, (baz).qux)" },
	}, LUA_BUFFER)
end

T["growing"]["; does nothing without a parser"] = function()
	check({ { "ysiw;)", WORDS, 0, "(one) two three four five six" } })
end

T["growing"]["BS takes back any step"] = function()
	check({
		{ "ysiwj++<BS>)", WORDS, 0, "one (two three) four five six" },
		{ "ysiwjvl<BS>)", WORDS, 0, "one (two) three four five six" },
		{ "ysiw*jk<BS><CR>)", WORDS, 0, "one (two) three four five six" },
	})
end

T["several pieces"] = MiniTest.new_set()

T["several pieces"]["grow on their own"] = function()
	check({
		{ "ysiwj+*s+)", WORDS, 0, "one (two three) four (five six)" },
		{ "ysiw*j+l)", WORDS, 0, "one (two three) four five (six)" },
		{ "ysiw*jvkl<CR>)", WORDS, 0, "one (two three four) five (six)" },
		-- After dw and cw the labels are: three=j four=d six=s
		{ "dw*j+s<CR>", WORDS, 0, "one two  five " },
		{ { "cw*j+s<CR>", "x", "<Esc>" }, WORDS, 0, "one two x five x" },
		{ "cs(*jd<CR>]", "(a) (b) (c)", 0, "(a) [b] [c]" },
		{ "ds(*j+<CR>", "(a) (b) (c)", 0, "(a) b (c)" },
	})
end

T["several pieces"]["become one when they touch"] = function()
	check({ { "ysiw*kj++)", WORDS, 0, "one (two three four) five six" } })
end

T["several pieces"]["lose the one whose label is pressed again"] = function()
	check({
		{ "ysiw*jkj)", WORDS, 0, "one two three (four) five six" },
		{ "ysiw*lj+j)", WORDS, 0, "one two three four five (six)" },
	})
end

T["several pieces"]["can be picked without keys to grow"] = function()
	check({
		{ "dw*js<CR>", WORDS, 0, "one two  four five " },
		{ "ysiw*jl<CR>)", WORDS, 0, "one (two) three four five (six)" },
	}, nil, { expansion_keys = false })
end

T["several pieces"]["keep a label that can be read"] = function()
	-- one=jj two=jk three=kj
	local result = helpers.press("ysiw*jkkj<Esc>", {
		lines = { "one two three" },
		cursor = { 1, 0 },
		config = { keys = "jk", presets = { words = true, surround = true } },
		before = [[
			vim.o.termguicolors = true
			local input = require("smart-motion.core.input")
			local read = input.read
			input.read = function()
				vim.cmd.redraw()
				local seen = ""
				for _, col in ipairs({ 4, 5, 8, 9 }) do
					local cell = vim.api.nvim__inspect_cell(1, 0, col)
					local is_hidden = cell[2].foreground and cell[2].foreground == cell[2].background
					seen = seen .. (is_hidden and "?" or cell[1])
				end
				vim.fn.setreg('"', seen)
				return read()
			end
		]],
	})
	MiniTest.expect.equality(result.register, "jkkj")
end

T["gs"] = MiniTest.new_set()

T["gs"]["selects from one word to another"] = function()
	check({
		{ "gsjkd", WORDS, 0, "one  five six" },
		{ "gsjkS)", WORDS, 0, "one (two three four) five six" },
		{ { "gsjk", "<Esc>" }, WORDS, 0, WORDS },
		-- Any other key goes on in visual mode
		{ "gsjkU", WORDS, 0, "one TWO THREE FOUR five six" },
		{ "gsjk$d", WORDS, 0, "one " },
	})
end

T["gs"]["takes one word with Enter"] = function()
	check({
		{ "gsj<CR>S)", WORDS, 0, "one (two) three four five six" },
		{ "gs<CR><CR>S)", WORDS, 4, "one (two) three four five six" },
	})
end

T["gs"]["grows"] = function()
	check({
		{ "gsj+S)", WORDS, 0, "one (two three) four five six" },
		{ "gs+d", WORDS, 4, "one  four five six" },
	})
	check({ { "gs;;d", CALL, IN_BAZ, "local x = foo" } }, LUA_BUFFER)
end

T["gs"]["gives several pieces to one action"] = function()
	check({
		{ "gsj+*lS)", WORDS, 0, "one (two three) four five (six)" },
		{ "gs*jl<CR>S)", WORDS, 0, "one (two) three four five (six)" },
		{ "gs*jl<CR>d", WORDS, 0, "one  three four five " },
		{ { "gs*jl<CR>c", "x", "<Esc>" }, WORDS, 0, "one x three four five x" },
		{ { "gs*jl<CR>y", "$p" }, WORDS, 0, { "one two three four five sixtwo", "six" } },
		{ { "gs*jl<CR>", "<Esc>" }, WORDS, 0, WORDS },
	})
end

T["gS"] = MiniTest.new_set()

T["gS"]["starts with the syntax at the cursor"] = function()
	check({
		{ "gS;d", CALL, IN_BAZ, "local x = foo(bar, )" },
		{ "gS;;,S]", CALL, IN_BAZ, "local x = foo(bar, [baz.qux])" },
		{ "gS<CR>S)", CALL, IN_BAZ, "local x = foo(bar, (baz).qux)" },
		{ "viw<Esc>gS;<CR>d", CALL, IN_BAZ, "local x = foo(bar, )" },
		{ { "gS;", "<Esc>" }, CALL, IN_BAZ, CALL },
	}, LUA_BUFFER)
end

return T
