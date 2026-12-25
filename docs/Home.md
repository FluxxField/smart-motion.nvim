# SmartMotion.nvim

> A motion framework for Neovim. Enable a motion, enable an operator. They compose automatically.

---

## What if you could build any motion you can imagine?

Other motion plugins give you a fixed set of features. SmartMotion gives you a **pipeline architecture** where every motion flows through composable stages:

```
Collector → Extractor → Modifier → Filter → Visualizer → Selection → Action
```

This isn't just a plugin. It's a **framework**. The 175+ built-in keybindings? They're all built on the same system you can use to create your own.

---

## One Plugin to Replace Them All

SmartMotion unifies the best ideas from hop, leap, flash, mini.jump, and nvim-surround, then goes further:

| Feature | hop | leap | flash | SmartMotion |
|---------|-----|------|-------|-------------|
| Word/line jumping | ✓ | ✓ | ✓ | ✓ |
| 2-char search | | ✓ | ✓ | ✓ |
| Live incremental search | | | ✓ | ✓ |
| Fuzzy search | | | ✓ | ✓ |
| Treesitter integration | partial | ✓ | ✓ | ✓ |
| Composable d/y/c operators | partial | partial | partial | ✓ |
| Remote operations | partial | ✓ | ✓ | ✓ |
| Multi-window jumping | ✓ | ✓ | ✓ | ✓ |
| Operator-pending mode | ✓ | ✓ | ✓ | ✓ |
| Multi-cursor selection | | | | ✓ |
| Argument swap | | | | ✓ |
| Visual range selection | | | | ✓ |
| Surround (add/delete/change + tags/functions/quotes) | | | | ✓ |
| Target expansion | | | | ✓ |
| **Extensible pipeline** | | | | ✓ |
| **Build your own motions** | partial | partial | partial | ✓ |

The difference isn't just features, it's **architecture**. SmartMotion is designed from the ground up to be extended.

---

## See It In Action

### Basic Navigation
Press `w` → labels appear on every word after the cursor → press a label → you're there.

### Composable Operators
Press `d` → press `w` → labels appear → select a word → that word is deleted.

Works with `y` (yank), `c` (change), `p` (paste). Chain any operator with any motion.

### Treesitter-Aware Editing
- `]]` / `[[` - jump to functions
- `]c` / `[c` - jump to classes
- `daf` - delete around function (text object + operator)
- `cfn` - change function name (instant rename via multi-char infer)
- `yaa` - yank around argument (with separator awareness)
- `saa` - swap two arguments

