# Building Custom Motions

> **Want to tweak an existing motion instead of building from scratch?** Start with the [Recipes](Recipes.md) guide for practical examples like making `f` single-char, words bidirectional, or search line-constrained.

This guide shows you how to make SmartMotion work your way, with motions of your own.

Every built-in motion uses the same system you're about to learn. There are no hidden or internal APIs, only a pipeline that you can configure however you want.

---

## Your First Custom Motion

Let's create a motion that jumps to words after the cursor and centers the screen:

```lua
require("smart-motion").motions.register("gw", {
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "x" },
})
```

That's it. When you press `gw`, labels appear on the words ahead. When you press a label, the cursor jumps to that word and the screen centers on it.

Let's break it down:

| Field | What it does |
|-------|--------------|
| `collector` | Where to look: `"lines"` means the lines around the cursor |
| `extractor` | What to find: `"words"` finds word boundaries |
| `filter` | Which to show: `"filter_words_after_cursor"` keeps only words ahead |
| `visualizer` | How to display: `"hint_start"` puts labels at word start |
| `action` | What to do: `"jump_centered"` moves cursor and centers screen |
| `map` | Whether to create a keymap |
| `modes` | Which vim modes this works in. Use `"x"` for visual mode, not `"v"`, because `"v"` also maps the key in select mode, where you type over a snippet field |

---

## The Pipeline

Every motion flows through this pipeline:

```
Collector → Extractor → Modifier → Filter → Visualizer → Selection → Action
```

![dw, one part at a time](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/parts.svg)

Each stage is optional (except collector, extractor, visualizer, action). Each stage is a module you can swap.

### Collectors

**Where to look for targets.**

| Collector | What it collects |
|-----------|------------------|
| `lines` | Lines around the cursor, only as far as the filter needs |
| `treesitter` | Treesitter syntax nodes |
| `patterns` | Vim regex matches against buffer lines |
| `indents` | Blocks of indented lines |
| `key_values` | Keys or values of assignments, settings and table fields (treesitter + line fallback) |
| `buffer` | The whole buffer as one target |
| `diagnostics` | LSP diagnostics |
| `git_hunks` | Git changed regions |
| `quickfix` | Quickfix/location list entries |
| `marks` | Vim marks |
| `history` | SmartMotion jump history |

### Extractors

**What to find within collected data.**

| Extractor | What it extracts |
|-----------|------------------|
| `words` | Word boundaries via regex |
| `lines` | Entire lines as targets |
| `text_search_1_char` | Single character matches |
| `text_search_1_char_until` | Single character, exclude target |
| `text_search_2_char` | Two character matches (for `f`/`F`) |
| `text_search_2_char_until` | Two characters, exclude target (for `t`/`T`) |
| `live_search` | Incremental search as you type |
| `fuzzy_search` | Fuzzy matching |
| `pass_through` | Use collector output directly |

### Filters

**Which targets to keep.**

| Filter | What it keeps |
|--------|---------------|
| `default` | Everything (no filtering) |
| `filter_visible` | Only visible in viewport |
| `filter_words_after_cursor` | Words after cursor |
| `filter_words_before_cursor` | Words before cursor |
| `filter_words_around_cursor` | Words in both directions |
| `filter_lines_after_cursor` | Lines after cursor |
| `filter_lines_before_cursor` | Lines before cursor |
| `filter_cursor_line_only` | Only on cursor line |
| `first_target` | Only the first target |

### Visualizers

**How to display targets.**

| Visualizer | How it displays |
|------------|-----------------|
| `hint_start` | Label at target start |
| `hint_end` | Label at target end |
| `hint_before` | Label inserted before the target |

### Actions

**What to do when user selects.**

