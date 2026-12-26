---@meta

-- The types of SmartMotion, for lua_ls. Nothing requires this file.
--
-- lua_ls reads one line per `---@` tag and does not know generic classes, so every `fun(...)` is on one
-- line and every kind of module has a class of its own.

-- =============================================================================
-- setup()
-- =============================================================================

--- What `require("smart-motion").setup()` and the `opts` of a plugin manager take. Everything has a default.
---@class SmartMotionConfig
---@field keys? string The characters used for labels, the best ones first
---@field presets? SmartMotionPresets Which keys SmartMotion maps
---@field highlight? SmartMotionHighlights
---@field use_background_highlights? boolean Show labels as colored boxes instead of colored letters
---@field dim_background? boolean Gray out the text while labels show
---@field auto_select_target? boolean Jump right away, without a label, when there is only one target
---@field native_search? boolean Show labels on the matches of `/` and `?`
---@field count_behavior? "target" | "native" What 3w does: jump to the third target, or leave it to Vim
---@field flow_state_timeout_ms? number How fast the next motion must follow to jump without labels
---@field open_folds_on_jump? boolean
---@field save_to_jumplist? boolean
---@field history_max_size? integer
---@field history_max_age_days? number
---@field max_pins? integer
---@field search_timeout_ms? number How long a search like `f` or `s` waits after a character before labels show
---@field search_idle_timeout_ms? number How long a search waits for its first character
---@field key_help_delay_ms? number | false How long to wait before the list of keys shows. False: never
---@field yank_highlight_duration? number
---@field selection_keys? false | table<string, SmartMotionSelectionHandlerName> What other keys do while labels show
---@field expansion_keys? false | table<string, SmartMotionExpansionAction> What keys do after a selection that can grow
---@field surround_pad? "opening" | "closing" | false Which of ( and ) puts spaces inside
---@field picker? "auto" | "snacks" | "telescope" | "fzf-lua" | "select" What the picker visualizer opens
---@field multi_select? SmartMotionMultiSelect

---@class SmartMotionMultiSelect
---@field enabled? boolean A count picks that many labels
---@field unlimited_on_zero? boolean Without a count, pick labels until <CR>

--- A highlight group, or the colors for a new one.
---@class SmartMotionHighlights
---@field hint? string | vim.api.keyset.highlight
---@field hint_dim? string | vim.api.keyset.highlight
---@field two_char_hint? string | vim.api.keyset.highlight
---@field two_char_hint_dim? string | vim.api.keyset.highlight
---@field dim? string | vim.api.keyset.highlight
---@field search_prefix? string | vim.api.keyset.highlight
---@field search_prefix_dim? string | vim.api.keyset.highlight

--- The settings after setup(), which is what modules get as `cfg`: complete, and `keys` is a list.
---@class SmartMotionValidConfig
---@field keys string[]
---@field presets SmartMotionPresets
---@field highlight table<string, string | vim.api.keyset.highlight>
---@field use_background_highlights boolean
---@field dim_background boolean
---@field auto_select_target boolean
---@field native_search boolean
---@field count_behavior "target" | "native"
---@field flow_state_timeout_ms number
---@field open_folds_on_jump boolean
---@field save_to_jumplist boolean
---@field history_max_size integer
---@field history_max_age_days number
---@field max_pins integer
---@field search_timeout_ms number
---@field search_idle_timeout_ms number
---@field key_help_delay_ms number | false
---@field yank_highlight_duration number
---@field selection_keys false | table<string, SmartMotionSelectionHandlerName>
---@field expansion_keys false | table<string, SmartMotionExpansionAction>
---@field surround_pad "opening" | "closing" | false
---@field picker "auto" | "snacks" | "telescope" | "fzf-lua" | "select"
---@field multi_select SmartMotionMultiSelect

---@alias SmartMotionExpansionAction "expand_forward" | "expand_backward" | "expand_to_label" | "expand_to_node" | "shrink_to_node" | "shrink" | "multi_select"

-- =============================================================================
-- Presets
-- =============================================================================

--- What changes about one key of a preset: written like a motion, with only the parts that differ.
---@class SmartMotionPresetChange: SmartMotionMotionEntry
---@field keys? string Use only these characters for its labels
---@field exclude_keys? string Never use these characters for its labels

