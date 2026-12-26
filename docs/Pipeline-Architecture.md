# Pipeline Architecture

Every SmartMotion motion flows through a composable pipeline:

```
Collector → Extractor → Modifier → Filter → Visualizer → Selection → Action
```

![dw, one part at a time](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/parts.svg)

This document explains each stage in depth.

---

## Overview

| Stage | Purpose | Required |
|-------|---------|----------|
| **Collector** | Gather raw data (lines, nodes, diagnostics) | Yes |
| **Extractor** | Find targets within collected data | Yes |
| **Modifier** | Enrich targets with metadata | No |
| **Filter** | Narrow down which targets to show | No |
| **Visualizer** | Render hints/labels to user | Yes |
| **Selection** | Pick a target: by its label, or the Nth one when you give a count | Automatic |
| **Range** | How much an operator covers | Automatic |
| **Action** | Execute on selected target | Yes |

---

## Collectors

Collectors are the **starting point**. They gather raw data that will be searched for targets.

### How They Work

Collectors are **Lua coroutines** that yield data incrementally:

```lua
function M.run()
  return coroutine.create(function(ctx, cfg, motion_state)
    local lines = vim.api.nvim_buf_get_lines(ctx.bufnr, 0, -1, false)
    for i, line in ipairs(lines) do
      coroutine.yield({
        text = line,
        line_number = i - 1,  -- 0-indexed
      })
    end
  end)
end
```

The coroutine design enables:
- **Early-exit**: Stop collecting when you have enough targets
- **Memory efficiency**: Don't load everything at once
- **Streaming**: Process data as it's produced

### Built-in Collectors

| Collector | What it yields |
|-----------|----------------|
| `lines` | Lines around the cursor, only as far as the filter needs, with `text` and `line_number` |
| `treesitter` | Syntax nodes matching configured types |
| `patterns` | Targets matching vim regex patterns against buffer lines |
| `indents` | Blocks of indented lines |
| `key_values` | Keys or values of assignments, settings and table fields (treesitter + line fallback) |
| `buffer` | The whole buffer as one target |
| `diagnostics` | LSP diagnostic entries |
| `git_hunks` | Git changed regions (via gitsigns or git diff) |
| `quickfix` | Quickfix or location list entries |
| `marks` | Vim marks (a-z local, A-Z global) |
| `history` | Previous SmartMotion jump targets |

### Patterns Collector

The `patterns` collector finds targets using vim regex. It reads from the `options` of the motion:

- **`patterns`** (string[]): Array of vim regex strings to match
- **`patterns_whole_line`** (boolean): If `true`, the entire matching line is the target instead of just the match

```lua
options = {
  patterns = { "\\v\\f+" },  -- match file paths
}
```

Multiple patterns are matched in order. Multiple matches per line are supported (the collector advances past each match). Invalid regex is safely caught via `pcall`.

The patterns collector yields standard targets, so it works with any filter, visualizer, and action. Use `pass_through` as the extractor since the collector already produces complete targets.

### Another Collector per Filetype

A motion can use other parts for some filetypes, such as regex patterns where there is no treesitter parser:

```lua
options = {
  ts_node_types = { "function_declaration" },
},
when = {
  filetype = {
    gitcommit = {
      collector = "patterns",
      options = { patterns = { "\\vmodified:\\s+\\zs\\S.*$" } },
    },
    sql = {
      options = { ts_query = [[(function_definition name: (identifier) @fn)]] },
    },
  },
}
```

