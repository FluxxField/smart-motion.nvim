# Advanced Recipes

These recipes assume you have read the **[Recipes guide](Recipes.md)** and understand how motions are assembled from pipeline parts. If terms like "collector", "extractor", or "filter" are unfamiliar, start there first.

This guide covers treesitter-powered motions, custom text objects, composable operators, and complex action composition.

---

## Custom Treesitter Motions

The `treesitter` collector walks the syntax tree and yields nodes matching `ts_node_types`. Add the `pass_through` extractor (treesitter already produces complete targets) and `filter_visible`, and you can jump to any language construct.

### Jump to if/for/while Statements

```lua
require("smart-motion").motions.register("<leader>i", {
  collector = "treesitter",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    ts_node_types = {
      "if_statement",
      "for_statement",
      "while_statement",
      "for_in_statement",
      "repeat_statement",
      "switch_statement",
      "match_expression",
    },
    multi_window = true,
  },
})
```

**How it works:** The treesitter collector finds every node whose type matches the list. Labels appear on all visible control flow statements across every open window. Press a label to jump.

> **Tip:** Run `:InspectTree` in any buffer to see the exact node types your language's treesitter parser uses. Node names vary between languages.

### Jump to Function Names Only

```lua
require("smart-motion").motions.register("<leader>n", {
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
      "method_declaration",
      "method",
    },
    ts_child_field = "name",
    multi_window = true,
  },
})
```

**What's different:** The `ts_child_field = "name"` option tells the collector to yield only the `name` field of each matching node, not the entire function. So instead of labeling the full function declaration, you get a label on just the function's identifier. This is useful when you want to jump directly to function names for renaming or reference checking.

### Jump to Individual Function Parameters

```lua
require("smart-motion").motions.register("<leader>a", {
  collector = "treesitter",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    ts_node_types = {
      "arguments",
      "argument_list",
      "parameters",
      "parameter_list",
      "formal_parameters",
    },
    ts_yield_children = true,
    multi_window = true,
  },
})
```

**What's different:** The `ts_yield_children = true` option changes the collector's behavior. Instead of yielding the container node (the entire argument list), it yields each named child individually. So `foo(a, b, c)` produces three separate targets: one on `a`, one on `b`, and one on `c`.

### Jump to Parameters with Separator Awareness

If you want each parameter target to include its surrounding comma (useful for deletion or selection), add `ts_around_separator`:

```lua
options = {
  ts_node_types = { "arguments", "parameters", "formal_parameters" },
  ts_yield_children = true,
  ts_around_separator = true,
},
```

**What's different:** With `ts_around_separator = true`, the range of each child target is expanded to include the adjacent comma and whitespace. When you select or delete a parameter, the separator is included, so deleting it leaves no extra comma.

---

## Practical Custom Motions

### Jump to TODO/FIXME Comments

```lua
require("smart-motion").motions.register("<leader>t", {
  collector = "lines",
  extractor = "words",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n" },
  options = {
    word_pattern = [[\v(TODO|FIXME|HACK|NOTE|XXX|WARN)]],
    multi_window = true,
  },
})
```

**How it works:** The `words` extractor uses the custom `word_pattern` regex instead of the default (`\k\+\|\%(\k\@!\S\)\+`, which matches keyword sequences or punctuation sequences). It matches only TODO-style comment tags. The `lines` collector feeds all visible buffer lines, and `multi_window = true` searches across every open split.

### Jump to Only Errors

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

**How it works:** The `diagnostics` collector gathers LSP diagnostics from the buffer. Setting `diagnostic_severity` to `ERROR` filters out warnings, hints, and info. Only error diagnostics get labels.

### Jump to Git Hunks Across All Splits