--- `true` for all keys of a preset, a list of the keys to leave out, or a table by key: `{ w = false }`
--- leaves one out and `{ w = { ... } }` changes one.
---@class SmartMotionPresets
---@field words? boolean | SmartMotionPresetKey.Words[] | table<SmartMotionPresetKey.Words, false | SmartMotionPresetChange>
---@field lines? boolean | SmartMotionPresetKey.Lines[] | table<SmartMotionPresetKey.Lines, false | SmartMotionPresetChange>
---@field search? boolean | SmartMotionPresetKey.Search[] | table<SmartMotionPresetKey.Search, false | SmartMotionPresetChange>
---@field delete? boolean | SmartMotionPresetKey.Delete[] | table<SmartMotionPresetKey.Delete, false | SmartMotionPresetChange>
---@field yank? boolean | SmartMotionPresetKey.Yank[] | table<SmartMotionPresetKey.Yank, false | SmartMotionPresetChange>
---@field change? boolean | SmartMotionPresetKey.Change[] | table<SmartMotionPresetKey.Change, false | SmartMotionPresetChange>
---@field paste? boolean | SmartMotionPresetKey.Paste[] | table<SmartMotionPresetKey.Paste, false | SmartMotionPresetChange>
---@field surround? boolean | SmartMotionPresetKey.Surround[] | table<SmartMotionPresetKey.Surround, false | SmartMotionPresetChange>
---@field objects? boolean | SmartMotionPresetKey.Objects[] | table<SmartMotionPresetKey.Objects, false | SmartMotionPresetChange>
---@field subwords? boolean | SmartMotionPresetKey.Subwords[] | table<SmartMotionPresetKey.Subwords, false | SmartMotionPresetChange>
---@field treesitter? boolean | SmartMotionPresetKey.Treesitter[] | table<SmartMotionPresetKey.Treesitter, false | SmartMotionPresetChange>
---@field diagnostics? boolean | SmartMotionPresetKey.Diagnostics[] | table<SmartMotionPresetKey.Diagnostics, false | SmartMotionPresetChange>
---@field git? boolean | SmartMotionPresetKey.Git[] | table<SmartMotionPresetKey.Git, false | SmartMotionPresetChange>
---@field quickfix? boolean | SmartMotionPresetKey.Quickfix[] | table<SmartMotionPresetKey.Quickfix, false | SmartMotionPresetChange>
---@field marks? boolean | SmartMotionPresetKey.Marks[] | table<SmartMotionPresetKey.Marks, false | SmartMotionPresetChange>
---@field misc? boolean | SmartMotionPresetKey.Misc[] | table<SmartMotionPresetKey.Misc, false | SmartMotionPresetChange>

---@alias SmartMotionPresetKey.Words "w" | "b" | "e" | "ge"
---@alias SmartMotionPresetKey.Lines "j" | "k"
---@alias SmartMotionPresetKey.Search "s" | "S" | "f" | "F" | "t" | "T" | ";" | "," | "gs"
---@alias SmartMotionPresetKey.Delete "d" | "rdw" | "rdl"
---@alias SmartMotionPresetKey.Yank "y" | "ryw" | "ryl"
---@alias SmartMotionPresetKey.Change "c"
---@alias SmartMotionPresetKey.Paste "p" | "P"
---@alias SmartMotionPresetKey.Surround "ds" | "cs" | "ys" | "gza" | "gzp" | "S" | "(" | ")" | "[" | "]" | "{" | "}" | "<" | ">" | '"' | "'" | "`" | "b" | "B" | "f" | "q" | "t"
---@alias SmartMotionPresetKey.Objects "i" | "d" | "u" | "k" | "v" | "g"
---@alias SmartMotionPresetKey.Subwords "]w" | "[w" | "S"
---@alias SmartMotionPresetKey.Treesitter "]]" | "[[" | "]c" | "[c" | "]b" | "[b" | "fn" | "saa" | "gS" | "R" | "a" | "c" | "f"
---@alias SmartMotionPresetKey.Diagnostics "]d" | "[d" | "]e" | "[e"
---@alias SmartMotionPresetKey.Git "]g" | "[g"
---@alias SmartMotionPresetKey.Quickfix "]q" | "[q" | "]l" | "[l"
---@alias SmartMotionPresetKey.Marks "g'" | "gm"
---@alias SmartMotionPresetKey.Misc "g." | "g/" | "gp" | "gP" | "gmd" | "gmy" | "gQf" | "gQd" | "gQe" | "gQg" | "gTf" | "gTd" | "gTe" | "gTg" | string