`filetype` is one of the cases of `when`. See [Change a Motion for One Case](Building-Custom-Motions.md#change-a-motion-for-one-case).

### Treesitter Collector Modes

The `treesitter` collector supports four modes:

**1. Raw Query** (`ts_query`)
```lua
options = {
  ts_query = "(function_declaration name: (identifier) @name) @func",
}
```
You can write any treesitter query here. A query is specific to one language.

**2. Node Type Matching** (`ts_node_types`)
```lua
options = {
  ts_node_types = { "function_declaration", "method_definition" },
}
```
Walks the tree and yields nodes matching these types.

**3. Child Field Extraction** (`ts_node_types` + `ts_child_field`)
```lua
options = {
  ts_node_types = { "function_declaration" },
  ts_child_field = "name",
}
```
Yields only the specified named field from matching nodes.

**4. Child Yielding** (`ts_node_types` + `ts_yield_children`)
```lua
options = {
  ts_node_types = { "arguments", "parameters" },
  ts_yield_children = true,
  ts_around_separator = true,  -- include commas
}
```
Yields each named child of container nodes separately.

### Multi-Window Collection

When `motion_state.multi_window = true`, the pipeline automatically wraps collectors to run across all visible windows:

1. Creates a fresh collector coroutine per window
2. Injects `metadata.bufnr` and `metadata.winid` into each yielded item
3. Current window is processed first (for label priority)

Collectors don't need any changes for this.

### Limit Which Lines Are Read

Collecting lines that the filter throws away again is slow in a long file. So the filter says which lines it needs, in `motion_state.scope`, and the collector reads only those lines:

| `scope` | Lines collected |
|---------|-----------------|
| `"visible"` | The lines on screen, at most `max_lines` from the cursor |
| `"cursor_line"` | The cursor line |
| `"max_lines"` | `max_lines` above and below the cursor. A count sets this, because `d300w` may end below the screen |
| not set | The same as `"max_lines"` |

The built-in `lines` and `patterns` collectors follow it. A custom collector over buffer lines can do the same:

```lua
local first, last = require("smart-motion.utils.line_window")(ctx, motion_state) -- 0-indexed, inclusive
```

### Creating a Custom Collector

```lua
local M = {}

function M.run()
  return coroutine.create(function(ctx, cfg, motion_state)
    -- Your data source
    local items = get_my_data()

    for _, item in ipairs(items) do
      coroutine.yield({
        text = item.text,
        line_number = item.line,  -- 0-indexed
        -- Add any fields you need
      })
    end
  end)
end

return M
```

Register:
```lua
require("smart-motion.core.registries"):get().collectors.register("my_collector", M)
```

---

## Extractors

Extractors process collected data and produce **targets**: the things users can jump to.

### How They Work

Extractors are also coroutines. They receive a collector coroutine and yield targets:

```lua
function M.run(collector, opts)
  return coroutine.create(function(ctx, cfg, motion_state)
    while true do
      local ok, data = coroutine.resume(collector, ctx, cfg, motion_state)
      if not ok or data == nil then break end

      -- Find targets in the data
      for first, match, after in data.text:gmatch("()(%w+)()") do
        coroutine.yield({
          text = match,
          start_pos = { row = data.line_number, col = first - 1 },
          end_pos = { row = data.line_number, col = after - 1 },
          type = "words",
        })
      end
    end
  end)
end
```

### Target Structure

A target should have:

```lua
{
  text = string,          -- display text
  start_pos = { row = ..., col = ... },  -- 0-indexed
  end_pos = { row = ..., col = ... },    -- 0-indexed, just past the last character
  type = string,          -- "words", "lines", "search", etc.
  metadata = { ... },     -- optional extra data
}
```

### Built-in Extractors

| Extractor | What it produces |
|-----------|------------------|
| `words` | Word boundaries via regex |
| `lines` | Entire lines as targets |
| `text_search_1_char` | Single character matches |
| `text_search_2_char` | Two character matches (inclusive) |
| `text_search_2_char_until` | Two character matches with `exclude_target = true` (like `t`) |
| `live_search` | Incremental search matches |
| `fuzzy_search` | Fuzzy matched targets |
| `pass_through` | Collector output unchanged |

### Input-Based Extractors

Some extractors search for text the user types. The engine reads the keys and gives each one to the extractor's `on_key`. After each change to `search_text` the engine runs the pipeline again and redraws the labels.

```lua
local consts = require("smart-motion.consts")

M.metadata = {
  motion_state = { is_searching_mode = true, search_text = "" },
}

-- Search for a single digit
M.on_key = function(ctx, cfg, motion_state, key)
  if not key:match("^%d$") then
    return consts.EXIT_TYPE.EARLY_EXIT
  end

  motion_state.search_text = key
  return consts.EXIT_TYPE.CONTINUE_TO_SELECTION
end
```

`on_key` returns what the engine should do next. See [Tell the Engine What to Do Next](#tell-the-engine-what-to-do-next). Return nothing to wait for more keys. Special keys arrive as Vim's `getcharstr()` gives them. For example, `<Esc>` is `"\27"`.

The older `before_input_loop` hook still works. It runs before the extractor and reads the keys itself, for example with `vim.fn.getcharstr()`. Use `on_key` for new extractors: the engine can then wait for a key instead of asking for one again and again.

### Tell the Engine What to Do Next

A module that wants to stop the search for targets, or skip the labels, returns one of the values in `require("smart-motion.consts").EXIT_TYPE`:

| Value | What happens |
|-------|--------------|
| `EARLY_EXIT` | The motion ends, nothing happens |
| `AUTO_SELECT` | The action runs on `motion_state.selected_jump_target`, without labels |
| `CONTINUE_TO_SELECTION` | Typing is done, wait for a label |

- `on_key` and a visualizer's `run` return the value itself.
- A function wrapped with `module_wrapper` returns the value as its second result, after the target: `return target, EXIT_TYPE.AUTO_SELECT`.

Throwing the value with `require("smart-motion.core.events.exit").throw(value)` does the same, even from deep inside other functions. An ordinary error in a module ends the motion and is shown to the user.

### Creating a Custom Extractor

```lua
local M = {}

function M.run(collector, opts)
  return coroutine.create(function(ctx, cfg, motion_state)
    while true do
      local ok, data = coroutine.resume(collector, ctx, cfg, motion_state)
      if not ok or data == nil then break end

      -- Your extraction logic
      -- Yield targets as you find them
      coroutine.yield({
        text = ...,
        start_pos = { row = ..., col = ... },
        end_pos = { row = ..., col = ... },
        type = "my_type",
      })
    end
  end)
end

return M
```

Register:
```lua
require("smart-motion.core.registries"):get().extractors.register("my_extractor", M)
```

---

## Modifiers

Modifiers enrich targets with **metadata** after extraction but before filtering. They don't remove targets, they add information.

### When to Use

- Add distance-based sorting weights
- Attach syntax information
- Compute relevance scores
- Add context for visualization

### Built-in Modifiers

| Modifier | What it adds |
|----------|--------------|
| `weight_distance` | `metadata.sort_weight` based on Manhattan distance from cursor |

### How Sorting Works

Set `sort_by` in the `options` to sort targets by a metadata field:

```lua
options = {
  sort_by = "sort_weight",
  sort_descending = false,  -- ascending by default
}
```

The visualizer sorts the targets before it assigns labels.

### Creating a Custom Modifier

```lua
local M = {}

function M.run(input_gen)
  return coroutine.create(function(ctx, cfg, motion_state)
    while true do
      local ok, target = coroutine.resume(input_gen, ctx, cfg, motion_state)
      if not ok or not target then break end

      -- Add metadata
      target.metadata = target.metadata or {}
      target.metadata.my_score = calculate_score(target)

      coroutine.yield(target)
    end
  end)
end

return M
```

Register:
```lua
require("smart-motion.core.registries"):get().modifiers.register("my_modifier", M)
```

---

## Filters

Filters narrow down targets based on visibility, direction, or custom criteria.

### How They Work

A filter is called once for each target. Return the target to keep it, or nothing to drop it. Wrap the function with `module_wrapper`:

```lua
M.run = require("smart-motion.utils").module_wrapper(function(ctx, cfg, motion_state, target)
  if target.start_pos.row > ctx.cursor_line then
    return target
  end
end)
```

### Built-in Filters

| Filter | What it keeps |
|--------|---------------|
| `default` | Everything unchanged |
| `filter_visible` | Only in current viewport |
| `filter_cursor_line_only` | Only on cursor line |
| `filter_words_after_cursor` | Words after cursor |
| `filter_words_before_cursor` | Words before cursor |
| `filter_words_around_cursor` | Both directions |
| `filter_lines_after_cursor` | Lines after cursor |
| `filter_lines_before_cursor` | Lines before cursor |
| `filter_lines_around_cursor` | Both directions |
| `filter_words_on_cursor_line_after_cursor` | Cursor line, after cursor |
| `filter_words_on_cursor_line_before_cursor` | Cursor line, before cursor |
| `first_target` | Only the first target collected, used at once without labels |

### Multi-Window Behavior

Directional filters have special handling in multi-window mode:
- Targets from **other windows** pass through unchanged
- Direction filtering only applies to the **current window**

Visibility filters use each target's `winid` to check against the correct viewport.

### Creating a Custom Filter

```lua
local M = {}

M.run = require("smart-motion.utils").module_wrapper(function(ctx, cfg, motion_state, target)
  -- Your filtering logic
  if should_keep(target) then
    return target
  end
end)

-- Optional: this filter never keeps anything off screen, so those lines don't need to be collected
M.metadata = {
  motion_state = { scope = "visible" },
}

return M
```

Leave `scope` out if the filter can keep targets that are off screen. See [Limit Which Lines Are Read](#limit-which-lines-are-read).

Register:
```lua
require("smart-motion.core.registries"):get().filters.register("my_filter", M)
```

---

## Visualizers

Visualizers render targets to the user, typically as hint labels.

### How They Work

```lua
function M.run(ctx, cfg, motion_state)
  for i, target in ipairs(motion_state.jump_targets) do
    local label = cfg.keys[i]
    if not label then break end

    -- Draw the label at target.start_pos, then record it so that its key picks this target
    motion_state.assigned_hint_labels[label] = { target = target, is_single_prefix = true }
  end
end
```

### Built-in Visualizers

| Visualizer | How it renders |
|------------|----------------|
| `hint_start` | Label at target start position |
| `hint_end` | Label at target end position |
| `hint_before` | Label inserted before the target |
| `pass_through` | Shows nothing |
| `quickfix` | Sends the targets to the quickfix list |
| `picker` | Shows the targets in a picker, and runs the action on the one you pick |
| `telescope` | The same, with Telescope if it is installed |

### Label System

Labels are generated based on:
- `cfg.keys`: Available characters
- Number of targets: Single characters when there are few, two characters when there are many
- Label conflict avoidance: In search mode, a label can't be a character that could be the next one in your search

### Creating a Custom Visualizer

```lua
local M = {}

function M.run(ctx, cfg, motion_state)
  -- You could show the targets in a floating window, a list, etc.
  for i, target in ipairs(motion_state.jump_targets) do
    local label = cfg.keys[i]
    if not label then break end

    -- Your rendering logic
    motion_state.assigned_hint_labels[label] = { target = target, is_single_prefix = true }
  end
end

return M
```

Register:
```lua
require("smart-motion.core.registries"):get().visualizers.register("my_visualizer", M)
```

---

## Selection and Range

Both are named modules, like every other stage, and both have a default.

- **Selection** (`selection = "..."`) decides which target. `select_by_label` shows labels and waits. `select_nth` takes the target a count asks for, without labels.
- **Range** (`range = "..."`) decides how much an operator covers: only the target, from the cursor up to it, or whole lines. Actions ask for the range, so they do not need to know which motion was used.

A count swaps these two parts and leaves the rest of the pipeline alone. See **[Counts](Building-Custom-Motions.md#counts)**.

The target that a count asks for can be past the visible lines. The pipeline then runs again with more lines until the Nth target is found.

---

## Actions

Actions execute when the user selects a target.

### How They Work

```lua
function M.run(ctx, cfg, motion_state)
  local target = motion_state.selected_jump_target
  if not target then return end

  -- Do something with the target
  vim.api.nvim_win_set_cursor(0, { target.start_pos.row + 1, target.start_pos.col })
end
```

### Built-in Actions

| Action | What it does |
|--------|--------------|
| `jump` | Move cursor to target |
| `jump_centered` | Move cursor, center screen |
| `center` | Center screen on cursor |
| `delete` | Delete target text |
| `delete_line` | Delete entire line |
| `yank` | Yank target text |
| `yank_until` | Yank from cursor to target |
| `yank_line` | Yank entire line |
| `change` | Delete and enter insert mode |
| `change_until` | Change from cursor to target |
| `change_line` | Change entire line |
| `paste` | Paste at target |
| `remote_delete` | Delete without moving cursor |
| `remote_delete_line` | Delete line without moving |
| `restore` | Restore cursor to original position |

### Action Merging

Combine multiple actions:

```lua
local sm = require("smart-motion")

sm.actions.register("jump_and_delete", sm.merge_actions({ "jump", "delete" }))

-- in a motion
action = "jump_and_delete"
```

Actions execute in order.

### Creating a Custom Action

```lua
local M = {}

function M.run(ctx, cfg, motion_state)
  local target = motion_state.selected_jump_target
  if not target then return end

  -- Your action logic
end

return M
```

Register:
```lua
require("smart-motion.core.registries"):get().actions.register("my_action", M)
```

---

## Context and Motion State

Every module receives three arguments:

| Argument | Purpose |
|----------|---------|
| `ctx` | Read-only context (bufnr, winid, cursor position) |
| `cfg` | User configuration from setup() |
| `motion_state` | What you typed, the rules of the motion, and the result so far. See [Motion State](API-Reference.md#motion-state) |

### Context (`ctx`)

```lua
{
  bufnr = number,
  winid = number,
  cursor_line = number,   -- 0-indexed
  cursor_col = number,    -- 0-indexed
  last_line = number,
  mode = string,          -- from vim.fn.mode(true)
  windows = { { winid, bufnr, ... }, ... },  -- visible windows (current first)
}
```

### Motion State (`motion_state`)

See **[API Reference](API-Reference.md)** for complete motion_state documentation.

Key fields:
- `jump_targets`: List of targets after filtering
- `selected_jump_target`: The target user selected
- `search_text`: Current search input
- `multi_window`: Whether multi-window is enabled
- `ts_node_types`: For treesitter collector
- `diagnostic_severity`: For diagnostics collector
- `scope`: How far the collector looks

### Where the Rules Come From

Several places can set a `motion_state` field. They are merged once, before the pipeline runs, in this order. When two set the same field, the later one wins:

| | From | Example |
|---|------|---------|
| 1 | Defaults | `hint_position = "start"` |
| 2 | Modules, in pipeline order | A filter's `scope` |
| 3 | The `options` of the motion or operator | `e` sets `hint_position = "end"` |
| 4 | The `options` of what follows an operator | `de` takes `hint_position = "end"` from `e` |
| 5 | `when.count`, when there is a count | `d3w` |
| 6 | What the user changed while picking, such as `toggle_direction` | Dot-repeat (`.`) keeps that change |

Steps 3 and 4 also include the cases of `when`: first the filetype case, then the mode case of a motion, or the `inside` or `around` case of a textobject. For a motion that follows an operator, only the filetype case counts. A case can also change the parts. Parts are changed before anything is merged, so step 2 reads the modules that will actually run.

All of this happens in `core/engine/resolve.lua`, and nowhere else. That file does not read keys and does not change the registered motion, so `.` can run it again for the new cursor position.

---

## Registry System

All modules are stored in global registries:

```lua
local registries = require("smart-motion.core.registries"):get()

registries.collectors.register("name", Module)
registries.extractors.register("name", Module)
registries.modifiers.register("name", Module)
registries.filters.register("name", Module)
registries.visualizers.register("name", Module)
registries.actions.register("name", Module)
registries.selection_handlers.register("name", Module)
registries.ranges.register("name", Module)
```

Lookup:
```lua
local collector = registries.collectors.get_by_name("lines")
```

This enables:
- Plugins contributing modules
- Users overriding built-ins
- Motions referencing any registered module by name

---

## Next Steps

→ **[Building Custom Motions](Building-Custom-Motions.md)**: Practical examples

→ **[API Reference](API-Reference.md)**: Complete reference

→ **[Debugging](Debugging.md)**: Troubleshooting