```lua
require("smart-motion").motions.register("<leader>g", {
  collector = "git_hunks",
  extractor = "pass_through",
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

**How it works:** The `git_hunks` collector finds changed regions using gitsigns.nvim (or falls back to `git diff`). With `multi_window = true`, you can jump to any modified region in any visible split.

---

## Building Text Objects

SmartMotion's pipeline can create treesitter-powered text objects that work with every vim operator.

### A Minimal Text Object: Around Loop

```lua
require("smart-motion").motions.register("al", {
  collector = "treesitter",
  extractor = "pass_through",
  modifier = "weight_distance",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "textobject_select",
  map = true,
  modes = { "x", "o" },
  options = {
    ts_node_types = {
      "for_statement",
      "while_statement",
      "for_in_statement",
      "repeat_statement",
    },
    is_textobject = true,
  },
})
```

**Key parts:**

1. **`action = "textobject_select"`** -- This action selects the whole target in visual mode, character by character. The operator you typed, such as `d`, then applies to that selection.
2. **`modes = { "x", "o" }`** -- Text objects must work in visual (`x`) and operator-pending (`o`) modes. They are not registered in normal mode.
3. **`is_textobject = true`** -- After an operator, SmartMotion normally jumps to the target you pick. This flag makes it run the action instead, so the operator gets the selected text.

Once registered, `al` works with every operator: `dal` (delete around loop), `yal` (yank around loop), `gqal` (format around loop), `>al` (indent around loop), and any other operator you can think of.

### Inner Text Object: Body Only

```lua
require("smart-motion").motions.register("il", {
  collector = "treesitter",
  extractor = "pass_through",
  modifier = "weight_distance",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "textobject_select",
  map = true,
  modes = { "x", "o" },
  options = {
    ts_node_types = {
      "for_statement",
      "while_statement",
      "for_in_statement",
      "repeat_statement",
    },
    ts_inner_body = true,
    is_textobject = true,
  },
})
```

**What's different:** Adding `ts_inner_body = true` makes the collector yield only the body content of the node. In languages that use braces, it also trims off the `{` and `}`, so you get only what's inside them. `dil` deletes the loop body without touching the loop statement itself.

### Making a Text Object Composable

The built-in `fn` text object shows how to make a text object with a two-character key work after an operator:

```lua
require("smart-motion").motions.register("fn", {
  composable = true,
  collector = "treesitter",
  extractor = "pass_through",
  modifier = "weight_distance",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "textobject_select",
  map = true,
  modes = { "o" },
  options = {
    ts_node_types = {
      "function_declaration",
      "function_definition",
      "arrow_function",
      "method_definition",
      "function_item",
    },
    ts_child_field = "name",
    is_textobject = true,
  },
})
```

**How it works:** The `composable = true` flag lets operators use this text object. The part of SmartMotion that reads the keys after an operator is called the infer system. When you type `dfn` quickly, it reads `f`, sees that there is also a longer key, `fn`, waits for `n`, and picks the function name text object. If you type `df` and pause, you get the normal `f` (find character) motion instead. This works for any composable motion with a key longer than one character.

---

## Creating Composable Operators

A composable operator is a motion with `infer = true`. It reads a second key and looks up the composable motion for that key. Then it uses that motion's pipeline with its own action.

### A "Highlight" Operator

This creates an operator `gh` that works with any composable motion. It jumps to the target and highlights it:

```lua
-- Step 1: Register the operator motion
require("smart-motion").motions.register("gh", {
  infer = true,
  collector = "lines",
  filter = "filter_visible",
  visualizer = "hint_start",
  map = true,
  modes = { "n" },
})

-- Step 2: Register the action with keys = {"gh"} so the infer system can find it
local registries = require("smart-motion.core.registries"):get()