-- =============================================================================
-- The parts of a motion
-- =============================================================================

---@alias SmartMotionCollectorName "lines" | "treesitter" | "patterns" | "pairs" | "tags" | "function_calls" | "indents" | "key_values" | "buffer" | "diagnostics" | "git_hunks" | "quickfix" | "marks" | "history" | string
---@alias SmartMotionExtractorName "words" | "lines" | "pass_through" | "live_search" | "fuzzy_search" | "text_search_1_char" | "text_search_1_char_until" | "text_search_2_char" | "text_search_2_char_until" | "repeat_char" | "pairs" | "pairs_inside" | "pairs_around" | "pairs_surround" | string
---@alias SmartMotionModifierName "default" | "weight_distance" | string
---@alias SmartMotionFilterName "default" | "filter_visible" | "filter_words_after_cursor" | "filter_words_before_cursor" | "filter_words_around_cursor" | "filter_words_in_direction" | "filter_words_on_cursor_line_after_cursor" | "filter_words_on_cursor_line_before_cursor" | "filter_lines_after_cursor" | "filter_lines_before_cursor" | "filter_lines_around_cursor" | "filter_cursor_line_only" | "first_target" | string
---@alias SmartMotionVisualizerName "hint_start" | "hint_end" | "hint_before" | "picker" | "quickfix" | "telescope" | "pass_through" | string
---@alias SmartMotionActionName "jump" | "jump_centered" | "center" | "delete" | "delete_jump" | "delete_line" | "yank" | "yank_jump" | "yank_line" | "yank_until" | "change" | "change_jump" | "change_line" | "change_until" | "paste" | "paste_jump" | "paste_line" | "remote_delete" | "remote_delete_line" | "restore" | "run_motion" | "surround" | "surround_add" | "surround_paste" | "textobject_select" | string
---@alias SmartMotionSelectionHandlerName "select_by_label" | "select_first" | "select_last" | "select_nth" | "select_enclosing" | "multi_select" | "toggle_direction" | "toggle_hint_position" | "toggle_multi_window" | "expand_search_scope" | string
---@alias SmartMotionRangeName "target" | "through_target" | "until_target" | "until_word" | "lines_to_target" | string

---@class SmartMotionParts
---@field collector? SmartMotionCollectorName Where to look
---@field extractor? SmartMotionExtractorName What to find there
---@field modifier? SmartMotionModifierName What to add to every target
---@field filter? SmartMotionFilterName Which targets to keep
---@field visualizer? SmartMotionVisualizerName How to show them
---@field selection? SmartMotionSelectionHandlerName Which target, "select_by_label" by default
---@field range? SmartMotionRangeName How much an operator covers, "target" by default
---@field action? SmartMotionActionName What to do with the target
---@field options? SmartMotionOptions The settings of its parts

