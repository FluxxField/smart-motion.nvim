---@meta

---@class SmartMotionPlugin
---@field setup fun(user_config: SmartMotionConfig | nil)
---@field register_motion fun(name: string, motion: SmartMotionMotionEntry, opts?: table)
---@field register_many_motions fun(tbl: table<string, SmartMotionMotionEntry>, opts?: { override?: boolean })
---@field map_motion fun(name: string, motion_opts: SmartMotionMotionEntry, opts?: table): nil
---@field collectors { register: fun(name: string, mod: SmartMotionCollectorModuleEntry), register_many: fun(tbl: table<string, SmartMotionCollectorModule>, opts?: { override?: boolean }) }
---@field extractors { register: fun(name: string, mod: SmartMotionExtractorModuleEntry), register_many: fun(tbl: table<string, SmartMotionExtractorModule>, opts?: { override?: boolean }) }
---@field filters { register: fun(name: string, mod: SmartMotionFilterModuleEntry), register_many: fun(tbl: table<string, SmartMotionFilterModule>, opts?: { override?: boolean }) }
---@field visualizers { register: fun(name: string, mod: SmartMotionVisualizerModuleEntry), register_many: fun(tbl: table<string, SmartMotionVisualizerModule>, opts?: { override?: boolean }) }
---@field actions { register: fun(name: string, mod: SmartMotionActionModuleEntry), register_many: fun(tbl: table<string, SmartMotionActionModule>, opts?: { override?: boolean }) }
---@field selection_handlers { register: fun(name: string, mod: SmartMotionSelectionHandlerEntry), register_many: fun(tbl: table<string, SmartMotionSelectionHandlerEntry>, opts?: { override?: boolean }) }
---@field consts table  -- optional: you could also type consts more specifically later

---@class SmartMotionConfig
---@field keys string[]
---@field highlight table<string, string | table>
---@field presets SmartMotionPresets
---@field flow_state_timeout_ms number
---@field dim_background boolean
---@field native_search? boolean
---@field count_behavior? "target" | "native"
---@field open_folds_on_jump? boolean
---@field save_to_jumplist? boolean
---@field max_pins? integer
---@field search_timeout_ms? number
---@field search_idle_timeout_ms? number
---@field key_help_delay_ms? number | false -- How long to wait before the list of keys shows. False: never
---@field yank_highlight_duration? number
---@field picker? "auto" | "snacks" | "telescope" | "fzf-lua" | "select" -- What the picker visualizer opens
---@field history_max_age_days? number
---@field selection_keys? false | table<string, string>
---@field expansion_keys? false | table<string, SmartMotionExpansionAction>

---@alias SmartMotionExpansionAction "expand_forward" | "expand_backward" | "expand_to_label" | "expand_to_node" | "shrink_to_node" | "shrink" | "multi_select"

---@class SmartMotionPresets
---@field words? true | SmartMotionPresetKey.Words[]
---@field lines? true | SmartMotionPresetKey.Lines[]
---@field search? true | SmartMotionPresetKey.Search[]
---@field delete? true | SmartMotionPresetKey.Delete[]
---@field yank? true | SmartMotionPresetKey.Yank[]
---@field change? true | SmartMotionPresetKey.Change[]
---@field objects? true | SmartMotionPresetKey.Objects[]
---@field subwords? true | SmartMotionPresetKey.Subwords[]
---@field treesitter? true | SmartMotionPresetKey.Treesitter[]
---@field diagnostics? true | SmartMotionPresetKey.Diagnostics[]
---@field git? true | SmartMotionPresetKey.Git[]
---@field quickfix? true | SmartMotionPresetKey.Quickfix[]
---@field marks? true | SmartMotionPresetKey.Marks[]
---@field [string] boolean | string[]

