-- Manual testing file for multi-select (count-based & expansion-based)
-- Open this file in Neovim with smart-motion loaded:
--   require("smart-motion").setup({
--     multi_select = { enabled = true },
--     presets = { words = true, lines = true, delete = true, yank = true, change = true, surround = true },
--   })

-- =============================================================================
-- 1. COUNT-BASED MULTI-SELECT: DELETE
--    [count]dw → show all word hints, pick exactly [count] words, delete all
-- =============================================================================

-- Test: 3dw → pick 3 words → all 3 deleted in single undo
-- Test: 2dw → pick 2 words → auto-confirms when budget reached (no Enter needed)
-- Test: u after multi-delete → all 3 words restored at once
local del_alpha beta gamma delta epsilon
local del_one two three four five six seven

-- Test: 2dj → pick 2 lines → both lines deleted
-- Test: 2dk → pick 2 lines above → both deleted
local del_line_aaa = "first"
local del_line_bbb = "second"
local del_line_ccc = "third"
local del_line_ddd = "fourth"
local del_line_eee = "fifth"

-- =============================================================================
-- 2. COUNT-BASED MULTI-SELECT: YANK
--    [count]yw → pick targets, yank all joined by newline
-- =============================================================================

-- Test: 3yw → pick 3 words → all 3 yanked, check register with :reg "
-- Test: Verify register contains "word1\nword2\nword3" (forward doc order)
local yank_aaa bbb ccc ddd eee

-- =============================================================================
-- 3. COUNT-BASED MULTI-SELECT: CHANGE
--    [count]cw → pick targets, delete all, enter insert at first
-- =============================================================================

-- Test: 3cw → pick 3 words → all deleted, cursor at first in insert mode
-- Test: u → all 3 restored
local chg_aaa bbb ccc ddd eee

-- =============================================================================
-- 4. SELECTION INTERACTION
-- =============================================================================

-- Test: Backspace during selection → undoes the last pick (counter decrements)
-- Test: Deselect toggle → pick a target, press same hint again → deselects it
-- Test: Enter to early-confirm → 3dw, pick only 1, press Enter → only 1 deleted
-- Test: ESC cancels → no changes made
-- Test: Counter display → shows "2/3 selected" with budget
local int_aaa bbb ccc ddd eee fff ggg hhh

-- =============================================================================
-- 5. CONFIG: DISABLED (default)
-- =============================================================================

-- Test: With multi_select = { enabled = false } (default):
--   3dw → behaves as count_select (jumps to 3rd target, deletes it) NOT multi-select
-- Test: With multi_select = { enabled = true }:
--   3dw → enters multi-select mode
local cfg_aaa bbb ccc ddd eee

-- =============================================================================
-- 6. CONFIG: UNLIMITED ON ZERO
-- =============================================================================

-- Test: With multi_select = { enabled = true, unlimited_on_zero = true }:
--   dw (no count) → enters unlimited multi-select (no budget)
--   Counter shows "2 selected" (no denominator)
--   Only Enter or ESC exits (no auto-confirm)
-- Test: With unlimited_on_zero = false (default):
--   dw (no count) → normal single-target behavior
local unlim_aaa bbb ccc ddd eee fff

-- =============================================================================
-- 7. PER-MOTION OVERRIDE
-- =============================================================================

-- Test: Set per-motion multi_select override in preset config:
--   presets = { words = { w = { metadata = { motion_state = { multi_select = { enabled = false } } } } } }
--   3dw → enters multi-select (global enabled)
--   3w → does NOT enter multi-select (per-motion disabled) → falls through to count_select
local override_aaa bbb ccc ddd eee

-- =============================================================================
-- 8. EXPANSION-BASED MULTI-SELECT: SURROUND ADD (ys, gza)
--    After picking target, press * during expansion to pick more discrete targets
-- =============================================================================