--- The rules of a motion. Its parts read them from the motion state. A module of your own can have
--- others, under any name.
---@class SmartMotionOptions
---@field direction? SmartMotionDirection
---@field scope? "visible" | "cursor_line" | "max_lines" How far to look. Filters set it to what they can show
---@field multi_window? boolean Look in all windows of the tab page
---@field target_type? SmartMotionTargetType
---@field ignore_whitespace? boolean
---@field word_pattern? string Vim regex for what a word is
---@field word_separator? string Vim regex for what is between words. A word includes the separator after it, or else the one before it
---@field empty_line_is_word? boolean
---@field include_word_under_cursor? boolean
---@field patterns? string[] Vim regexes for the patterns collector
---@field patterns_whole_line? boolean The whole line of a match is the target
---@field ts_query? string A treesitter query
---@field ts_node_types? string[] Treesitter node types to find
---@field ts_child_field? string Find this field of the nodes, like "name"
---@field ts_yield_children? boolean Find the named children of the nodes
---@field ts_around_separator? boolean A child includes the separator next to it
---@field ts_inner_body? boolean Only the body of the node
---@field ts_class_definitions? boolean Only C structs and Go types that define a struct or interface
---@field diagnostic_severity? integer | integer[]
---@field use_loclist? boolean The location list instead of the quickfix list
---@field marks_global_only? boolean
---@field marks_local_only? boolean
---@field object_scope? "inside" | "around" How much of an indented block or a pair of key and value
---@field key_value_part? "key" | "value" Leave it out to get both
---@field pair_chars? string[][] Which pairs to find: { { "(", ")" } }
---@field pair_scope? "inside" | "around" | "surround"
---@field num_of_char? integer How many characters a search takes
---@field timeout_after_input? boolean Show labels a moment after the last character
---@field should_show_prefix? boolean Show what was typed at the targets
---@field reverse_search? boolean Repeat the last search the other way around
---@field is_searching_mode? boolean Labels never use a character that could go on with the search
---@field search_text? string
---@field last_search_text? string
---@field hint_position? SmartMotionHintPosition Which end of the target gets the label and the cursor
---@field virt_text_pos? "eol" | "overlay" | "right_align" | "inline"
---@field label_keys? string Use only these characters for labels
---@field exclude_label_keys? string Never use these characters for labels
---@field sort_by? string The metadata field to sort targets by, like "sort_weight"
---@field sort_descending? boolean
---@field dim_background? boolean False: never gray out the text
---@field picker? string The picker to open, instead of the one in the settings
---@field is_list? boolean The visualizer shows a list instead of labels
---@field multi_select? SmartMotionMultiSelect
---@field auto_select_target? boolean
---@field allow_quick_action? boolean Pressing the operator key again picks the target at the cursor
---@field skip_label_keys? string Keys that take the target at the cursor while labels show, and then go to the action
---@field pass_other_keys? boolean If you press a key that isn't a label, let Vim handle it
---@field jump_on_other_keys? boolean If you press a key that isn't a label, move to the closest target and let Vim handle the key
---@field expansion_enabled? boolean The selection can grow with the expansion_keys
---@field count_select? integer Which target a count asks for
---@field count_overflow? "last" | "buffer_start" | "buffer_end" What an operator uses when there are fewer targets than the count
---@field exclude_target? boolean Stop before the target, like t
---@field cursor_to_target? boolean From the cursor to the end of the target, like f
---@field paste_mode? "before" | "after"
---@field line_key? string The key that means the whole line after an operator, like the second s of yss
---@field skip_jumplist? boolean
---@field is_textobject? boolean
---@field is_surround? boolean The delimiters are the target, not what they enclose
---@field textobject_key? "inside" | "around" | "surround" The motion always takes textobjects, in this case of their `when`
---@field ia_resolve_composable? boolean After this operator, i and a also work with motions, like the w of ysiw

-- =============================================================================
-- Motions and textobjects
-- =============================================================================

--- What differs in one case. Written like a motion, with only the parts and options that change.
---@class SmartMotionCase: SmartMotionParts

---@alias SmartMotionCountCase SmartMotionCase | boolean | fun(ctx: SmartMotionContext, motion: SmartMotionMotionEntry, count: integer): SmartMotionCase?

--- `false` switches a case of a preset off.
---@class SmartMotionMotionCases
---@field filetype? table<string, SmartMotionCase | false>
---@field normal? SmartMotionCase | false
---@field visual? SmartMotionCase | false
---@field operator_pending? SmartMotionCase | false
---@field insert? SmartMotionCase | false
---@field count? SmartMotionCountCase A count picks the Nth target instead of showing labels

---@class SmartMotionTextobjectCases
---@field filetype? table<string, SmartMotionCase | false>
---@field inside? SmartMotionCase | false
---@field around? SmartMotionCase | false
---@field surround? SmartMotionCase | false
---@field count? SmartMotionCountCase

---@class SmartMotionMetadata
---@field label? string
---@field description? string