---@alias SmartMotionPresetKey.Words "w" | "b" | "e" | "ge"
---@alias SmartMotionPresetKey.Lines "j" | "k"
---@alias SmartMotionPresetKey.Search "s" | "S" | "f" | "F" | "t" | "T" | ";" | "," | "gs"
---@alias SmartMotionPresetKey.Delete "d" | "rdw" | "rdl"
---@alias SmartMotionPresetKey.Yank "y" | "ryw" | "ryl"
---@alias SmartMotionPresetKey.Change "c"
---@alias SmartMotionPresetKey.Objects "i" | "d" | "u" | "k" | "v" | "g"
---@alias SmartMotionPresetKey.Subwords "]w" | "[w" | "S"
---@alias SmartMotionPresetKey.Treesitter "]]" | "[[" | "]c" | "[c" | "]b" | "[b" | "daa" | "caa" | "yaa" | "dfn" | "cfn" | "yfn" | "saa" | "gS" | "R"
---@alias SmartMotionPresetKey.Misc "g/" | "gmd" | "gmy" | "gQf" | "gQd" | "gQe" | "gQg" | "gTf" | "gTd" | "gTe" | "gTg"
---@alias SmartMotionPresetKey.Diagnostics "]d" | "[d" | "]e" | "[e"
---@alias SmartMotionPresetKey.Git "]g" | "[g"
---@alias SmartMotionPresetKey.Quickfix "]q" | "[q" | "]l" | "[l"
---@alias SmartMotionPresetKey.Marks "g'" | "gm"

---@class SmartMotionPresetsModule
---@field words fun(exclude?: SmartMotionPresetKey.Words[])
---@field lines fun(exclude?: SmartMotionPresetKey.Lines[])
---@field search fun(exclude?: SmartMotionPresetKey.Search[])
---@field delete fun(exclude?: SmartMotionPresetKey.Delete[])
---@field yank fun(exclude?: SmartMotionPresetKey.Yank[])
---@field change fun(exclude?: SmartMotionPresetKey.Change[])
---@field objects fun(exclude?: SmartMotionPresetKey.Objects[])
---@field subwords fun(exclude?: SmartMotionPresetKey.Subwords[])
---@field treesitter fun(exclude?: SmartMotionPresetKey.Treesitter[])
---@field diagnostics fun(exclude?: SmartMotionPresetKey.Diagnostics[])
---@field git fun(exclude?: SmartMotionPresetKey.Git[])
---@field quickfix fun(exclude?: SmartMotionPresetKey.Quickfix[])
---@field marks fun(exclude?: SmartMotionPresetKey.Marks[])
---@field misc fun(exclude?: SmartMotionPresetKey.Misc[])
---@field _register fun(motions_list: table<string, SmartMotionModule>, exclude?: string[])

---@class SmartMotionContext
---@field bufnr integer
---@field winid integer
---@field cursor_line integer
---@field cursor_col integer
---@field last_line integer
---@field mode string What vim.fn.mode(1) was when the motion started
---@field register? string The register typed before the motion, as in "ad
---@field windows table[] The windows of the tab page, the current one first