-- Test: ysaw → pick word1 → * → labels reappear (word1 pre-selected/highlighted)
--       → pick word3 → pick word4 → type ( → all 3 wrapped: (word1) (word3) (word4)
-- Test: gza → pick target → * → pick 2 more → type [ → all wrapped with []
-- Test: Single-target unaffected → ysaw → pick → type ( (never press *) → only 1 wrapped
local sa_word1 = alpha
local sa_word2 = beta
local sa_word3 = gamma
local sa_word4 = delta
local sa_word5 = epsilon

-- =============================================================================
-- 9. EXPANSION-BASED MULTI-SELECT: SURROUND DELETE (ds)
--    ds now has expansion_enabled, so * works during expansion phase
-- =============================================================================

-- Test: ds( → pick first pair → * → labels reappear → pick second pair → Enter
--       → both pairs' delimiters deleted
-- Test: u → both restored
local sd_one = (delete_this_pair)
local sd_two = (and_this_pair)
local sd_three = (maybe_this_too)

-- =============================================================================
-- 10. EXPANSION-BASED MULTI-SELECT: SURROUND CHANGE (cs)
--     Prompt for replacement once, apply to all selected pairs
-- =============================================================================

-- Test: cs( → pick pair → * → pick another → type [ → both changed from () to []
-- Test: u → both restored to ()
local sc_one = (change_pair_one)
local sc_two = (change_pair_two)
local sc_three = [change_pair_three]

-- =============================================================================
-- 11. EXPANSION-BASED MULTI-SELECT: SURROUND PASTE (gzp)
--     Requires a stored pair (yank one first with ds or ysi( etc.)
-- =============================================================================

-- Test: First yank a pair: ds( on sd_one above (stores "()" in register)
--       Then: gzp → pick target → * → pick 2 more → Enter → all paste-wrapped
local sp_aaa = wrap_me
local sp_bbb = wrap_me_too
local sp_ccc = and_me

-- =============================================================================
-- 12. EXPANSION +/- BEFORE * (pre-selected range carries over)
-- =============================================================================

-- Test: ysaw → pick "bravo" → + → + → * → (3 targets pre-selected: bravo charlie delta)
--       → pick "foxtrot" → type ( → all 4 wrapped
-- Test: ysaw → pick "charlie" → - → + → * → (3 targets: bravo charlie delta)
--       → pick "alpha" → type ( → all 4 wrapped
local exp_alpha = "target"
local exp_bravo = "target"
local exp_charlie = "target"
local exp_delta = "target"
local exp_echo = "target"
local exp_foxtrot = "target"

-- =============================================================================
-- 13. MULTI-SELECT INTERACTION DURING EXPANSION
-- =============================================================================

-- Test: Backspace during expansion multi-select → undoes last pick
-- Test: Deselect toggle → pick target, press same hint → deselects
-- Test: ESC during multi-select → cancels entire operation (no changes)
-- Test: Pre-selected targets show as highlighted when entering multi-select
-- Test: Counter works: shows "3 selected" after picking 3
local ei_aaa = "one"
local ei_bbb = "two"
local ei_ccc = "three"
local ei_ddd = "four"
local ei_eee = "five"

-- =============================================================================
-- 14. UNDO: ALL MULTI-EDITS IN SINGLE UNDO BLOCK
-- =============================================================================

-- Test: 3dw → delete 3 words → u → all 3 restored (single undo step)
-- Test: ysaw * multi-select 3 targets → type ( → u → all 3 wraps removed
-- Test: ds( * multi-select 2 pairs → Enter → u → both pairs restored
-- Test: cs( * multi-select 2 pairs → type [ → u → both back to ()
local undo_aaa bbb ccc ddd eee
local undo_p1 = (pair_one)
local undo_p2 = (pair_two)
local undo_p3 = (pair_three)

-- =============================================================================
-- 15. NO REGRESSION: EXISTING BEHAVIOR
-- =============================================================================

-- Test: With multi_select disabled (default), all existing motions work as before:
--   dw → single target delete
--   yw → single target yank
--   cw → single target change
--   ysaw( → single target surround add
--   ds( → single target surround delete
--   cs([ → single target surround change
--   Expansion +/- → contiguous range expansion (no multi-select)
--   gza → standalone surround add
--   gzp → surround paste
local noreg_aaa = "no"
local noreg_bbb = "regression"
local noreg_paren = (here)
