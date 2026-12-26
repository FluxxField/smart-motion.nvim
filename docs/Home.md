# SmartMotion.nvim

**Look at a word, press the key you already know, press the label. Done.**

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

You always know where you want to go, because you are looking at it. Vim makes you turn that into a count, a search or a row of `w`s. SmartMotion puts a label on every place a key can take you, so you only read the label and press it.

- **The keys are Vim's.** `w`, `j`, `f`, `dw`, `ci(`, `cs(`. There is no extra jump key to learn.
- **Operators come for free.** Turn on `w` and turn on `d`, and `dw` has labels. So does every other pair of the two.
- **Every motion is made of parts.** Change one part, or put your own motion together in a few lines.

New here? [Quick Start](Quick-Start.md) gets you going, and [Why SmartMotion?](Why-SmartMotion.md) helps you decide if it is for you.

---

## A Look Around

### Search

`s`, and type what you see. `S` forgives gaps, so `fn` finds `function`. `/` gets labels too.

![Labels while you type a search](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/search.svg)

### In Every Window

Searches, functions, diagnostics, git changes, the quickfix list and marks have labels in all the windows you can see.

![Labels in every window](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/windows.svg)

### Brackets, Quotes and Tags

`ds`, `cs`, `ys`, and text objects like `di(` and `ca"`, for every pair on the screen and not only the one you are in.

![cs( labels every pair of parentheses](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/change-pair.svg)

### Functions, Classes and Arguments

`daf`, `cif`, `yac`, `daa`, and `saa` to swap two arguments.

![saa swaps two arguments](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/swap-arguments.svg)

### Several at Once

After you pick one, `*` picks more, and `+`, `v` and `;` make it bigger.

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

### Without Learning It All First

Stop halfway, and SmartMotion shows which keys can come next. `g/` searches every key it has.

![di shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

---

## How It Works

Every key is a list of small parts. This is `dw` and a label, one part at a time:

![dw, one part at a time](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/parts.svg)

Change one part and you have another motion. This is `w`, but in both directions:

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
