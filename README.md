# SmartMotion.nvim

**Look at a word, press the key you already know, press the label. Done.**

![dw labels every word, and the label of a word deletes it](assets/delete-word.svg)

You always know where you want to go, because you are looking at it. Vim makes you turn that into a count, a search or a row of `w`s. SmartMotion puts a label on every place a key can take you, so you only read the label and press it.

- **The keys are Vim's.** `w`, `j`, `f`, `dw`, `ci(`, `cs(`. There is no extra jump key to learn.
- **Operators come for free.** Turn on `w` and turn on `d`, and `dw` has labels. So does every other pair of the two.
- **Every motion is made of parts.** Change one part, or put your own motion together in a few lines.

It can stand in for flash, leap or hop, nvim-surround, harpoon and nvim-treesitter-textobjects.

## Install

Needs Neovim 0.13 or newer. With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "FluxxField/smart-motion.nvim",
  ---@module "smart-motion"
  ---@type SmartMotionConfig
  opts = {
    presets = {
      words = true,  -- w b e ge
      delete = true, -- d with any motion
      change = true, -- c with any motion
      yank = true,   -- y with any motion
    },
  },
}
```

Nothing is on until you ask for it, so your other keys stay as they are. These four are a good first day. Add more from [the list of presets](#presets) when you miss something.

The two `---@` lines are for your editor: with [lazydev.nvim](https://github.com/folke/lazydev.nvim) it completes the settings and marks mistakes.

## The first five minutes

| Press | What happens |
|-------|--------------|
| `w` and a label | You are at that word. |
| `dw` and a label | That word is deleted, wherever it is on the screen. |
| `dww` | The word you are on. Press the motion key twice for *here*. |
| `cw` and a label | Change that word. |
| `<Esc>` | Never mind. |

What you know from Vim goes on working:

| Press | What happens |
|-------|--------------|
| `d3w`, `3j` | A count needs no labels. |
| `d$`, `dG`, `diw` | Keys that SmartMotion does not have go to Vim. |
| `.` | Repeats the last change. |
| `"ayw` | Registers work as always. |
| `>j`, `gUw`, `=]]`, `gqj` | So do Vim's other operators, from the cursor to the label. |

## Labels only when you want them

Labels are great for a word across the screen, and in the way for the next one. SmartMotion does not make you choose. The key you press after a motion says what you meant:

| Press | What you meant |
|-------|----------------|
| `w` and a label | That word, over there. |
| `w` `w` `w`, or hold `w` | Just walking, like Vim's own `w`. |
| `eaing`, `wx`, `jA;` | A quick edit. A key that is no label goes on from the next word or line, as in Vim. |

The walking part is called **flow state**. You can aim first, and then walk the rest:

![After a label, w and j just move](assets/flow.svg)