--- A motion, as you write it.
---@class SmartMotionMotionEntry: SmartMotionParts
---@field trigger_key? string The key to press, if it is not the same as the name
---@field action_key? string The key of its action, if it is not the same as the trigger key
---@field override_action? boolean After an operator, run the action of this motion instead of the operator's
---@field composable? boolean Operators can use this motion, like the w of dw
---@field infer? boolean This is an operator: it reads the next key and uses the parts of that motion
---@field when? SmartMotionMotionCases What differs in some cases
---@field map? boolean Map the key
---@field modes? string[] Use "x" for visual mode. "v" also takes the key in select mode
---@field name? string
---@field metadata? SmartMotionMetadata

--- A motion after it was registered.
---@class SmartMotionRegisteredMotion: SmartMotionMotionEntry
---@field name string
---@field trigger_key string
---@field options SmartMotionOptions
---@field action_key string
---@field when SmartMotionMotionCases
---@field metadata SmartMotionModuleMetadata
---@field from_preset? boolean Registered by a preset, so the next setup() replaces it

---@class SmartMotionTextobjectEntry: SmartMotionParts
---@field key? string
---@field when? SmartMotionTextobjectCases
---@field default? "inside" | "around" The case to use for one that `when` does not have
---@field metadata? SmartMotionMetadata

--- A textobject after it was registered.
---@class SmartMotionRegisteredTextobject: SmartMotionTextobjectEntry
---@field key string
---@field options SmartMotionOptions
---@field when SmartMotionTextobjectCases
---@field metadata SmartMotionModuleMetadata
---@field from_preset? boolean

-- =============================================================================
-- What modules get
-- =============================================================================

---@class SmartMotionWindow
---@field winid integer
---@field bufnr integer
---@field cursor_line integer
---@field cursor_col integer
---@field last_line integer

--- Where the motion started. Rows and columns start at 0.
---@class SmartMotionContext: SmartMotionWindow
---@field mode string What vim.fn.mode(1) was
---@field register? string The register typed before the motion, as in "ad
---@field windows SmartMotionWindow[] The windows of the tab page, the current one first

---@class SmartMotionPosition
---@field row integer Starts at 0
---@field col integer Starts at 0, in bytes

---@class SmartMotionTargetMetadata
---@field bufnr integer
---@field winid integer
---@field filetype? string
---@field sort_weight? number
---@field [string] any

--- What a collector or extractor yields. `metadata` is filled in where it is missing.
---@class SmartMotionTargetData
---@field text? string
---@field start_pos SmartMotionPosition
---@field end_pos SmartMotionPosition The end is not part of the target
---@field type? string
---@field metadata? table
---@field motion? SmartMotionRegisteredMotion For the run_motion action: what to run

--- A place in the text that can get a label.
---@class SmartMotionTarget: SmartMotionTargetData
---@field type string
---@field metadata SmartMotionTargetMetadata

---@class SmartMotionHintEntry
---@field target? SmartMotionTarget
---@field is_single_prefix? boolean
---@field is_double_prefix? boolean

---@class SmartMotionSurroundPair
---@field open string
---@field close string
---@field pad? boolean

--- What the user typed, before any rule is looked up.
---@class SmartMotionInput
---@field motion? SmartMotionMotionEntry None for actions that find their own targets
---@field motion_key? string
---@field borrowed? table What key_resolver found after an operator
---@field count? integer
---@field multi_select_budget? number
---@field search_text? string
---@field last_search_text? string
---@field is_searching_mode? boolean
---@field is_repeating? boolean
---@field surround_pair? SmartMotionSurroundPair
---@field typed_name? string
---@field changes? table Rules the user changed while picking a target

--- What a motion knows while it runs: its rules, what was typed, and what it found.
---@class SmartMotionMotionState: SmartMotionOptions
---@field input SmartMotionInput What the user typed. `.` keeps it
---@field plan table The parts and rules. Never written to, see state.change
---@field result table Targets, labels and what was picked, new for every pass
---@field affected_buffers table<integer, boolean>
---@field motion SmartMotionRegisteredMotion
---@field total_keys integer
---@field max_lines integer
---@field max_labels integer
---@field hint_position SmartMotionHintPosition
---@field motion_key? string
---@field count? integer The count typed before the motion or after an operator
---@field multi_select_budget? number How many labels can still be picked
---@field is_repeating? boolean `.` repeats a change: search text is reused, not read
---@field surround_pair? SmartMotionSurroundPair What the user surrounded with, for `.`
---@field typed_name? string The function or tag name the user typed, for `.`
---@field jump_target_count integer
---@field jump_targets SmartMotionTarget[]
---@field hint_labels string[]
---@field assigned_hint_labels table<string, SmartMotionHintEntry>
---@field single_label_count integer
---@field double_label_count integer
---@field sacrificed_keys_count integer
---@field selection_mode SmartMotionSelectionMode
---@field selection_first_char? string
---@field selected_jump_target SmartMotionTarget What was picked. Nil before that, but never for an action
---@field selected_jump_targets SmartMotionTarget[] The same when several were picked, else nil
---@field is_expanded_range? boolean
---@field resolved_action_name? string

