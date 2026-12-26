# Migration Guide

Coming from another motion plugin? This guide maps familiar keybindings to their SmartMotion equivalents and highlights what's new.

---

## From flash.nvim

### Keybinding Map

| flash.nvim | SmartMotion | Notes |
|------------|-------------|-------|
| `s` (search) | `s` (live search) | Same key, same concept. SmartMotion adds label conflict avoidance. |
| `S` (treesitter search) | `R` (treesitter search) | SmartMotion uses two-phase selection: pick match, then pick scope. |
| `r` (remote) | `rdw`, `rdl`, `ryw`, `ryl` | SmartMotion has separate keys to delete or yank a word or line somewhere else on screen. |
| `f`/`F` | `f`/`F` | SmartMotion uses 2-char find (like leap) instead of 1-char. |
| `t`/`T` | `t`/`T` | SmartMotion uses 2-char till instead of 1-char. |
| `/` search labels | `/` search labels | Same. Toggle with `<C-s>` during search. |

### What's Different

**Operators.** Flash has partial operator support. SmartMotion builds every operator and motion combination for you. Enable `words`, `delete`, `yank`, `change`, and you get `dw`, `db`, `de`, `dge`, `yw`, `yb`, `cw`, `cb`, etc. without mapping any of them yourself.

**f/F/t/T.** Flash keeps these as native 1-character motions with labels. SmartMotion changes them to 2-character searches (like leap). This gives more precise targeting but requires an extra character. If you want one character, change the extractor (the part that reads what you type):

```lua
presets = {
  search = {
    f = { extractor = "text_search_1_char" },
    F = { extractor = "text_search_1_char" },
    t = { extractor = "text_search_1_char_until" },
    T = { extractor = "text_search_1_char_until" },
  },
}
```

Or keep using flash for these keys, and turn SmartMotion's off:

```lua
presets = {
  search = {
    f = false,
    F = false,
    t = false,
    T = false,
  },
}
```

SmartMotion still maps `;` and `,` even then. Set flash's maps for those two keys after you call SmartMotion's setup.

**Treesitter search.** Flash labels all ancestor nodes of all matches at once. SmartMotion uses two phases: first pick which match, then pick the scope. With many matches, SmartMotion's approach avoids flooding the screen with labels. With few matches, Flash's single step can be faster.

**Text objects.** Flash doesn't have pipeline-based text objects. SmartMotion's `af`, `if`, `ac`, `ic`, `aa`, `ia` work with any vim operator (`daf`, `gqaf`, `=if`, `>ac`) and show labels so you can pick which function/class/argument to act on.

### Recommended Config for Flash Users

```lua
presets = {
  words = true,
  lines = true,
  search = true,
  delete = true,
  yank = true,
  change = true,
  paste = true,
  treesitter = true,
  diagnostics = true,
  misc = true,
}
```

This gives you everything flash offered plus composable operators, text objects, flow state, history, and pins.

---

## From leap.nvim

### Keybinding Map

| leap.nvim | SmartMotion | Notes |
|-----------|-------------|-------|
| `s` (2-char search forward) | `s` (live search) | SmartMotion's `s` is incremental: labels update as you type, not after 2 chars. |
| `S` (2-char search backward) | `s` handles both directions | SmartMotion shows matches in all directions. In SmartMotion, `S` is fuzzy search. |
| `gs` (cross-window) | `s` with multi-window | SmartMotion's search looks in all visible windows by default. `gs` selects from one word to another. |
| `x`/`X` (operator-pending) | `ds`, `ys`, `cs` | SmartMotion combines operators with motions instead. |

### What's Different

**Search model.** Leap waits for exactly 2 characters, then shows labels. SmartMotion's `s` shows labels incrementally as you type. You can type 1, 2, 3, or more characters. The labeled matches narrow down with each keystroke. Both approaches work. Leap is more predictable (always 2 chars). SmartMotion is more flexible.

![Labels while you type a search](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/search.svg)

**2-char search is still available.** SmartMotion's `f`/`F` work as 2-character find (forward/backward), similar to leap's `s`/`S` but they only search the cursor line by default. To make them search more lines:

```lua
presets = {
  search = {
    f = { filter = "filter_words_after_cursor" },
    F = { filter = "filter_words_before_cursor" },
  },
}
```

**Operators.** Leap has `x`/`X` in operator-pending mode. SmartMotion combines operators and motions for you. With the `delete` preset on, `dw` works if `words` is on too, `dj` works with `lines`, and `df` works with `search`. You don't need separate operator-pending keys.