registries.actions.register("highlight_jump", {
  keys = { "gh" },
  run = function(ctx, cfg, motion_state)
    local target = motion_state.selected_jump_target
    if not target then return end

    -- Jump to the target first
    require("smart-motion.actions.jump").run(ctx, cfg, motion_state)

    -- Highlight the target range
    local ns = vim.api.nvim_create_namespace("custom_highlight")
    local bufnr = target.metadata.bufnr
    vim.api.nvim_buf_add_highlight(
      bufnr, ns, "Search",
      target.start_pos.row,
      target.start_pos.col,
      target.end_pos.col
    )

    -- Clear after 2 seconds
    vim.defer_fn(function()
      if vim.api.nvim_buf_is_valid(bufnr) then
        vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
      end
    end, 2000)
  end,
})
```

**How it works:**

1. You press `gh`. Because of `infer = true`, the operator waits for another key.
2. You press `w` -- the infer system reads the key and looks up the composable `w` motion.
3. The `w` motion's pipeline (words extractor, after-cursor filter) overrides the operator's defaults.
4. The pipeline runs: labels appear on words, you press a label to select a target.
5. The infer system finds `highlight_jump` via `keys = {"gh"}` (the operator's action key, which is the same as its trigger key unless you set `action_key`) and runs it.

Now `ghw`, `ghj`, `ghs`, `ghf`, and every other composable motion automatically works as a highlight operation.

### Use a Different Key for an Operator

If you want a custom trigger key that doesn't match the action key, set both. `action_key` defaults to the trigger key:

```lua
require("smart-motion").motions.register("d", {
  infer = true,
  trigger_key = "<leader>m",
  action_key = "d",
  collector = "lines",
  filter = "filter_visible",
  visualizer = "hint_start",
  map = true,
  modes = { "n" },
})
```

**How it works:** The `trigger_key` is the actual keymap that gets created (`<leader>m`). The `action_key` (`"d"`) is what the infer system uses to look up the action (`delete_jump` has `keys = {"d"}`). This lets you bind `<leader>m` + `w` to delete-word, `<leader>m` + `j` to delete-line, and so on, while reusing the existing `delete_jump` action. `action_key` also decides which second key means the whole line, as in `dd`: pressing `<leader>m` then `d` deletes the line.

---

## Complex Action Composition

`merge_actions` combines several actions into one that runs them in order. Register the result under a name, and use that name as the `action`.

### Jump and Yank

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
  metadata = {
    label = "Jump and Yank Word",
  },
})
```

**How it works:** When you select a target, the actions run in order: `jump` moves the cursor to the target, then `yank` yanks it. They share the same `motion_state`, so each one knows the selected target.

The built-in `yank_jump` leaves the cursor where it was, like Vim. `jump_and_yank` leaves it at the target.

### Jump, Yank, and Center

```lua
sm.actions.register("jump_yank_center", sm.merge_actions({ "jump", "yank", "center" }))
```

You can chain as many actions as you need.

---

## Tips

1. **Use `:InspectTree` to find node types.** Open a buffer in the language you are targeting and run `:InspectTree`. This shows the full treesitter AST with every node type. Copy the exact type names into your `ts_node_types` list.

2. **You can mix node types from several languages.** Most recipes list node types from multiple languages (Lua, Python, JavaScript, Rust, Go, etc.). Types that do not exist in a particular language are safely ignored, so you can keep broad lists without errors.

3. **Test with a new key first.** When building a custom motion, bind it to an unused key like `<leader>x` so it does not interfere with existing motions. Move it to your preferred key once it works.

4. **Debug with logging.** If a motion is not producing the targets you expect, enable debug logging with `vim.g.smartmotion_debug = true`. It shows debug messages while the motion runs. [Debugging](Debugging.md) has more ways to see what a motion is doing.

5. **Combine recipes from both guides.** The [Recipes guide](Recipes.md) covers filter swaps, extractor changes, and preset overrides. You can combine everything there with the techniques in this guide. For example, you can take a treesitter motion from this page and make it bidirectional by applying a filter swap from the Recipes page.

---

## Filetype-Aware Motions

The `filetype` case of `when` lets a single motion adapt its pipeline per filetype. With the `patterns` collector, you can also target structured text in any buffer, even without a treesitter parser.

