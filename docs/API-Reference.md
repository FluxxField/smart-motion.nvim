# API Reference

Complete reference for SmartMotion modules and data structures.

---

## Table of Contents

- [Motion Registration](#motion-registration)
- [Textobject Registration](#textobject-registration)
- [Built-in Modules](#built-in-modules)
- [Motion State](#motion-state)
- [Context Object](#context-object)
- [Target Structure](#target-structure)
- [Registries](#registries)
- [Utility Functions](#utility-functions)

---

## Motion Registration

### register_motion

```lua
require("smart-motion").motions.register(name, config)
```

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `name` | string | Motion identifier (also default trigger key) |
| `config` | table | Motion configuration |

**Config fields:**

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `trigger_key` | string | No | Override keybinding (defaults to `name`) |
| `action_key` | string | No | Override action registry lookup key (defaults to `trigger_key`). With it, you can use a custom trigger key and the operator still finds its action. |
| `composable` | boolean | No | If true, this motion can be used as a target for composable operators (`d`, `y`, `c`, `p`) |
| `selection` | string | No | How the target is picked: the name of a [selection handler](#registries). Default `select_by_label` |
| `range` | string | No | How much text an operator acts on: the name of a [range](#ranges). Default `target` |
| `collector` | string | Yes | Collector module name |
| `extractor` | string | Yes | Extractor module name |
| `modifier` | string | No | Modifier module name |
| `filter` | string | No | Filter module name |
| `visualizer` | string | Yes | Visualizer module name |
| `action` | string | Yes | Action module name |
| `map` | boolean | No | Whether to create a keymap (default: false) |
| `modes` | string[] | No | Vim modes (default: {"n"}). Use `"x"` for visual mode. `"v"` would also map the key in select mode, where typing a letter should replace the selection |
| `options` | table | No | The motion's rules (its settings): any [motion state](#motion-state) field that isn't a result |
| `when` | table | No | Changes that apply only in some cases (see below) |
| `infer` | boolean | No | Make this an operator: it reads a second key and uses the pipeline of that composable motion |
| `metadata` | table | No | `label` and `description` |

**Cases of `when`:**

Each case is written like a motion, with only the parts and `options` that differ:

| Case | When it applies |
|------|-----------------|
| `filetype` | The buffer has that filetype: `filetype = { python = { ... } }` |
| `normal`, `visual`, `operator_pending`, `insert` | The motion was started in that mode |
| `count` | There is a count (`3w`, `d2t)`). The motion then picks the Nth target instead of showing labels. Use `{}` if nothing else should change. Can also be a `function(ctx, motion, count)` that returns a case |

If several cases apply, the ones lower in this table win. See [Change a Motion for One Case](Building-Custom-Motions.md#change-a-motion-for-one-case), which also lists the older ways to write this.

**Example:**

```lua
require("smart-motion").motions.register("gw", {
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "x", "o" },
  metadata = {
    label = "Jump to word",
    description = "Jump to a word after cursor",
  },
  options = {
    multi_window = false,
  },
  when = {
    -- after an operator, leave the target out, to match Vim's dw
    operator_pending = { options = { exclude_target = true } },
  },
})
```

### register_many_motions

```lua
require("smart-motion").motions.register_many(motions)
```

Register multiple motions at once:

```lua
require("smart-motion").motions.register_many({
  gw = { ... },
  gb = { ... },
})
```

### map_motion

```lua
require("smart-motion").motions.map_motion(name)
```

Manually map a registered motion (useful when `map = false`):

```lua
require("smart-motion").motions.map_motion("w")
```

---

## Textobject Registration

Text objects (`i`/`a` prefix) are kept in a separate registry from composable motions. The same key can be in both (as a composable motion, `f` is the 2-character find, and as a textobject, it is a function) because SmartMotion looks in each one at different times.

### register

```lua
require("smart-motion").textobjects.register(key, entry)
```

Register a single textobject.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `key` | string | Textobject key (e.g., `"("`, `"f"`, `"c"`) |
| `entry` | table | Textobject entry |

### register_many

```lua
require("smart-motion").textobjects.register_many(table)
```

Register multiple textobjects at once:

```lua
require("smart-motion").textobjects.register_many({
  ["("] = { ... },
  ["["] = { ... },
  f = { ... },
})
```

### get

```lua
require("smart-motion").textobjects.get(key)
```

Returns the textobject entry for `key`, or `nil` if not registered.

### has

```lua
require("smart-motion").textobjects.has(key)
```

Returns `true` if a textobject is registered for `key`.

### Entry Fields

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `collector` | string | Yes | Collector module name |
| `extractor` | string | Yes | Extractor module name |
| `modifier` | string | No | Modifier module name |
| `filter` | string | No | Filter module name |
| `visualizer` | string | No | Visualizer module name |
| `metadata` | table | No | `label` and `description` |
| `options` | table | No | The textobject's rules (its settings) |
| `when` | table | No | Changes that apply only for `inside` (`i`), `around` (`a`), `surround` (`ds`, `cs`), `count` and `filetype` |
| `default` | string | No | The case to use when `when` has none for what you typed (`"inside"` or `"around"`) |

### Counts

The `count` case sets what a count does, as in `d2i(`. With a count, the built-in pair, tag, function and class textobjects pick the one that many levels out from the cursor, without showing labels:

```lua
when = {
    count = { selection = "select_enclosing" },
}
```

### Change the Parts for One Case

A case of a textobject can change its parts too, so one key can work in different ways. The `f` textobject uses the `treesitter` collector for `dif`/`daf` (function bodies), and `function_calls` for `dsf`/`csf` (function call expressions):

```lua
f = {
    collector = "treesitter",       -- function definitions
    extractor = "pass_through",
    -- ...
    when = {
        inside = { options = { ts_inner_body = true } },
        surround = {
            collector = "function_calls",
            extractor = "pairs",
            options = { pair_scope = "surround", is_surround = true },
        },
    },
}
```

### Example

```lua
-- Register a custom pair textobject.
-- Registering it maps i and a. ds( and cs( also need the delete and change presets.
require("smart-motion").textobjects.register("(", {
  collector = "pairs",
  extractor = "pairs",
  visualizer = "hint_start",
  metadata = { label = "Parentheses" },
  options = { pair_chars = { { "(", ")" } } },
  when = {
    inside   = { options = { pair_scope = "inside" } },
    around   = { options = { pair_scope = "around" } },
    surround = { options = { pair_scope = "surround", is_surround = true } },
  },
  default = "around",
})

-- Now di( deletes inside parens, da( deletes around parens,
-- ds( deletes the surrounding parens, cs( changes the surrounding parens.
-- All show hint labels so you can pick which pair to act on.
```

---

## Built-in Modules

### Collectors

| Name | Description |
|------|-------------|
| `lines` | Buffer lines around the cursor. Skips lines that the filter would drop anyway |
| `patterns` | Vim regex matches in buffer lines |
| `treesitter` | Syntax nodes (see Treesitter modes below) |
| `pairs` | Matching delimiter pairs (treesitter + pattern fallback) |
| `tags` | HTML/XML tag pairs (treesitter + pattern fallback) |
| `function_calls` | Function call expressions (treesitter + pattern fallback) |
| `indents` | Blocks of indented lines |
| `key_values` | Keys or values of assignments, settings and table fields (treesitter + line fallback) |
| `buffer` | The whole buffer as one target |
| `diagnostics` | LSP diagnostics |
| `git_hunks` | Git changed regions |
| `quickfix` | Quickfix/location list entries |
| `marks` | Vim marks |
| `history` | SmartMotion jump history |

**Treesitter collector modes:**

1. `ts_query`: Raw treesitter query string
2. `ts_node_types`: Match node types
3. `ts_node_types` + `ts_child_field`: Yield named field
4. `ts_node_types` + `ts_yield_children`: Yield children

### Extractors

| Name | Description |
|------|-------------|
| `words` | Word boundaries |
| `lines` | Entire lines |
| `text_search_1_char` | Single char matches |
| `text_search_1_char_until` | Single char, exclude target (till) |
| `text_search_2_char` | Two char matches (inclusive) |
| `text_search_2_char_until` | Two char, exclude target (till) |
| `live_search` | Incremental search |
| `fuzzy_search` | Fuzzy matching |
| `pairs` | Delimiter pair extraction (open/close ranges) |
| `pairs_inside` | What is inside a pair |
| `pairs_around` | A pair with its delimiters |
| `pairs_surround` | Only the delimiters of a pair |
| `pass_through` | Collector output unchanged |

### Modifiers

| Name | Description |
|------|-------------|
| `weight_distance` | Adds `sort_weight` by distance |

### Filters

| Name | Description |
|------|-------------|
| `default` | No filtering |
| `filter_visible` | Viewport only |
| `filter_cursor_line_only` | Cursor line only |
| `filter_words_after_cursor` | Words after cursor |
| `filter_words_before_cursor` | Words before cursor |
| `filter_words_around_cursor` | Both directions |
| `filter_lines_after_cursor` | Lines after cursor |
| `filter_lines_before_cursor` | Lines before cursor |
| `filter_lines_around_cursor` | Both directions |
| `filter_words_on_cursor_line_after_cursor` | Cursor line, after |
| `filter_words_on_cursor_line_before_cursor` | Cursor line, before |
| `first_target` | First target only |

### Visualizers

| Name | Description |
|------|-------------|
| `hint_start` | Label overlays target start |
| `hint_end` | Label overlays target end |
| `hint_before` | Label inserted before target (beacon style) |
| `pass_through` | Shows nothing. For motions that need no labels |
| `quickfix` | Sends the targets to the quickfix list |
| `picker` | Shows the targets in a picker, and runs the action on the one you pick |
| `telescope` | Like `picker`, but uses Telescope if it is installed |

### Actions

| Name | Description |
|------|-------------|
| `jump` | Move cursor to target |
| `jump_centered` | Move cursor, center screen |
| `center` | Center screen |
| `delete` | Delete target text (no cursor movement) |
| `delete_jump` | Jump to target, then delete (key: `d`) |
| `delete_line` | Jump to target, delete entire line (key: `D`) |
| `yank` | Yank target text (no cursor movement) |
| `yank_jump` | Jump to target, yank, restore cursor (key: `y`) |
| `yank_until` | Yank from the cursor up to the target |
| `yank_line` | Jump to target, yank entire line, restore cursor (key: `Y`) |
| `change` | Delete target text, enter insert mode |
| `change_jump` | Jump to target, delete, enter insert (key: `c`) |
| `change_until` | Change from the cursor up to the target |
| `change_line` | Jump to target, change entire line (key: `C`) |
| `paste` | Paste at the target (the cursor moves there) |
| `paste_jump` | Jump to target, then paste (key: `p`/`P`) |
| `paste_line` | Jump to target, paste entire line |
| `remote_delete` | Jump, delete, restore cursor |
| `remote_delete_line` | Jump, delete line, restore cursor |
| `surround` | Delete, change or yank the delimiters around a target |
| `surround_add` | Add delimiters around a target |
| `surround_paste` | Put the delimiters you last removed with `ds` around a target |
| `restore` | Restore cursor position |
| `run_motion` | Re-run from history |
| `textobject_select` | Set charwise visual selection spanning target range (for text objects) |

> **Note:** Composable operators find their action by its `key` (shown in parentheses). The part of SmartMotion that does this is called the infer system. For example, `d` + `w` uses `delete_jump` because it has `key: "d"`. The non-jump variants (`delete`, `yank`, etc.) are for your own motions that should not move first. The `textobject_select` action is used by treesitter text objects (`af`, `if`, `ac`, `ic`, `aa`, `ia`, `fn`). It selects the text in visual mode, and the operator you typed then applies to that selection.

### Ranges

A range sets how much text an operator acts on once you pick a target. `d`, `y`, `c` and custom operators all use ranges.

| Name | Covers |
|------|--------|
| `target` | The target itself (default) |
| `until_target` | From the cursor up to the target. Same as `exclude_target = true` |
| `through_target` | From the cursor to the far side of the target. Same as `cursor_to_target = true` |
| `until_word` | From the cursor up to a later word, stopping at the end of a line like Vim's `w` |
| `lines_to_target` | Whole lines, from the cursor line to the target line |

---

## Motion State

Every pipeline stage gets the same `motion_state`. Behind it are three tables:

| Table | Holds | Changes |
|-------|-------|---------|
| `input` | What the user typed: `motion_key`, `count`, `search_text`, and rules they changed while picking | When the user types. Repeating with `.` keeps it |
| `plan` | The parts of the motion and all its rules, such as `direction` and `max_lines` | Never. A change makes a new plan |
| `result` | Targets, labels, and what was picked | A new one starts every time the pipeline runs |

Use the fields directly, as in `motion_state.search_text`. The name of a field decides which table it is in, and fields you invent yourself are kept as they are.

To change a rule while a motion runs, for example from a selection handler:

```lua
local state = require("smart-motion.core.state")

state.change(motion_state, {
  direction = "before_cursor",
  motion = { filter = "filter_words_before_cursor" },  -- only the parts that change
})
return "rerun"
```

`.` then repeats the motion with the same change. `state.set_rules` does the same without `.` remembering it. Writing `motion_state.direction = "before_cursor"` works too, and is the same as `state.change`.

### Core Fields

| Field | Type | Description |
|-------|------|-------------|
| `motion.name` | string | Motion name |
| `motion.trigger_key` | string | Key that triggered motion |
| `motion.action_key` | string | Key for action registry lookup (defaults to `trigger_key`) |
| `motion_key` | string | The motion's key: `w` in `dw`, or the trigger key when used alone |
| `direction` | string | `"before_cursor"`, `"after_cursor"` or `"both"` |
| `hint_position` | string | `"start"` or `"end"` |
| `target_type` | string | `"words"`, `"lines"`, `"search"`, `"treesitter"` or `"pairs"` |
| `max_lines` | integer | Max lines to consider |
| `scope` | string | How far to look: `"visible"`, `"cursor_line"` or `"max_lines"`. Filters set it, see [Limit Which Lines Are Read](Pipeline-Architecture.md#limit-which-lines-are-read) |
| `max_labels` | integer | Max hint labels |
| `total_keys` | integer | Available hint keys count |

### Target Fields

| Field | Type | Description |
|-------|------|-------------|
| `jump_targets` | Target[] | List of targets |
| `jump_target_count` | integer | Number of targets |
| `selected_jump_target` | Target | User's selected target |
| `hint_labels` | string[] | Generated labels |
| `assigned_hint_labels` | table | Label→metadata mapping |
| `single_label_count` | integer | Single-char labels used |
| `double_label_count` | integer | Double-char labels used |

### Selection Fields

| Field | Type | Description |
|-------|------|-------------|
| `selection_mode` | string | `"first"` or `"second"`: which character of a label is awaited |
| `selection_first_char` | string | First char of 2-char selection |
| `allow_quick_action` | boolean | Pressing the motion key a second time (`dww`, `ds((`) picks the target at the cursor |

### Search Fields

| Field | Type | Description |
|-------|------|-------------|
| `is_searching_mode` | boolean | Live search active |
| `search_text` | string | Current search input |
| `last_search_text` | string | Previous search |
| `num_of_char` | number | Character limit (f/t) |
| `exclude_target` | boolean | Exclude target from range (till) |

### Rendering Fields

| Field | Type | Description |
|-------|------|-------------|
| `virt_text_pos` | string | `"eol"`, `"overlay"`, `"inline"` |
| `should_show_prefix` | boolean | Show motion key prefix |

### Sorting Fields

| Field | Type | Description |
|-------|------|-------------|
| `sort_by` | string | Metadata key to sort by |
| `sort_descending` | boolean | Reverse sort order |

### Treesitter Fields

| Field | Type | Description |
|-------|------|-------------|
| `ts_query` | string | Raw treesitter query |
| `ts_node_types` | string[] | Node types to match |
| `ts_child_field` | string | Named field to yield |
| `ts_yield_children` | boolean | Yield container children |
| `ts_around_separator` | boolean | Include separators |
| `ts_inner_body` | boolean | Yield inner body (trims `{`/`}` delimiters) |
| `is_textobject` | boolean | For text objects: after an operator, run the action instead of jumping to the target |

### Label Customization Fields

| Field | Type | Description |
|-------|------|-------------|
| `label_keys` | string | Replace label pool with these characters |
| `exclude_label_keys` | string | Remove these characters from label pool (case-insensitive) |
| `skip_label_keys` | string | If you press one of these keys while labels show, SmartMotion picks the target at the cursor, and the action reads the key. These keys are never used as labels |
| `jump_on_other_keys` | boolean | If you press a key that isn't a label, move to the closest target and let Vim handle the key, as in `ea`. Without this option, the key only cancels. Does nothing after an operator |

The first two are set via preset overrides as `keys` / `exclude_keys` (automatically routed to these motion_state fields).

`skip_label_keys` is for actions that wait for you to type another key. `cs` and `ys` use it for the delimiters, so `cs(]` works without a label.

### Operator Fields

| Field | Type | Description |
|-------|------|-------------|
| `line_key` | string | The key after an operator that means the whole line, like the second `s` of `yss`. If not set, the operator's own key does this, as in `dd` |

### Multi-Window Fields

| Field | Type | Description |
|-------|------|-------------|
| `multi_window` | boolean | Enable multi-window |
| `affected_buffers` | table | Buffers with highlights |

### Diagnostic Fields

| Field | Type | Description |
|-------|------|-------------|
| `diagnostic_severity` | number/number[] | Severity filter |

### Paste Fields

| Field | Type | Description |
|-------|------|-------------|
| `paste_mode` | string | `"before"` or `"after"` |

### Pattern Fields

| Field | Type | Description |
|-------|------|-------------|
| `object_scope` | string | `"inside"` or `"around"`, for the `indents`, `key_values` and `buffer` collectors |
| `key_value_part` | string | `"key"` or `"value"`: what the `key_values` collector selects. If not set, it selects the whole pair |
| `word_separator` | string | Vim regex. With it, the `words` extractor includes a separator such as `_` in a word: the one after the word, or else the one before it |
| `word_pattern` | string | Custom word regex (default: `\k\+\|\%(\k\@!\S\)\+`, which matches keyword sequences or punctuation sequences, like Vim's `w`) |

---

## Context Object

The `ctx` object provides read-only context to all modules.

| Field | Type | Description |
|-------|------|-------------|
| `bufnr` | integer | Current buffer number |
| `winid` | integer | Current window ID |
| `cursor_line` | integer | Cursor line (0-indexed) |
| `cursor_col` | integer | Cursor column (0-indexed) |
| `last_line` | integer | Last line in buffer |
| `mode` | string | Vim mode from `mode(true)` |
| `windows` | table[] | Visible windows, current first: `{ winid, bufnr, cursor_line, cursor_col, last_line }` |

---

## Target Structure

Targets are the jump destinations produced by extractors.

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `text` | string | Yes | Display text |
| `start_pos` | {row, col} | Yes | Range start (0-indexed) |
| `end_pos` | {row, col} | Yes | Range end (0-indexed, just past the last character) |
| `type` | string | No | Target type identifier |
| `metadata` | table | No | Additional data |

**Common metadata fields:**

| Field | Description |
|-------|-------------|
| `bufnr` | Buffer containing target |
| `winid` | Window containing target |
| `filetype` | Filetype of buffer |
| `sort_weight` | Sorting weight |
| `hunk_type` | Git hunk type ("add", "delete", "change") |
| `entry_type` | Quickfix entry type (E/W/I/N/H) |
| `qf_idx` | Quickfix entry index |

---

## Registries

Access module registries:

```lua
local registries = require("smart-motion.core.registries"):get()
```

### Available Registries

| Registry | Access |
|----------|--------|
| Collectors | `registries.collectors` |
| Extractors | `registries.extractors` |
| Modifiers | `registries.modifiers` |
| Filters | `registries.filters` |
| Visualizers | `registries.visualizers` |
| Actions | `registries.actions` |
| Selection Handlers | `registries.selection_handlers` |
| Ranges | `registries.ranges` |
| Motions | `registries.motions` |

### Registry Methods

```lua
-- Register a module
registries.filters.register("my_filter", MyModule)

-- Get by name
local filter = registries.filters.get_by_name("my_filter")

-- Get by key (the infer system uses this to find actions)
local action = registries.actions.get_by_key("d")  -- returns delete_jump
```

---

## Utility Functions

### Action Merging

```lua
local sm = require("smart-motion")

-- After setup(). Returns an action, which needs a name before a motion can use it.
sm.actions.register("jump_and_delete", sm.merge_actions({ "jump", "delete" }))
```

### Range Resolution

```lua
local resolve_range = require("smart-motion.actions.utils").resolve_range

local start_row, start_col, end_row, end_col, linewise = resolve_range(ctx, motion_state)
```

### Logging

```lua
local log = require("smart-motion.core.log")

log.debug("Debug message")
log.info("Info message")
log.warn("Warning message")
log.error("Error message")
```

Enable logging:
```lua
vim.g.smartmotion_debug = true
```

---

## Module Signatures

### Collector

```lua
function M.run()
  return coroutine.create(function(ctx, cfg, motion_state)
    -- yield items
    coroutine.yield({ text = "...", line_number = 0 })
  end)
end
```

### Extractor

```lua
function M.run(collector, opts)
  return coroutine.create(function(ctx, cfg, motion_state)
    while true do
      local ok, data = coroutine.resume(collector, ctx, cfg, motion_state)
      if not ok or data == nil then break end
      -- yield targets
      coroutine.yield({
        text = "...",
        start_pos = { row = 0, col = 0 },
        end_pos = { row = 0, col = 3 },
      })
    end
  end)
end

-- Optional, for extractors that search for typed text: called with every key the user types.
-- Returns one of consts.EXIT_TYPE, or nothing to wait for more keys.
function M.on_key(ctx, cfg, motion_state, key)
  motion_state.search_text = motion_state.search_text .. key
end
```

### Modifier

```lua
function M.run(input_gen)
  return coroutine.create(function(ctx, cfg, motion_state)
    while true do
      local ok, target = coroutine.resume(input_gen, ctx, cfg, motion_state)
      if not ok or not target then break end
      -- enrich target
      target.metadata.my_field = "value"
      coroutine.yield(target)
    end
  end)
end
```

### Filter

```lua
M.run = require("smart-motion.utils").module_wrapper(function(ctx, cfg, motion_state, target)
  if should_keep(target) then
    return target  -- return nothing to drop it
  end
end)
```

### Visualizer

```lua
function M.run(ctx, cfg, motion_state)
  for i, target in ipairs(motion_state.jump_targets) do
    local label = cfg.keys[i]
    if not label then break end
    -- draw the label at target.start_pos, then record it
    motion_state.assigned_hint_labels[label] = { target = target, is_single_prefix = true }
  end
end
```

### Action

```lua
function M.run(ctx, cfg, motion_state)
  local target = motion_state.selected_jump_target
  if not target then return end
  -- perform action
end
```

---

## Next Steps

→ **[Building Custom Motions](Building-Custom-Motions.md)**: Practical examples

→ **[Pipeline Architecture](Pipeline-Architecture.md)**: How it works

→ **[Debugging](Debugging.md)**: Troubleshooting