**Everything else is new.** Treesitter text objects, flow state, history/pins, fuzzy search, argument swap, incremental select, multi-cursor. These don't have leap equivalents.

### Recommended Config for Leap Users

```lua
presets = {
  words = true,
  lines = true,
  search = true,
  delete = true,
  yank = true,
  change = true,
  treesitter = true,
  misc = true,
}
```

---

## From hop.nvim

### Keybinding Map

| hop.nvim | SmartMotion | Notes |
|----------|-------------|-------|
| `HopWord` | `w` (forward), `b` (backward) | SmartMotion has one key for each direction. |
| `HopLine` | `j` (down), `k` (up) | SmartMotion has one key for each direction. |
| `HopChar1` | `f`/`F` | SmartMotion uses 2-char find instead of 1-char. |
| `HopChar2` | `f`/`F` | Same concept, 2-char forward/backward find. |
| `HopPattern` | `s` | SmartMotion's live search with incremental labels. |
| `HopAnywhere` | `s` with multi-window | `s` searches across all visible windows by default. |

### What's Different

**Direction.** Hop shows labels in all directions for word/line jumping. SmartMotion uses separate keys: `w`/`e` forward, `b`/`ge` backward, `j` down, `k` up. These keys work like Vim's own, and you have fewer labels to look through.

![w labels every word, and pressing a label takes you to that word](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/jump-word.svg)

**Everything is opt-in.** Hop overrides specific keys. SmartMotion uses a preset system. Enable `words = true` and you get `w`, `b`, `e`, `ge`. If you want to keep Vim's own `e`, set `words = { e = false }`.

**Operators.** Hop doesn't have composable operators. SmartMotion gives you `dw`, `yw`, `cw`, `ds`, `df`, and more than 50 other combinations when you turn on a few presets.

**The rest is new.** Treesitter, text objects, flow state, fuzzy search, history/pins, multi-cursor. None of these exist in hop.

### Recommended Config for Hop Users

```lua
presets = {
  words = true,
  lines = true,
  search = true,
  treesitter = true,
  diagnostics = true,
  misc = true,
}
```

Start without operators (`delete`, `yank`, `change`) if you want to ease in. Add them when you're comfortable.

---

## From mini.jump / mini.jump2d

### Keybinding Map

| mini.jump | SmartMotion | Notes |
|-----------|-------------|-------|
| `f`/`F`/`t`/`T` (enhanced) | `f`/`F`/`t`/`T` | SmartMotion uses 2-char versions with labels. |
| `MiniJump2d.start()` | `w`, `s`, `]]`, etc. | SmartMotion has a separate motion for each job instead of one general command. |

### What's Different

**Scope.** mini.jump enhances native f/F/t/T. mini.jump2d adds label jumping. SmartMotion replaces both and adds treesitter, operators, text objects, history, and more.

**Ecosystem.** If you use mini.ai for text objects, SmartMotion's `af`/`if`/`ac`/`ic`/`aa`/`ia` can replace it. If you use mini.surround, SmartMotion's `surround = true` preset provides `ds`, `cs`, `ys`, and visual `S` with hint labels on all matching pairs.

### Recommended Config for mini.jump Users

```lua
presets = {
  words = true,
  lines = true,
  search = true,
  treesitter = true,
  misc = true,
}
```

---

## From nvim-surround

### Keybinding Map

| nvim-surround | SmartMotion | Notes |
|---------------|-------------|-------|
| `ds)` (delete surround) | `ds)` + label, or `ds))` | Labels on all matching pairs. Pressing `)` again, or Enter, takes the pair around the cursor. |
| `cs)]` (change surround) | `cs)]` | The keys are the same for the pair around the cursor. Labels show after `cs)`, so you can pick any other pair. |
| `dst` (delete tag) | `dst` + label, or `dstt` | Labels on all tag pairs on screen. |
| `cst` (change tag) | `cst` | Pick the tag → name deleted → insert mode with live sync to closing tag. |
| `dsf` (unwrap function) | `dsf` + label, or `dsff` | Labels on all function calls on screen. |
| `csf` (change function) | `csf` | Pick the call → name deleted → insert mode at name position. |
| `ysiw)` (add surround) | `ysiw)` | The keys are the same for the word under the cursor. Labels show after `ysiw`, so you can pick any other word. |
| `ysiwt` + tag name | `ysiw<CR>t` + tag name | `t` can be one of the labels, so press Enter or a label before `t`. |
| `yss)` (the line) | `yss)` | Same key sequence. |
| `ys$)`, `ysiW)`, `ysip)` | the same | Vim's own motions work. |
| `S` in visual | `S` in visual | Same key. Select text, press `S`, type the delimiter. |
| `dsq`, `dsb`, `dsB` | the same + label, or `dsqq` | `q` is any quote, `b` is `(` and `B` is `{`. |
| `dsr`, `dsa`, `dss` | none | Use `ds[` and `ds<`. There is no alias for "any pair". |
| `yS`, `ySS`, `gS`, `cS` | none | Select lines with `V` and use `S` to get the delimiters on lines of their own. |
| `<C-g>s` in insert mode | none | |