-- =============================================================================
-- Modules
-- =============================================================================

---@class SmartMotionModuleMetadata: SmartMotionMetadata
---@field motion_state? SmartMotionOptions Rules that every motion with this module gets
---@field [string] any

---@class SmartMotionModuleEntry
---@field run function
---@field keys? string[] The keys that stand for it after an operator
---@field name? string
---@field metadata? SmartMotionModuleMetadata

---@class SmartMotionCollectorModuleEntry: SmartMotionModuleEntry
---@field run fun(): thread A coroutine that gets ctx, cfg and motion_state and yields what to look at

---@class SmartMotionExtractorModuleEntry: SmartMotionModuleEntry
---@field run fun(collector: thread): thread A coroutine that gets ctx, cfg and motion_state and yields targets
---@field on_key? fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState, key: string): string? Called with every key while searching, returns one of consts.EXIT_TYPE or nil to go on

---@class SmartMotionModifierModuleEntry: SmartMotionModuleEntry
---@field run fun(extractor: thread): thread A coroutine that yields every target with something added

---@class SmartMotionFilterModuleEntry: SmartMotionModuleEntry
---@field run fun(modifier: thread): thread A coroutine that yields the targets to keep

--- How the extractors, modifiers and filters of SmartMotion are written: a function that gets one item
--- at a time. utils.module_wrapper makes the coroutine that a registry takes from it. The second result,
--- one of consts.EXIT_TYPE, ends the search for targets.
---@class SmartMotionStepModule
---@field run fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState, item: any): any, string?
---@field before_input_loop? function
---@field on_key? function
---@field metadata? SmartMotionModuleMetadata

---@class SmartMotionVisualizerModuleEntry: SmartMotionModuleEntry
---@field run fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState)

---@class SmartMotionActionModuleEntry: SmartMotionModuleEntry
---@field run fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState)
---@field changes_text? boolean Merged with others, none of them runs in a buffer that cannot be changed
---@field restores_cursor? boolean It uses restore_cursor(), which then follows text that moves
---@field start_operator? fun(line_count?: integer): string? For an operator that Vim does not have: sets operatorfunc before `g@`, and returns the motion to use for whole lines

---@class SmartMotionSelectionHandlerEntry: SmartMotionModuleEntry
---@field run fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState): boolean | "rerun" | nil True: a target was picked. "rerun": look for targets again with the changed rules

---@class SmartMotionRangeModuleEntry: SmartMotionModuleEntry
---@field run fun(ctx: SmartMotionContext, cfg: SmartMotionValidConfig, motion_state: SmartMotionMotionState): SmartMotionRange

-- =============================================================================
-- Registries
-- =============================================================================

---@class SmartMotionRegisterOpts
---@field override? boolean Replace what has the same name