--- @class SmartMotionMotionState
--- @field input SmartMotionInput What the user typed. `.` keeps it
--- @field plan table The parts and rules. Never written to, see state.change
--- @field result table Targets, labels and what was picked, new for every pass
--- @field total_keys integer
--- @field max_lines integer
--- @field scope? "visible" | "cursor_line" | "max_lines" How far to look. Filters set it to what they can show
--- @field max_labels integer
--- @field direction Direction
--- @field hint_position HintPosition
--- @field target_type TargetType
--- @field ignore_whitespace boolean
--- @field jump_target_count integer
--- @field jump_targets JumpTarget[]  -- Replace `any` with a concrete `JumpTarget` type later
--- @field selected_jump_target? JumpTarget
--- @field hint_labels string[]  -- Possibly just strings or label metadata?
--- @field assigned_hint_labels table<string, HintEntry>
--- @field single_label_count integer
--- @field double_label_count integer
--- @field sacrificed_keys_count integer
--- @field selection_mode SelectionMode
--- @field selection_first_char? string
--- @field auto_select_target? boolean
--- @field virt_text_pos? "eol" | "overlay" | "right_align" | "inline"
--- @field search_text? string
--- @field last_search_text? string | nil
--- @field is_searching_mode? boolean
--- @field exclude_target? boolean -- Used to exclude hinted character and act like "until"
--- @field cursor_to_target? boolean -- Range from cursor to target end (inclusive find mode)
--- @field num_of_char? number
--- @field should_show_prefix? boolean
--- @field allow_quick_action? boolean -- Used to control if we should run action on target under cursor
--- @field sort_by? "sort_weight"
--- @field sort_descending? boolean
--- @field timeout_after_input? boolean
--- @field word_pattern? string
--- @field multi_window? boolean
--- @field count? integer Count typed before and/or after an operator
--- @field count_select? integer Which target a count asks for
--- @field count_overflow? "last" | "buffer_start" | "buffer_end" What an operator uses when there are fewer targets than the count
--- @field empty_line_is_word? boolean
--- @field include_word_under_cursor? boolean
---@field is_repeating? boolean -- Set while `.` repeats a change: search text is reused, not read
---@field surround_pair? { open: string, close: string, pad: boolean } -- What the user surrounded with, for `.`
--- @field skip_label_keys? string -- Keys that take the target at the cursor while labels show, and then go to the action
--- @field line_key? string -- After an operator: the key that means the whole line, like the second s of yss
--- @field paste_mode? 'before' | 'after'
--- @field ts_query? string -- Raw treesitter query string
--- @field ts_node_types? string[] -- Treesitter node types to match
--- @field ts_class_definitions? boolean -- Only C structs and Go types that define a struct or interface
--- @field ts_child_field? string -- Yield a specific named field from matched nodes (e.g. "name")
--- @field ts_yield_children? boolean -- Yield named children of matched container nodes
--- @field ts_around_separator? boolean -- Expand child ranges to include surrounding separators
--- @field diagnostic_severity? integer|integer[] -- Filter diagnostics by severity
--- @field skip_jumplist? boolean -- Skip saving to jumplist (for motions like j/k that match native vim behavior)
--- @field patterns? string[] -- Vim regex patterns for the patterns collector
--- @field patterns_whole_line? boolean -- If true, the entire matching line is the target (patterns collector)
--- @field motion SmartMotionMotionEntry

---@class SmartMotionTarget
---@field bufnr integer
---@field winid integer
---@field row integer
---@field col integer
---@field text string
---@field start_pos { row: integer, col: integer }
---@field end_pos { row: integer, col: integer }
---@field type string
---@field metadata? table

---@class SmartMotionHintEntry
---@field jump_target? SmartMotionTarget
---@field is_single_prefix? boolean
---@field is_double_prefix? boolean

---@generic T
---@class SmartMotionModuleEntry<T>
---@field run T
---@field keys? string[]
---@field name? string
---@field state? SmartMotionMotionState
---@field metadata? { label?: string, description?: string }

---@alias SmartMotionCollectorModuleEntry SmartMotionModuleEntry<fun(): thread>

---@class SmartMotionExtractorModuleEntry: SmartMotionModuleEntry<fun(generator: thread): thread>
---@field on_key? fun(ctx: SmartMotionContext, cfg: SmartMotionConfig, motion_state: SmartMotionMotionState, key: string): string? Called with every key while searching, returns one of consts.EXIT_TYPE or nil to go on

---@class SmartMotionActionModuleEntry: SmartMotionModuleEntry<fun(ctx: SmartMotionContext, cfg: SmartMotionConfig, state: SmartMotionMotionState): nil>
---@field start_operator? fun(line_count?: integer): string? For an operator that Vim does not have: sets operatorfunc before `g@`, and returns the motion to use for whole lines

---@alias SmartMotionVisualizerModuleEntry SmartMotionModuleEntry<fun(
  ctx: SmartSmartMotionContext,
  cfg: SmartMotionConfig,
  state: SmartMotionMotionState
): nil>

---@alias SmartMotionFilterModuleEntry SmartMotionModuleEntry<fun(
  ctx: SmartSmartMotionContext,
  cfg: SmartMotionConfig,
  state: SmartMotionMotionState
): nil>

---@alias SmartMotionModifierModuleEntry SmartMotionModuleEntry<fun(
  ctx: SmartSmartMotionContext,
  cfg: SmartMotionConfig,
  state: SmartMotionMotionState
): nil>

---@alias SmartMotionSelectionHandlerEntry SmartMotionModuleEntry<fun(
  ctx: SmartMotionContext,
  cfg: SmartMotionConfig,
  state: SmartMotionMotionState
): boolean | "rerun">