### Surround Operations
- `ds(`, pick a pair - delete those parentheses, or `ds((` for the ones around the cursor
- `cs(`, pick a pair, `"` - change parens to quotes, or `cs("` for the ones around the cursor
- `dsq` - delete a surrounding quote (any type: `"`, `'`, `` ` ``)
- `dst` - delete surrounding HTML/XML tag
- `dsf` - unwrap function call: `print(x)` → `x`
- `cst` - change surrounding tag (in-place insert mode with real-time sync to closing tag)
- `csf` - change function name (in-place insert mode at name position)
- `ysiw`, pick a word, `(` - surround it with parentheses, or `ysiw(` for the word under the cursor
- `yss)` - surround the line
- `ysiw`, pick a word, `t` - surround it with an HTML tag (prompts for tag name)
- `S` (visual) - surround the selection with a delimiter
- **Target expansion**: pick a word, grow it to the next one (`+`), to another label (`v`) or to the syntax around it (`;`), or pick more (`*`), then type the delimiter
- **Key help**: stop halfway, and SmartMotion lists the keys that can come next. `g/` searches all of them

### Search That Actually Works
- `s` - live search with labels as you type
- `S` - fuzzy search (type "fn" to match "function")
- `/` - native search with label overlay
- Label conflict avoidance means labels never interfere with your search

### Multi-Window
`s`, `S`, treesitter jumps, diagnostic, git, quickfix and mark motions show labels across **all visible splits**.

---

## Quick Start

```lua
-- lazy.nvim
{
  "FluxxField/smart-motion.nvim",
  opts = {
    presets = {
      words = true,        -- w, b, e, ge
      lines = true,        -- j, k
      search = true,       -- s, S, f, F, t, T, ;, ,
      delete = true,       -- d + any motion, rdw, rdl
      yank = true,         -- y + any motion, ryw, ryl
      change = true,       -- c + any motion
      paste = true,        -- p, P
      objects = true,      -- ii, ai, id, ad, iu, ik, ak, iv, av, ig, ag
      subwords = true,     -- ]w, [w, iS, aS
      treesitter = true,   -- ]], [[, ]c, [c, ]b, [b, af, if, ac, ic, aa, ia, fn, saa, gS, R
      diagnostics = true,  -- ]d, [d, ]e, [e
      git = true,          -- ]g, [g
      quickfix = true,     -- ]q, [q, ]l, [l
      marks = true,        -- g', gm
      surround = true,     -- ds, cs, ys, gza, gzp, S + pair text objects + q/t/f
      misc = true,         -- g/ g. g1-g9 gp gP gA-gZ gmd gmy (key list, history, pins, multi-cursor)
    },
  },
}
```

That's it. You now have 175+ motions that work together seamlessly.

---

## The Power of the Pipeline

Here's what makes SmartMotion different. Want a custom motion? It's just a few lines:

```lua
require("smart-motion").motions.register("<leader>j", {
  collector = "lines",           -- where to look
  extractor = "words",           -- what to find
  filter = "filter_words_after_cursor",  -- which ones to show
  visualizer = "hint_start",     -- how to display
  action = "jump_centered",      -- what to do
  map = true,
  modes = { "n", "v" },
})
```

Every built-in motion uses this same system. You have the same power.

Want a motion that jumps to a word and yanks it in one action?

```lua
local sm = require("smart-motion")

sm.actions.register("jump_and_yank", sm.merge_actions({ "jump", "yank" }))

-- in your motion
action = "jump_and_yank"
```

Want to jump to treesitter function definitions?

```lua
collector = "treesitter",
options = {
  ts_node_types = { "function_declaration", "function_definition" },
}
```

Want to jump to LSP diagnostics?

```lua
collector = "diagnostics",
options = {
  diagnostic_severity = vim.diagnostic.severity.ERROR,
}
```

The possibilities are endless because **you control every stage**.

---

## Documentation

### Getting Started
- **[Quick Start](Quick-Start.md)**: Install and configure in 60 seconds
- **[Why SmartMotion?](Why-SmartMotion.md)**: Philosophy and comparison with alternatives
- **[Migration Guide](Migration.md)**: Coming from flash, leap, hop, or mini.jump

### Using SmartMotion
- **[Presets Guide](Presets.md)**: All 16 presets and 175+ keybindings
- **[Advanced Features](Advanced-Features.md)**: Flow state, multi-window, operator-pending mode

### Customizing
- **[Recipes](Recipes.md)**: Practical examples for customizing built-in motions
- **[Advanced Recipes](Advanced-Recipes.md)**: Treesitter motions, text objects, composable operators

### Building Your Own
- **[Build Your Own Motions](Building-Custom-Motions.md)**: Create custom motions in minutes
- **[Pipeline Architecture](Pipeline-Architecture.md)**: Deep dive into collectors, extractors, filters, and more

### Reference
- **[Configuration](Configuration.md)**: All options explained
- **[API Reference](API-Reference.md)**: Complete module and motion_state reference
- **[Debugging](Debugging.md)**: Tips for troubleshooting

---

## Philosophy

SmartMotion is built on three principles:

1. **Composability.** Every piece should work with every other piece. Operators compose with motions. Actions compose with each other. Modules compose into pipelines.

2. **Extensibility.** The architecture that powers built-in motions is the same architecture available to you. No hidden magic.

3. **Native Feel.** Motions should feel like Vim, not fight against it. Operator-pending mode works. Repeat with `.` works. Flow state makes chaining feel instant.

---

## Contributing

SmartMotion is open source under GPL-3.0. Contributions welcome!

- [GitHub Repository](https://github.com/FluxxField/smart-motion.nvim)
- [Report Issues](https://github.com/FluxxField/smart-motion.nvim/issues)

---

*Built by [FluxxField](https://github.com/FluxxField)*