---@class SmartMotionCollectorRegistry
---@field register fun(name: string, entry: SmartMotionCollectorModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionCollectorModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionCollectorModuleEntry?
---@field get_by_name fun(name: SmartMotionCollectorName): SmartMotionCollectorModuleEntry?

---@class SmartMotionExtractorRegistry
---@field register fun(name: string, entry: SmartMotionExtractorModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionExtractorModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionExtractorModuleEntry?
---@field get_by_name fun(name: SmartMotionExtractorName): SmartMotionExtractorModuleEntry?

---@class SmartMotionModifierRegistry
---@field register fun(name: string, entry: SmartMotionModifierModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionModifierModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionModifierModuleEntry?
---@field get_by_name fun(name: SmartMotionModifierName): SmartMotionModifierModuleEntry?

---@class SmartMotionFilterRegistry
---@field register fun(name: string, entry: SmartMotionFilterModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionFilterModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionFilterModuleEntry?
---@field get_by_name fun(name: SmartMotionFilterName): SmartMotionFilterModuleEntry?

---@class SmartMotionVisualizerRegistry
---@field register fun(name: string, entry: SmartMotionVisualizerModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionVisualizerModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionVisualizerModuleEntry?
---@field get_by_name fun(name: SmartMotionVisualizerName): SmartMotionVisualizerModuleEntry?

---@class SmartMotionActionRegistry
---@field by_name? table<string, SmartMotionActionModuleEntry>
---@field register fun(name: string, entry: SmartMotionActionModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionActionModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionActionModuleEntry?
---@field get_by_name fun(name: SmartMotionActionName): SmartMotionActionModuleEntry?

---@class SmartMotionSelectionHandlerRegistry
---@field register fun(name: string, entry: SmartMotionSelectionHandlerEntry)
---@field register_many fun(entries: table<string, SmartMotionSelectionHandlerEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionSelectionHandlerEntry?
---@field get_by_name fun(name: SmartMotionSelectionHandlerName): SmartMotionSelectionHandlerEntry?

---@class SmartMotionRangeRegistry
---@field register fun(name: string, entry: SmartMotionRangeModuleEntry)
---@field register_many fun(entries: table<string, SmartMotionRangeModuleEntry>, opts?: SmartMotionRegisterOpts)
---@field get_by_key fun(key: string): SmartMotionRangeModuleEntry?
---@field get_by_name fun(name: SmartMotionRangeName): SmartMotionRangeModuleEntry?

---@class SmartMotionRegistryMap
---@field collectors SmartMotionCollectorRegistry
---@field extractors SmartMotionExtractorRegistry
---@field modifiers SmartMotionModifierRegistry
---@field filters SmartMotionFilterRegistry
---@field visualizers SmartMotionVisualizerRegistry
---@field actions SmartMotionActionRegistry
---@field selection_handlers SmartMotionSelectionHandlerRegistry
---@field ranges SmartMotionRangeRegistry
---@field motions SmartMotionMotionRegistry

-- =============================================================================
-- require("smart-motion")
-- =============================================================================

---@class SmartMotionMotionsApi
---@field register fun(name: string, motion: SmartMotionMotionEntry, opts?: vim.keymap.set.Opts)
---@field register_many fun(motions: table<string, SmartMotionMotionEntry>, opts?: SmartMotionRegisterOpts)
---@field map_motion fun(name: string, motion_opts?: SmartMotionMotionEntry, opts?: vim.keymap.set.Opts)
---@field get_by_key fun(key: string): SmartMotionRegisteredMotion?
---@field get_by_name fun(name: string): SmartMotionRegisteredMotion?

---@class SmartMotionTextobjectsApi
---@field register fun(key: string, entry: SmartMotionTextobjectEntry)
---@field register_many fun(entries: table<string, SmartMotionTextobjectEntry>, opts?: SmartMotionRegisterOpts)
---@field get fun(key: string): SmartMotionRegisteredTextobject?
---@field has fun(key: string): boolean

--- The registries are there after setup(). `textobjects` is always there.
---@class SmartMotionPlugin
---@field setup fun(user_config?: SmartMotionConfig)
---@field motions SmartMotionMotionsApi
---@field textobjects SmartMotionTextobjectsApi
---@field collectors SmartMotionCollectorRegistry
---@field extractors SmartMotionExtractorRegistry
---@field modifiers SmartMotionModifierRegistry
---@field filters SmartMotionFilterRegistry
---@field visualizers SmartMotionVisualizerRegistry
---@field actions SmartMotionActionRegistry
---@field selection_handlers SmartMotionSelectionHandlerRegistry
---@field ranges SmartMotionRangeRegistry
---@field merge_filters fun(names: SmartMotionFilterName[]): SmartMotionFilterModuleEntry
---@field merge_actions fun(names: SmartMotionActionName[]): SmartMotionActionModuleEntry
---@field consts SmartMotionConsts