---@alias SmartMotionRangeModuleEntry SmartMotionModuleEntry<fun(
  ctx: SmartMotionContext,
  cfg: SmartMotionConfig,
  state: SmartMotionMotionState
): SmartMotionRange>

---@class SmartMotionParts
---@field collector? string
---@field extractor? string
---@field modifier? string
---@field filter? string
---@field visualizer? string
---@field action? string
---@field selection? string Which target: a selection handler, "select_by_label" by default
---@field range? string How much an operator covers: a range, "target" by default
---@field options? SmartMotionMotionState The rules

--- What differs in one case. Written like a motion, with only the parts and options that change.
---@class SmartMotionCase: SmartMotionParts

--- `false` switches a case of a preset off.
---@class SmartMotionMotionCases
---@field filetype? table<string, SmartMotionCase>
---@field normal? SmartMotionCase | false
---@field visual? SmartMotionCase | false
---@field operator_pending? SmartMotionCase | false
---@field insert? SmartMotionCase | false
---@field count? SmartMotionCase | boolean | fun(ctx: SmartMotionContext, motion: SmartMotionMotionEntry, count: integer): SmartMotionCase? A count picks the Nth target instead of showing labels

---@class SmartMotionTextobjectCases
---@field filetype? table<string, SmartMotionCase>
---@field inside? SmartMotionCase | false
---@field around? SmartMotionCase | false
---@field surround? SmartMotionCase | false

---@class SmartMotionMotionEntry: SmartMotionParts
---@field trigger_key? string
---@field action_key? string
---@field composable? boolean
---@field infer? boolean
---@field when? SmartMotionMotionCases
---@field map? boolean
---@field modes? string[]
---@field name? string
---@field metadata? { label?: string, description?: string }

---@class SmartMotionTextobjectEntry: SmartMotionParts
---@field key? string
---@field when? SmartMotionTextobjectCases
---@field default? "inside" | "around" The case to use for one that `when` does not have
---@field metadata? { label?: string, description?: string }

---@alias SmartMotionRegistryType
  | "collectors"
  | "extractors"
  | "filters"
  | "visualizers"
  | "actions"
  | "selection_handlers"
  | "ranges"
  | "motions"

---@generic T
---@class SmartMotionRegistry<T>
---@field by_key table<string, T>
---@field by_name table<string, T>
---@field module_type string
---@field register fun(name: string, entry: T): nil
---@field register_many fun(entries: table<string, T>, opts?: { override?: boolean }): nil
---@field get_by_key fun(key: string): T|nil
---@field get_by_name fun(name: string): T|nil
---@field _validate_module_entry fun(name: string, entry: T): boolean

---@class SmartMotionRegistryMap
---@field collectors SmartMotionRegistry<SmartMotionCollectorModuleEntry>
---@field extractors SmartMotionRegistry<SmartMotionExtractorModuleEntry>
---@field filters SmartMotionRegistry<SmartMotionFilterModuleEntry>
---@field modifiers SmartMotionRegistry<SmartMotionModifierModuleEntry>
---@field visualizers SmartMotionRegistry<SmartMotionVisualizerModuleEntry>
---@field actions SmartMotionRegistry<SmartMotionActionModuleEntry>
---@field selection_handlers SmartMotionRegistry<SmartMotionSelectionHandlerEntry>
---@field ranges SmartMotionRegistry<SmartMotionRangeModuleEntry>
---@field motions SmartMotionMotionRegistry

---@class SmartMotionRegistryManager
---@field registries? SmartMotionRegistryMap
---@field init fun(self: SmartMotionRegistryManager, registry_table: SmartMotionRegistryMap)
---@field get fun(self: SmartMotionRegistryManager): SmartMotionRegistryMap

--- @class SmartMotionMotionRegistry : SmartMotionRegistry<SmartMotionMotionEntry>
--- @field _validate_motion_entry fun(name: string, motion: SmartMotionMotionEntry): boolean
--- @field register_motion fun(name: string, motion: SmartMotionMotionEntry, opts?: table): nil
--- @field register_many_motions fun(tbl: table<string, SmartMotionMotionEntry>, opts?: { override?: boolean }): nil
--- @field map_motion fun(name: string, motion_opts: SmartMotionMotionEntry, opts): nil