| Action | What it does |
|--------|--------------|
| `jump` | Move cursor to target |
| `jump_centered` | Move cursor and center screen |
| `delete` | Delete target text (no cursor movement) |
| `delete_jump` | Jump to target, then delete |
| `delete_line` | Jump to target, delete entire line |
| `yank` | Yank target text (no cursor movement) |
| `yank_jump` | Jump to target, yank, restore cursor |
| `yank_line` | Jump to target, yank entire line, restore cursor |
| `change` | Delete target and enter insert mode |
| `change_jump` | Jump to target, delete, enter insert |
| `change_line` | Jump to target, change entire line |
| `paste` | Paste at the target (the cursor moves there) |
| `paste_jump` | Jump to target, then paste |
| `paste_line` | Jump to target, paste entire line |
| `remote_delete` | Delete target, restore cursor (stays in place) |
| `remote_delete_line` | Delete line, restore cursor |
| `center` | Center screen on cursor |
| `restore` | Restore cursor to original position |

**Action naming pattern:**
- `delete`/`yank`/`change`/`paste`: operate on target text without moving cursor
- `*_jump`: jump to target first, then operate (used by composable operators like `dw`)
- `remote_*`: jump, operate, restore cursor (cursor stays in place, for `rdw`)
- `*_line`: line-wise variants (used by double-tap: `dd`, `yy`, `cc`)

---

## Combining Actions

Want a motion that does multiple things? Merge actions, give the result a name, and use that name:

```lua
local sm = require("smart-motion")

-- after setup()
sm.actions.register("jump_and_yank", sm.merge_actions({ "jump", "yank" }))

sm.motions.register("gy", {
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_and_yank",
  map = true,
  modes = { "n" },
})
```

Now `gy` jumps to a word and yanks it. The actions run in order:

```lua
sm.merge_actions({ "jump", "delete", "center" })  -- jump, delete, then center
sm.merge_actions({ "yank", "restore" })           -- yank, and leave the cursor where it was
```

### Combining Filters

Filters combine the same way. A target has to pass all of them:

```lua
sm.filters.register("line_and_after", sm.merge_filters({ "filter_cursor_line_only", "filter_words_after_cursor" }))
```

---

## Example: Jump to Functions

```lua
require("smart-motion").motions.register("<leader>f", {
  collector = "treesitter",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    ts_node_types = {
      "function_declaration",
      "function_definition",
      "arrow_function",
      "method_definition",
      "function_item",
    },
  },
})
```

The `treesitter` collector uses `ts_node_types` to find matching syntax nodes. Since treesitter already yields full targets, we use the `pass_through` extractor.

### Show Targets in a Picker

Leave out the filter and use the `picker` visualizer, and you can search through all the functions, including the ones that are not on screen:

```lua
require("smart-motion").motions.register("<leader>F", {
  collector = "treesitter",
  extractor = "pass_through",
  visualizer = "picker",
  action = "jump_centered",
  map = true,
  modes = { "n", "x" },
  options = { ts_node_types = { "function_declaration", "function_item", "method_definition" } },
})
```

The action runs on the target you pick. With `composable = true` and a key of its own, the motion works after `d`, `y` and `c` too. Neovim's own operators, like `gU`, cannot wait for a picker, so leave out mode `"o"`.

---

## Example: Jump to Errors Only

```lua
require("smart-motion").motions.register("<leader>e", {
  collector = "diagnostics",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    diagnostic_severity = vim.diagnostic.severity.ERROR,
  },
})
```

The `diagnostics` collector respects `diagnostic_severity` to filter by severity level.

---

## Example: Live Search

```lua
require("smart-motion").motions.register("<leader>s", {
  collector = "lines",
  extractor = "live_search",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    multi_window = true,  -- search across all visible windows
  },
})
```

The `live_search` extractor handles user input automatically. Labels update as you type.

---

## Example: 2-Char Find

```lua
require("smart-motion").motions.register("<leader>f", {
  collector = "lines",
  extractor = "text_search_2_char",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump",
  map = true,
  modes = { "n", "o" },
})
```

The `text_search_2_char` extractor reads up to 2 characters. Labels appear after the first character, and a short pause ends the search.

---

## Example: Function Name Text Object

This is how the built-in `fn` text object works. It's a good template for building custom treesitter-based text objects:

```lua
require("smart-motion").motions.register("fn", {
  collector = "treesitter",
  extractor = "pass_through",
  modifier = "weight_distance",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "textobject_select",
  composable = true,
  map = true,
  modes = { "o" },
  options = {
    ts_node_types = {
      "function_declaration",
      "function_definition",
      "method_definition",
    },
    ts_child_field = "name",  -- only the "name" field of the function
    is_textobject = true,
  },
})
```

The `ts_child_field` option makes the collector yield only the specified named field (like `name`) from matching nodes. The `textobject_select` action sets a charwise visual selection, and the pending operator then applies to that selection. Since `fn` is `composable = true`, SmartMotion can also read its two-key name after an operator. If you type `dfn` quickly, the operator works on a function name. If you type `df` and pause, you get the `f` find-character motion instead.

---

## Example: Multi-Window Search

```lua
require("smart-motion").motions.register("<leader>/", {
  collector = "lines",
  extractor = "live_search",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    multi_window = true,
  },
})
```

Setting `multi_window = true` makes the collector run across all visible windows.

---

## Treesitter Collector Modes

The `treesitter` collector supports four modes depending on which fields you set:

### 1. Raw Query (`ts_query`)

You can use any treesitter query:

```lua
options = {
  ts_query = "(function_declaration) @func",
}
```

### 2. Node Type Matching (`ts_node_types`)

Jump to nodes of specific types:

```lua
options = {
  ts_node_types = { "function_declaration", "class_definition" },
}
```

### 3. Child Field (`ts_node_types` + `ts_child_field`)

Jump to a specific named field of matched nodes:

```lua
options = {
  ts_node_types = { "function_declaration" },
  ts_child_field = "name",  -- jump to function names
}
```

### 4. Yield Children (`ts_node_types` + `ts_yield_children`)

Jump to individual children of container nodes (like arguments):

```lua
options = {
  ts_node_types = { "arguments", "parameters" },
  ts_yield_children = true,
  ts_around_separator = true,  -- include commas in range
}
```

---

## Options

`options` holds the rules of your motion, such as its direction. It goes in the same table as the parts:

```lua
options = {
  direction = "after_cursor",  -- or "before_cursor"
  multi_window = true,         -- enable multi-window
  ts_node_types = { ... },     -- for treesitter
  diagnostic_severity = ...,   -- for diagnostics
  sort_by = "sort_weight",     -- sort targets by metadata
  sort_descending = false,     -- sort direction
},
```

The options become the `motion_state` your motion starts with. See **[API Reference](API-Reference.md)** for all fields.

---

## Change a Motion for One Case

Sometimes a motion should behave differently in one case. The classic example is `w`: in normal and visual mode it jumps to the start of a word, but in operator-pending mode (after an operator such as `gU`) it has to stop *before* that word, like in Vim.

You describe this in `when`. Each case is written exactly like a motion, but only with the parts and options that are different:

```lua
require("smart-motion").motions.register("w", {
  composable = true,
  collector  = "lines",
  extractor  = "words",
  filter     = "filter_words_after_cursor",
  visualizer = "hint_start",
  action     = "jump_centered",
  map        = true,
  modes      = { "n", "x", "o" },

  when = {
    operator_pending = { options = { exclude_target = true } },
    count = { range = "until_word" },
  },
})
```

These are the cases:

| Case | When it applies |
|------|-----------------|
| `normal`, `visual`, `operator_pending`, `insert` | The motion was started in that mode. `visual` covers all three kinds of visual mode |
| `count` | There is a count (`3w`, `d3w`). Without this case a count does nothing. See [Counts](#counts) |
| `filetype` | The buffer has that filetype: `filetype = { python = { ... } }`. See [Filetype-Aware Motions](#filetype-aware-motions) |
| `inside`, `around`, `surround` | Only for [textobjects](API-Reference.md#textobject-registration): `di(`, `da(`, `ds(` |

A case can change any part and any option:

```lua
when = {
  visual = { filter = "filter_visible", options = { word_pattern = "\\k\\+" } },
}
```

When two cases change the same thing, the mode case wins over the filetype case, and the count case wins over both. A mistake in `when`, such as a case that does not exist, is reported when the motion is registered.

`operator_pending` is for when your motion follows one of Vim's own operators, as in `gUw`. It is not for SmartMotion operators: in `dw`, the SmartMotion operator runs and borrows the parts of your motion.

You can change a case of a preset too, or switch it off with `false`:

```lua
presets = {
  words = {
    w = { when = { operator_pending = false } },
  },
}
```

### Older Ways to Write This

These older forms still work and do the same thing:

| Older | Now |
|-------|-----|
| `metadata = { motion_state = { ... } }` | `options = { ... }` |
| `modes = { "n", o = { exclude_target = true } }` | `modes = { "n", "o" }` and `when = { operator_pending = { options = { exclude_target = true } } }` |
| `count_passthrough = true` | `when = { count = {} }` |
| `filetype_overrides = { sql = { motion_state = { ... } } }` | `when = { filetype = { sql = { options = { ... } } } }` |

The table above is only about motions and textobjects. Your own modules (collectors, filters and so on) still declare their rules in `metadata.motion_state`.

---

## Registering in Your Config

With lazy.nvim:

```lua
{
  "FluxxField/smart-motion.nvim",
  config = function()
    local sm = require("smart-motion")

    sm.setup({
      presets = { ... },
    })

    -- Register custom motions after setup
    sm.motions.register("gw", {
      collector = "lines",
      extractor = "words",
      filter = "filter_words_after_cursor",
      visualizer = "hint_start",
      action = "jump_centered",
      map = true,
      modes = { "n", "x" },
    })
  end,
}
```

---

## Creating Custom Modules

Want to go deeper? You can create your own collectors, extractors, filters, visualizers, and actions.

### Custom Filter

```lua
local M = {}

-- Called once for each target: return the target to keep it, or nothing to drop it
M.run = require("smart-motion.utils").module_wrapper(function(ctx, cfg, motion_state, target)
  -- Keep only targets containing "TODO"
  if target.text:match("TODO") then
    return target
  end
end)

return M
```

Register it:

```lua
require("smart-motion.core.registries"):get().filters.register("todo_only", M)
```

Use it:

```lua
filter = "todo_only"
```

If your filter only keeps targets that are on screen, say so with `M.metadata = { motion_state = { scope = "visible" } }`. The collector then skips the other lines. See [Limit Which Lines Are Read](Pipeline-Architecture.md#limit-which-lines-are-read).

### Custom Action

```lua
local M = {}

function M.run(ctx, cfg, motion_state)
  local target = motion_state.selected_jump_target
  if not target then return end

  -- Do something with the target
  vim.notify("Selected: " .. target.text)
end

return M
```

If your action changes text, add `M.changes_text = true`. When it is [merged](#combining-actions) with others and the buffer cannot be changed, you then get Vim's own error before any of the merged actions runs, so the cursor stays where it is.

Register it:

```lua
require("smart-motion").actions.register("notify_target", M)
```

Use it:

```lua
action = "notify_target"
```

---

## Infer Mode (Advanced)

The `infer` flag enables composable operators, which are operators that you can combine with motions. Press an operator key, then a motion key. SmartMotion automatically looks up the motion, inherits its entire pipeline, and runs it with the operator's action.

### How It Works

```lua
require("smart-motion").motions.register("d", {
  infer = true,
  collector = "lines",           -- default pipeline (overridden by target motion)
  filter = "filter_visible",     -- default filter (overridden by target motion)
  visualizer = "hint_start",     -- default visualizer (overridden by target motion)
  map = true,
  modes = { "n" },
  options = {
    allow_quick_action = true,  -- enable repeat-key quick action (dww)
  },
})
```

When `infer = true`:
1. First keypress (`d`) triggers the operator
2. Second keypress (`w`) is read by the engine
3. The infer system looks up a **composable motion** registered with that key
4. If it finds one, the operator uses the parts of that motion (collector, extractor, filter, visualizer and so on) and its options, instead of its own
5. The pipeline runs, labels appear, user picks a target
6. The action runs. For `d`/`y`/`c`/`p`, this means **jump to the target, then do the action** (e.g., `delete_jump`)

If the motion key doesn't match any composable motion, Vim handles the keys as usual (`d$`, `d0`, `dG` all work as expected).

Vim can't do this by itself if your operator is one that Vim doesn't have. In that case, give the action a `start_operator` function. Vim then finds the text that the motion covers and passes it to your function. This is how `ys$)` works:

```lua
require("smart-motion").actions.register("shout", {
  run = function(ctx, cfg, motion_state)
    -- When you pick a label: change motion_state.selected_jump_target
  end,
  -- When you use one of Vim's motions. line_count is only set for whole lines
  start_operator = function(line_count)
    vim.go.operatorfunc = "v:lua.MyShout" -- Vim calls it with the '[ and '] marks around the text
    return line_count and "_" or nil      -- the motion to use for whole lines
  end,
})
```

### Counts

Two parts of a motion decide what an operator works on: `selection` picks **which target**, and `range` sets **how much text to cover**. Without a count, you select the target with a label, and the range covers only that target.

Add `when = { count = {} }` to let a motion take a count. `d2` + your key then acts on the 2nd target, as if you had pressed its label. In `count`, put the parts and options that a count should change:

```lua
require("smart-motion").motions.register("w", {
  composable = true,
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "x", "o" },
  when = {
    count = { range = "until_word" }, -- d3w: from the cursor up to the 3rd word
  },
})
```

`count` can also be a function, if what a count changes depends on something. It gets the context, the motion (with the `action_key` of the operator before it) and the count:

```lua
when = {
  count = function(ctx, motion, count)
    return { range = motion.action_key == "c" and "through_target" or "until_word" }
  end,
}
```

Operators don't need any code for this, so `3w` also works with your custom operators. See the [built-in ranges](API-Reference.md#ranges), or add your own:

```lua
require("smart-motion").ranges.register("target_line", {
  run = function(ctx, cfg, motion_state)
    local target = motion_state.selected_jump_target
    return { start_pos = target.start_pos, end_pos = target.end_pos, linewise = true }
  end,
})
```

### Motion-Based Inference

The key to the infer system is the `composable` flag on motions. Any motion can opt in:

```lua
require("smart-motion").motions.register("w", {
  composable = true,    -- ← this makes it work with d, y, c, p
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "x", "o" },
})
```

Now `dw`, `yw`, `cw`, `pw` all work, each inheriting `words` extractor + `filter_words_after_cursor` + `hint_start` visualizer from the `w` motion. The 16 built-in composable motions (`w`, `b`, `e`, `]w`, `[w`, `j`, `k`, `s`, `S`, `f`, `F`, `t`, `T`, `;`, `,`, `fn`) × 5 operators (`d`, `y`, `c`, `p`, `P`) give you **80 combinations**, without any explicit mappings.

### Use a Different Key for an Operator

Operators use `action_key` (not `trigger_key`) for registry lookups, enabling custom trigger keys:

```lua
require("smart-motion").motions.register("d", {
  infer = true,
  trigger_key = "<leader>d",  -- custom keybinding
  action_key = "d",           -- it defaults to the trigger key, so say which operator this is
  -- ...
})
```

Now `<leader>d` + `w` works identically to `d` + `w`. The `action_key` is what the infer system uses to find the right action in the registry (`delete_jump` for `"d"`, `yank_jump` for `"y"`, etc.) and to detect double-tap (`<leader>d` + `d` = delete line).

### Double-Tap and Quick Action

- **Double-tap** (`dd`, `yy`, `cc`): When the second key matches `action_key`, the line action runs (e.g., `delete_line`)
- **Repeat motion key** (`dww`, `yww`): When the third key matches the motion key, the target under the cursor is selected

### Creating Custom Composable Operators

```lua
-- A custom "highlight" operator that composes with all motions
require("smart-motion").motions.register("gh", {
  infer = true,
  collector = "lines",
  filter = "filter_visible",
  visualizer = "hint_start",
  map = true,
  modes = { "n" },
})

-- Register a custom action under the operator's key so the infer system finds it
require("smart-motion.core.registries"):get().actions.register("highlight_jump", {
  keys = { "gh" },
  run = function(ctx, cfg, motion_state)
    -- jump then highlight
    require("smart-motion.actions.jump").run(ctx, cfg, motion_state)
    -- your custom highlight logic here
  end,
})
```

Now `ghw`, `ghj`, `ghs` etc. all work automatically.

---

## Filetype-Aware Motions

A single motion can adapt its entire pipeline based on the current buffer's filetype. This is useful when:

- A filetype has no treesitter parser (e.g., fugitive's `gitcommit`)
- A language needs a custom treesitter query (e.g., SQL with non-standard node types)
- You want one keymap that behaves differently in different languages

### How It Works

Add a `filetype` case to `when`. Each key in it is a filetype, and the value has the parts and options that differ:

```lua
require("smart-motion").motions.register("]]", {
  composable = true,                 -- operators can use it: d]]
  collector = "treesitter",          -- default: use treesitter
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    ts_node_types = { "function_declaration", "function_definition" },
  },
  when = {
    filetype = {
      gitcommit = {                -- no TS parser → use patterns
        collector = "patterns",
        options = {
          patterns = {
            "\\vmodified:\\s+\\zs\\S.*$",
            "\\vnew file:\\s+\\zs\\S.*$",
          },
        },
      },
      sql = {                      -- has TS but needs custom query
        options = {
          ts_query = [[(function_definition name: (identifier) @fn)]],
        },
      },
    },
  },
})
```

**What happens:**
- In a Lua/Python/JS file → treesitter collector, matches `function_declaration`/`function_definition`
- In a `gitcommit` buffer → patterns collector, matches modified file paths
- In a SQL file → treesitter collector, but with a custom query instead of node types

### What You Can Override

An override can swap **any** pipeline module:

| Field | What it swaps |
|-------|---------------|
| `collector` | Data source (e.g., `"treesitter"` → `"patterns"`) |
| `extractor` | Target extraction (e.g., `"words"` → `"pass_through"`) |
| `filter` | Target filtering |
| `modifier` | Target enrichment |
| `visualizer` | Hint display |
| `action` | What happens on selection |
| `selection`, `range` | Which target, and how much an operator covers |
| `options` | Merged into the options of the motion (patterns, ts_query, etc.) |

### Using the Patterns Collector

The `patterns` collector finds targets using vim regex. It reads two of the `options`:

- **`patterns`**: Array of vim regex strings (required)
- **`patterns_whole_line`**: If `true`, the entire matching line is the target (default `false`)

```lua
-- Jump to file paths
options = {
  patterns = { "\\v\\f+" },
}

-- Jump to lines containing TODO (whole-line targets)
options = {
  patterns = { "TODO" },
  patterns_whole_line = true,
}
```

Use `pass_through` as the extractor since the patterns collector already produces complete targets. All standard filters, visualizers, and actions work with pattern targets.

### Operator Composition

An operator also uses the `filetype` case of the motion you type after it. If you have a composable operator like `d` and a composable motion like `]]` above, pressing `d]]` in a gitcommit buffer automatically uses the pattern-based pipeline. You don't need any extra configuration.

---

## Tips

1. **Start simple.** Get a basic motion working, then add complexity.

2. **Use existing modules.** Browse the built-in collectors, extractors, etc. before writing custom ones.

3. **Test in operator-pending.** Add `"o"` to modes if you want your motion to work with native operators.

4. **Check multi-window.** Set `multi_window = true` if your motion makes sense across splits.

5. **Debug with logging.** Enable `vim.g.smartmotion_debug = true` to see what's happening.

---

## Next Steps

→ **[Recipes](Recipes.md)**: Practical examples for customizing built-in motions

→ **[Advanced Recipes](Advanced-Recipes.md)**: Treesitter motions, text objects, composable operators

→ **[Pipeline Architecture](Pipeline-Architecture.md)**: Deep dive into each pipeline stage

→ **[API Reference](API-Reference.md)**: Complete module and motion_state reference

→ **[Debugging](Debugging.md)**: Troubleshooting tips