### Remote Yank Across Filetypes

This is one keymap that yanks a different kind of target depending on the filetype:

```lua
require("smart-motion").motions.register("ry", {
  collector = "treesitter",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_before",
  modifier = "weight_distance",
  action = "yank_jump",
  map = true,
  trigger_key = "ry",
  modes = { "n" },
  metadata = {
    label = "Remote Yank",
  },
  options = {
    ts_node_types = { "identifier", "string_content", "constant" },
    multi_window = true,
  },
  when = {
    filetype = {
      gitcommit = {
        collector = "patterns",
        options = {
          patterns = {
            "\\vmodified:\\s+\\zs\\S.*$",
            "\\vnew file:\\s+\\zs\\S.*$",
            "\\vdeleted:\\s+\\zs\\S.*$",
          },
        },
      },
    },
  },
})
```

**How it works:** In code files, this yanks treesitter identifiers and strings remotely (without moving the cursor). In a fugitive `gitcommit` buffer, it switches to the `patterns` collector and targets modified file paths instead. The same keymap and action work with two completely different data sources.

### Jump to Log File Entries

```lua
-- Neovim has no filetype for .log files, so give them one
vim.filetype.add({ extension = { log = "log" } })

require("smart-motion").motions.register("<leader>l", {
  collector = "treesitter",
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
      log = {
        collector = "patterns",
        options = {
          patterns = {
            "\\v(ERROR|WARN|FATAL)",
            "\\v\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}",
          },
        },
      },
    },
  },
})
```

**How it works:** In code, this jumps to functions. In `.log` files, it jumps to error keywords and ISO timestamps. The `patterns` collector handles the regex matching; the rest of the pipeline (filter, visualizer, action) stays the same.

### Per-Language Treesitter Customization

You don't need the `patterns` collector to use filetype overrides. You can swap treesitter config per language:

```lua
require("smart-motion").motions.register("]]", {
  collector = "treesitter",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "o" },
  options = {
    ts_node_types = { "function_declaration", "function_definition" },
  },
  when = {
    filetype = {
      python = {
        options = {
          ts_node_types = { "function_definition", "class_definition", "decorated_definition" },
        },
      },
      go = {
        options = {
          ts_node_types = { "function_declaration", "method_declaration", "type_declaration" },
        },
      },
      sql = {
        options = {
          ts_query = [[
            (function_definition fnc_name: (identifier) @fn)
            (select_list_element (identifier) @alias)
          ]],
        },
      },
    },
  },
})
```

**How it works:** Every language uses the same treesitter collector, but each one gets the node types that make sense for it. Python includes `class_definition` and `decorated_definition`. Go includes `type_declaration`. SQL uses a raw query instead of node types. Languages without an override use the default `ts_node_types`.

### Standalone Patterns Motion

You can also use the `patterns` collector on its own, without any filetype settings:

```lua
-- Jump to URLs on the screen
require("smart-motion").motions.register("<leader>u", {
  collector = "patterns",
  extractor = "pass_through",
  filter = "filter_visible",
  visualizer = "hint_start",
  action = "jump",
  map = true,
  modes = { "n" },
  options = {
    patterns = { "\\vhttps?://\\S+" },
  },
})
```

**How it works:** The `patterns` collector matches `http://...` and `https://...` URLs on the visible lines. It doesn't use treesitter or filetype settings. It is a regex collector with standard pipeline stages.

---

## Next Steps

-> **[Recipes](Recipes.md)**: Pipeline basics, filter swaps, and preset overrides

-> **[Building Custom Motions](Building-Custom-Motions.md)**: Register your own pipeline stages from scratch

-> **[Pipeline Architecture](Pipeline-Architecture.md)**: Deep dive into how each pipeline stage works internally

-> **[API Reference](API-Reference.md)**: Complete reference for all registries, modules, and motion_state fields
