# SmartMotion.nvim

**Look at a word, press the key you already know, press the label. Done.**

![dw labels every word, and the label of a word deletes it](assets/delete-word.svg)

You always know where you want to go, because you are looking at it. In Vim, you then have to count lines, search, or press `w` until you are there. SmartMotion puts a label on every place a key can take you. You read the label, press it, and you are there.

- **The keys are Vim's.** `w`, `j`, `f`, `dw`, `ci(`, `cs(`. There is no extra jump key to learn.
- **Every operator works with every motion.** Turn on `w` and `d`, and `dw` shows labels too. You do not have to set up each combination.
- **Every motion is made of small parts.** You can swap a part, or build your own motion in a few lines.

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

SmartMotion only changes the keys of the presets you turn on. These four are a good start, and you can add more from [the list of presets](#presets) later.

The two `---@` lines are optional. If you use [lazydev.nvim](https://github.com/folke/lazydev.nvim), they let Neovim complete the settings and point out mistakes.

## The first five minutes

| Press | What happens |
|-------|--------------|
| `w`, then a label | You jump to that word. |
| `dw`, then a label | That word is deleted, wherever it is on the screen. |
| `cw`, then a label | That word is deleted, and you can type a new one. |
| `dww`, `cww` | Same, but for the word you are on. Press the last key twice instead of picking a label. |
| `<Esc>` | The labels go away and nothing changes. |

The rest of Vim keeps working:

| Press | What happens |
|-------|--------------|
| `d3w`, `3j` | You can use a count. It works right away, without labels. |
| `d$`, `dG`, `diw` | SmartMotion leaves these to Vim. |
| `.` | It repeats the last change. |
| `"ayw` | Registers work as usual. |
| `>j`, `gUw`, `=]]`, `gqj` | Vim's other operators show labels too, and act on the text from the cursor to the label. |

## Labels only when you want them

Labels are great for reaching a word across the screen, but they get in the way when you only want the next one. SmartMotion gives you both. What happens depends on the key you press after a motion:

| Press | What happens |
|-------|--------------|
| `w`, then a label | You jump to that word. |
| `w` `w` `w`, or hold `w` | You move word by word, like in Vim. Only the first press shows labels. |
| `ea`, `wx`, `jA` | They work like in Vim. If a key isn't one of the labels, SmartMotion moves to the closest target and lets Vim handle the key. |

Moving without labels is called **flow state**. You can jump to a label first, and then keep moving from there:

![After a label, w and j just move](assets/flow.svg)

The idea is simple: while you keep moving, SmartMotion skips the labels and takes the next target. So you can hold `w` and it works like in Vim. "Keep moving" means that you press the next motion within 300ms of the last one. It can be a different motion, so you can mix `w`, `j` and `b`. Pause for longer, and the next motion shows labels again. Operators like `dw` always show their labels, so you never delete something you did not pick. [More about flow state](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features#flow-state).

One thing still differs from Vim. When a letter is showing as a label, pressing it jumps there, so `bi` can jump to the label `i` when you meant to insert. You can [keep a letter out of the labels](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features#keys-that-arent-labels).

## What else it can do

### Search by typing what you see

Press `s` and type a few letters. The matches get labels while you type, in every window. A label is never a letter that could come next in your search, so you can always keep typing. `S` is a fuzzy search: `fn` finds `function`.

![Labels while you type a search](assets/search.svg)

### Brackets, quotes and tags, from anywhere

`ds`, `cs` and `ys` work as you know them from surround plugins. The difference is that you do not have to be there: every pair on the screen gets a label. The same goes for `di(`, `ca"`, `yit` and the rest.

![cs( labels every pair of parentheses](assets/change-pair.svg)

For the pair your cursor is in, you do not need a label. `cs(]` turns the parentheses around you into brackets, `ds((` removes them, and `ci((` changes the text inside.

### Functions, classes and arguments

`af`, `if`, `ac`, `ic`, `aa` and `ia` are text objects that know your language, and they get labels too. `]]` goes to a function, `saa` swaps two arguments, and `gS` selects the syntax around the cursor.

![daf labels every function](assets/delete-function.svg)

### Several at once

After you pick a target, press `*` to pick more of them. Or make your target bigger: `+` and `-` add the next or the previous one, `v` extends it to another label, and `;` extends it to the syntax around it.

![Quotes around three words with one command](assets/several-words.svg)

### You do not have to remember all this

Stop halfway through a key combo, and SmartMotion shows which keys can come next. Press `g/` to search all of its keys by what they do.

![di shows the text objects](assets/next-keys.svg)

There is more: a history of the places you went to (`g.`), pins for the files you work in (`g1` to `g9`), git changes and diagnostics as targets, and lists of targets in Telescope, fzf-lua, snacks or the quickfix window. The [Presets guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Presets) shows all of it.

## Presets

A preset is a group of keys. Set it to `true` to turn on all of its keys.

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

You can leave keys out, or change how they work:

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

Every key of SmartMotion is a list of parts like these, and each part does one small thing. The motions you write yourself are made the same way, so they work with `d`, `y` and the other operators too:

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

You can also swap one part and keep the rest. For example, start with `w`:

| Change | And you get |
|--------|--------------|
| the filter to `filter_words_before_cursor` | `b` |
| the filter to `filter_words_around_cursor` | words in both directions |
| the extractor to `lines`, with `filter_lines_after_cursor` | `j` |
| the action to `remote_delete` | a key that deletes a word while your cursor stays where it is |
| the visualizer to `picker` or `quickfix` | a list instead of labels |

[Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Recipes) goes through this step by step, and [Build your own motions](https://github.com/FluxxField/smart-motion.nvim/wiki/Building-Custom-Motions) lists every part there is.

## Settings

The defaults should work for most people. These are the settings you are most likely to change:

```lua
opts = {
  keys = "fjdksleirughtynm",       -- the letters for labels, the best ones first
  highlight = {
    hint = { fg = "#ff2fd0" },     -- the colour of a label
  },
  dim_background = true,           -- grey out everything that is not a target
  auto_select_target = false,      -- jump right away when there is only one target
  count_behavior = "target",       -- "native" lets Vim handle 3w and d3w
  native_search = true,            -- labels in / and ? (<C-s> turns them off while you search)
  key_help_delay_ms = 500,         -- when to show the next keys, false for never
  presets = {},
}
```

All of them are in [Configuration](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration).

## Is it for you?

SmartMotion does a lot, and it changes keys you use all day. If you want something smaller, try one of these:

- [leap.nvim](https://codeberg.org/andyg/leap.nvim) if you want one very polished way to jump: two characters and a label.
- [flash.nvim](https://github.com/folke/flash.nvim) if you want labels in your searches and `f` `t`, from a plugin that many people use.
- [hop.nvim](https://github.com/smoka7/hop.nvim) if you want labels on words and lines, and nothing else.

SmartMotion would not exist without them. Pick it when you want labels on *every* motion, with every operator, from one plugin that you can change. [Why SmartMotion](https://github.com/FluxxField/smart-motion.nvim/wiki/Why-SmartMotion) compares them in detail, and the [Migration guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Migration) shows how to move your keys over.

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