### What's Different

**Hint labels on everything.** nvim-surround acts on the nearest pair. SmartMotion shows hint labels on ALL matching pairs in the viewport and lets you pick which one. You don't have to count or move to the right pair first.

![cs( labels every pair of parentheses](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/change-pair.svg)

**The pair you are in needs no label.** `cs)]` and `ysiw)` work like in nvim-surround: a delimiter typed instead of a label means the pair or word at the cursor. Only `ds` needs one more key, because you don't type anything else after the pair: `ds))`, or `ds)` and then Enter. For another pair on screen, type its label in between: `cs)` + label + `]`.

**Add surround uses motions.** nvim-surround's `ys{motion}{char}` uses native vim motions. SmartMotion's `ys` shows hint labels for SmartMotion's own motions and text objects, and leaves the others to Vim. For example, `ysaw` shows word targets. Pick one, then press `)` to wrap it in parentheses.

**Standalone operations.** SmartMotion adds `gza` (add surround to a word target), `gzp` (put the pair last removed by `ds` around a target), and visual `S`. These don't have direct nvim-surround equivalents.

**Tags and function calls.** `dst` and `dsf` work the same way as nvim-surround (and you also pick the target by its label). However, `cst` and `csf` work differently: nvim-surround uses a command-line prompt to read the new name, while SmartMotion deletes the name and enters insert mode in-place. For `cst`, as you type in the opening tag, the closing tag mirrors your input in real-time (multi-cursor style). For `csf`, the function name is deleted and you type the replacement directly at the name position. SmartMotion also adds `dsq`/`csq` for targeting any quote type (`"`, `'`, `` ` ``) without specifying which one.

**Configurable padding.** SmartMotion's `surround_pad` option controls whether added pairs include inner spaces (e.g., `( foo )` vs `(foo)`).

### Recommended Config for nvim-surround Users

```lua
presets = {
  words = true,
  search = true,
  delete = true,
  yank = true,
  change = true,
  treesitter = true,
  surround = true,
}
```

This gives you all surround operations plus composable operators and treesitter text objects.

---

## General Tips

### Start Small

You don't have to enable everything at once. A good starting point:

```lua
presets = {
  search = true,       -- s, S, f, F, t, T
  treesitter = true,   -- ]], [[, af, if, etc.
}
```

Add more presets as you get comfortable.

### Keep Native Keys You Like

Disable specific keys within a preset:

```lua
presets = {
  words = {
    e = false,   -- keep native e
    ge = false,  -- keep native ge
  },
  search = {
    s = false,   -- keep native s (substitute)
  },
}
```

### Operator Composition

The biggest change in how you think: you don't map `dw` yourself. You enable `delete = true` and `words = true`, and `dw` works. Every other combination works the same way: turn on the operator's preset and the motion's preset, and SmartMotion puts them together.

![dw labels every word, and pressing a word's label deletes that word](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

SmartMotion passes keys it doesn't know on to Vim, so `d$`, `d0`, `dG` and `daw` all still work.

### Flow State

After any motion, press another motion key within 300ms and you move right away, without labels. (Searches still show labels, and a count like `3w` moves that far.) This makes moving through code fast: when you press `w w w w`, you keep moving instead of picking a label each time.

Habits like `ea`, `wx` and `jA` work as well. The exception is a letter that is showing as a label: `bi` can jump to the label `i` when you meant to insert. You can [keep a letter out of the labels](Advanced-Features.md#keys-that-arent-labels).

![After a label, w and j just move](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/flow.svg)

---

## Next Steps

-> **[Quick Start](Quick-Start.md)**: Installation and first use

-> **[Presets Guide](Presets.md)**: Full keybinding reference

-> **[Advanced Features](Advanced-Features.md)**: Flow state, multi-window, operator-pending mode
