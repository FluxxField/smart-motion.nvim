# SmartMotion.nvim

**Look at a word, press the key you already know, press the label. Done.**

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

You always know where you want to go, because you are looking at it. In Vim, you then have to count lines, search, or press `w` until you are there. SmartMotion puts a label on every place a key can take you. You read the label, press it, and you are there.

- **The keys are Vim's.** `w`, `j`, `f`, `dw`, `ci(`, `cs(`. There is no extra jump key to learn.
- **Every operator works with every motion.** Turn on `w` and `d`, and `dw` shows labels too. You do not have to set up each combination.
- **Every motion is made of small parts.** You can swap a part, or build your own motion in a few lines.

New here? Start with the [Quick Start](Quick-Start.md), and [Why SmartMotion?](Why-SmartMotion.md) helps you decide if it is for you.

---

## A Look Around

### Search

Press `s` and type what you see. `S` is a fuzzy search, so `fn` finds `function`. Vim's own `/` shows labels too.

![Labels while you type a search](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/search.svg)

### In Every Window

Searches, functions, diagnostics, git changes, the quickfix list and marks have labels in all the windows you can see.

![Labels in every window](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/windows.svg)

### Brackets, Quotes and Tags

`ds`, `cs`, `ys`, and text objects like `di(` and `ca"` work on every pair on the screen, not only on the one your cursor is in.

![cs( labels every pair of parentheses](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/change-pair.svg)

### Functions, Classes and Arguments

`daf` deletes a function, `cif` changes the inside of one, `yac` yanks a class, `daa` deletes an argument, and `saa` swaps two arguments.

![saa swaps two arguments](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/swap-arguments.svg)

### Several at Once

After you pick a target, press `*` to pick more of them, or `+`, `v` or `;` to make it bigger.

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

### Without Learning It All First

Stop halfway through a key combo, and SmartMotion shows which keys can come next. Press `g/` to search all of its keys.

![di shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

---

## How It Works

Every key is a list of small parts. This is what each part does when you press `dw` and a label:

![dw, one part at a time](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/parts.svg)

Change one part, and you get a different motion. This one is like `w`, but it looks in both directions:

```lua
require("smart-motion").motions.register("<leader>w", {
  collector = "lines",                     -- where to look
  extractor = "words",                     -- what to look for
  filter = "filter_words_around_cursor",   -- which ones count
  visualizer = "hint_start",               -- how to show them
  action = "jump",                         -- what to do with the one you pick
  composable = true,                       -- d, y, c and the others can use it
  map = true,
  modes = { "n", "x", "o" },
})
```

The built-in keys are written the same way. [Build Your Own Motions](Building-Custom-Motions.md) starts from here.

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

## Contributing

SmartMotion is open source under GPL-3.0. Contributions welcome!

- [GitHub Repository](https://github.com/FluxxField/smart-motion.nvim)
- [Report Issues](https://github.com/FluxxField/smart-motion.nvim/issues)

---

*Built by [FluxxField](https://github.com/FluxxField)*