The idea is simple: while you keep moving, SmartMotion skips the labels and takes the next target. Keep moving means within 300ms of your last motion, whichever key that was. So you can hold `w` and it works like in Vim, `w`, `j` and `b` are one walk, and a pause brings the labels back. Operators always show their labels, so flow can move you, but never delete something you did not pick. [More about flow state](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features#flow-state).

What still differs from Vim: a key that is a label picks its label. Right after a first `b`, the `i` of `bi` does. [How to free a key](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features#keys-that-are-no-label).

## What else it can do

### Search by typing what you see

`s` and a few letters. The matches get labels while you type, in every window, and a label is never a letter that could come next. `S` does the same but forgives gaps: `fn` finds `function`.

![Labels while you type a search](assets/search.svg)

### Brackets, quotes and tags, from anywhere

`ds`, `cs` and `ys` work as you know them from surround plugins. The difference is that you do not have to be there: every pair on the screen gets a label. The same goes for `di(`, `ca"`, `yit` and the rest.

![cs( labels every pair of parentheses](assets/change-pair.svg)

For the pair you are in, just type on: `cs(]`, `ds((`, `ci((`.

### Functions, classes and arguments

`af`, `if`, `ac`, `ic`, `aa` and `ia` are text objects that know your language, and they get labels too. `]]` goes to a function, `saa` swaps two arguments, and `gS` selects the syntax around the cursor.

![daf labels every function](assets/delete-function.svg)

### Several at once

After you pick one, `*` lets you pick more. `+` and `-` add the next or the previous one, `v` grows to another label, and `;` grows to the syntax around it.

![Quotes around three words with one command](assets/several-words.svg)

### You do not have to remember all this

Stop halfway, and SmartMotion shows which keys can come next. `g/` searches every key it has, by what it does.

![di shows the text objects](assets/next-keys.svg)

There is more: a history of the places you went to (`g.`), pins for the files you work in (`g1` to `g9`), git changes and diagnostics as targets, and lists of targets in Telescope, fzf-lua, snacks or the quickfix window. The [Presets guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Presets) shows all of it.

## Presets

Each one is a group of keys. Set it to `true` for all of them.

| Preset | Keys | For |
|--------|------|-----|
| `words` | `w` `b` `e` `ge` | Words |
| `lines` | `j` `k` | Lines |
| `search` | `s` `S` `f` `F` `t` `T` `;` `,` `gs` | Text you type |
| `delete` | `d` `rdw` `rdl` | Deleting, also without moving (`r`) |
| `change` | `c` | Changing |
| `yank` | `y` `ryw` `ryl` | Yanking, also without moving |
| `paste` | `p` `P` | Pasting at a label |
| `surround` | `ds` `cs` `ys` `gza` `gzp` `S`, and `i(` `a"` `iq` `it`... | Brackets, quotes, tags, calls |
| `treesitter` | `]]` `[[` `]c` `[c` `]b` `[b` `af` `if` `ac` `ic` `aa` `ia` `fn` `saa` `gS` `R` | Functions, classes, arguments, blocks |
| `objects` | `ii` `id` `iu` `ik` `iv` `ig`, and with `a` | Indentation, number, URL, key, value, file |
| `subwords` | `]w` `[w` `iS` `aS` | Parts of names, like `Name` in `getName` |
| `diagnostics` | `]d` `[d` `]e` `[e` | Diagnostics and errors |
| `git` | `]g` `[g` | Changed lines |
| `quickfix` | `]q` `[q` `]l` `[l` | Quickfix and location list |
| `marks` | `g'` `gm` | Marks |
| `misc` | `g/` `g.` `g0` to `g9` `gp` `gP` `gA` to `gZ` `gmd` `gmy` `gQ` `gT` | Key search, history, pins, several at once, lists |

Leave keys out, or change them:

```lua
presets = {
  -- only w and b
  words = { e = false, ge = false },
  -- f reads one character, as in Vim
  search = { f = { extractor = "text_search_1_char" } },
}
```

## How it works

This is what happens when you press `dw` and a label:

![dw, one part at a time](assets/parts.svg)

Every key of SmartMotion is a list of such parts, and each part does one small thing. That is why `d` works with a motion it has never heard of, and why your own motions are as good as the built-in ones:

```lua
-- ]t goes to a TODO or FIXME further down. d]t, y]t and >]t work too.
require("smart-motion").motions.register("]t", {
  collector = "patterns",
  extractor = "pass_through",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump",
  options = { patterns = { "TODO", "FIXME" } },
  composable = true,
  map = true,
  modes = { "n", "x", "o" },
})
```

The nice part is that you can swap one part and leave the rest alone. Start from `w`, and:

| Change | And you have |
|--------|--------------|
| the filter to `filter_words_before_cursor` | `b` |
| the filter to `filter_words_around_cursor` | words in both directions |
| the extractor to `lines`, with `filter_lines_after_cursor` | `j` |
| the action to `remote_delete` | delete a word without leaving your place |
| the visualizer to `picker` or `quickfix` | a list in place of labels |

[Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Recipes) goes through this step by step, and [Build your own motions](https://github.com/FluxxField/smart-motion.nvim/wiki/Building-Custom-Motions) lists every part there is.

## Settings

The defaults are meant to be fine. These are the ones people change:

```lua
opts = {
  keys = "fjdksleirughtynm",       -- the letters for labels, the best ones first
  highlight = {
    hint = { fg = "#ff2fd0" },     -- the colour of a label
  },
  dim_background = true,           -- grey out everything that is not a target
  auto_select_target = false,      -- go at once when there is only one target
  count_behavior = "target",       -- "native" leaves 3w and d3w to Vim
  native_search = true,            -- labels in / and ? (<C-s> turns them off while you search)
  key_help_delay_ms = 500,         -- when to show the next keys, false for never
  presets = {},
}
```

All of them are in [Configuration](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration).

## Is it for you?

SmartMotion does a lot, and it takes over keys you use all day. That is the point, and also the best reason to pick something smaller:

- [leap.nvim](https://codeberg.org/andyg/leap.nvim) if you want one very polished way to jump: two characters and a label.
- [flash.nvim](https://github.com/folke/flash.nvim) if you want labels in your searches and `f` `t`, from a plugin that many people use.
- [hop.nvim](https://github.com/smoka7/hop.nvim) if you want labels on words and lines, and nothing else.

SmartMotion would not exist without them. Pick it when you want labels on *every* motion, with every operator, from one plugin that you can change. [Why SmartMotion](https://github.com/FluxxField/smart-motion.nvim/wiki/Why-SmartMotion) compares them in detail, and the [Migration guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Migration) shows how to bring your keys along.

## Documentation

| | |
|---|---|
| Start | [Quick start](https://github.com/FluxxField/smart-motion.nvim/wiki/Quick-Start), [Migration](https://github.com/FluxxField/smart-motion.nvim/wiki/Migration) |
| Use | [Presets](https://github.com/FluxxField/smart-motion.nvim/wiki/Presets), [Advanced features](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features), [Configuration](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration) |
| Change | [Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Recipes), [Advanced recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Recipes) |
| Build | [Your own motions](https://github.com/FluxxField/smart-motion.nvim/wiki/Building-Custom-Motions), [How the parts work](https://github.com/FluxxField/smart-motion.nvim/wiki/Pipeline-Architecture), [API](https://github.com/FluxxField/smart-motion.nvim/wiki/API-Reference), [Debugging](https://github.com/FluxxField/smart-motion.nvim/wiki/Debugging) |

The pictures on this page are drawn by `scripts/pictures.lua`, which runs the plugin and records the screen.

## License

Copyright (C) 2025 [FluxxField](https://github.com/FluxxField). Free software under the [GNU General Public License](LICENSE), version 3 or any later version.
