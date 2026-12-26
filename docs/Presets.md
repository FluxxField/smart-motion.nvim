# Presets Guide

SmartMotion ships with **16 presets** containing **175+ keybindings**. Each preset is a logical group of related motions. Enable what you need, disable what you don't.

> **Every preset can be customized.** Want to make `f` single-char? Words bidirectional? Search line-constrained? See the [Recipes](Recipes.md) guide for practical examples.

---

## Quick Reference

| Preset | Keys | Description |
|--------|------|-------------|
| `words` | `w` `b` `e` `ge` | Word navigation |
| `lines` | `j` `k` | Line navigation |
| `search` | `s` `S` `f` `F` `t` `T` `;` `,` `gs` | Search and find |
| `delete` | `d` `rdw` `rdl` | Delete operations |
| `yank` | `y` `ryw` `ryl` | Yank operations |
| `change` | `c` | Change operations |
| `paste` | `p` `P` | Paste operations |
| `objects` | `ii`/`ai` `id`/`ad` `iu`/`au` `ik`/`ak` `iv`/`av` `ig`/`ag` | Text objects: indentation, number, URL, key, value, file |
| `subwords` | `]w` `[w` `iS`/`aS` | Parts of names like `getUserName` and `user_name` |
| `treesitter` | `]]` `[[` `]c` `[c` `]b` `[b` `af` `if` `ac` `ic` `aa` `ia` `fn` `saa` `gS` `R` | Syntax-aware motions |
| `diagnostics` | `]d` `[d` `]e` `[e` | LSP diagnostic navigation |
| `git` | `]g` `[g` | Git hunk navigation |
| `quickfix` | `]q` `[q` `]l` `[l` | Quickfix/location list |
| `marks` | `g'` `gm` | Mark navigation and setting |
| `surround` | `i(`/`a(` `i{`/`a{` `i[`/`a[` `i<`/`a<` `i"`/`a"` `i'`/`a'` `` i` ``/`` a` `` `iq`/`aq` `it`/`at` `ds` `cs` `ys` `gza` `gzp` `S` | Pair text objects, tags, quotes, function calls, and surround operators |
| `misc` | `g/` `g.` `g0` `g1`-`g9` `gp` `gp1`-`gp9` `gP` `gA`-`gZ` `gmd` `gmy` `gQ` `gT` | Key list, history, pins, multi-cursor, and lists |

---

## words

Navigate by words with home-row hints.

| Key | Modes | What it does |
|-----|-------|--------------|
| `w` | n, v, o | Jump to **start** of word **after** cursor |
| `b` | n, v, o | Jump to **start** of word **before** cursor |
| `e` | n, v, o | Jump to **end** of word **after** cursor |
| `ge` | n, v, o | Jump to **end** of word **before** cursor |

**Example workflow:**
```
Press w → labels appear on all words ahead → press 'f' → cursor jumps to that word
```

![w labels every word, and a label takes you there](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/jump-word.svg)

**Works with operators:**
```
>w     indent from cursor to labeled word
gUw    uppercase from cursor to labeled word
dw     delete the labeled word
```

> **Labels and counts:** `dw`, `yw` and `cw` with a label act on that word only. With a count (`d3w`) they cover the same text as in Vim. Other operators, like `>w` and `gUw`, run from the cursor up to the labeled word.

---

## lines

Navigate by lines.

| Key | Modes | What it does |
|-----|-------|--------------|
| `j` | n, v, o | Jump to line **after** cursor |
| `k` | n, v, o | Jump to line **before** cursor |

**Example workflow:**
```
Press j → labels appear on lines below → press 'a' → cursor jumps to that line
```

**Works with operators:**
```
=j     auto-indent from cursor to labeled line
gqj    format from cursor to labeled line
```

**Count prefix support:**
```
5j     jumps to the 5th line target below (no labels shown)
3k     jumps to the 3rd line target above
```

A count skips the label step and selects the Nth target. It also works with `w`, `b`, `e`, `ge`, `f`, `F`, `t`, `T`, and after operators (`3dw`, `d2t)`). This can be changed to native vim behavior via `count_behavior = "native"` in config. See **[Configuration](Configuration.md#count-behavior)**.

---

## search

Powerful search with multiple modes.

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `s` | n, o | Yes | **Live search**: labels update as you type |
| `S` | n, o | Yes | **Fuzzy search**: type "fn" to match "function" |
| `f` | n, o | Cursor line only | **2-char find** forward (like leap) |
| `F` | n, o | Cursor line only | **2-char find** backward |
| `t` | n, o | Cursor line only | **Till** character forward (cursor lands before match) |
| `T` | n, o | Cursor line only | **Till** character backward (cursor lands after match) |
| `;` | n, v, o | Yes | **Repeat** last f/F/t/T (same direction) |
| `,` | n, v, o | Yes | **Repeat** last f/F/t/T (reversed direction) |
| `gs` | n | Yes | **Visual select**: from one word to another, or several pieces |

### Live Search (`s`)

```
Press s → type "func" → labels appear on all "func" matches → press label → jump
```

Press a label as soon as you see it, you do not have to wait. A label is never a letter that could go on with your search, and it does not change when you stop typing. Backspace works. Press ESC to cancel.

![Labels while you type a search](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/search.svg)

### Fuzzy Search (`S`)

```
Press S → type "fn" → labels appear on "function", "filename", "find", etc.
```

Fuzzy matching uses word boundaries, camelCase, and consecutive character scoring.

### 2-Char Find (`f`/`F`)

```
Press f → type "th" → labels appear on all "th" matches ahead → press label → jump
```

Like leap.nvim's 2-character search.

### Till (`t`/`T`)

```
Press t → type ")" → pause briefly → press the label → cursor lands just BEFORE that ")"
```

### Visual Select (`gs`)

```
Press gs → pick first word → pick second word → any key to go on in visual mode
gs + label + label + d     → delete from one word to the other
gs + label + label + S + ) → wrap it
gs + label + Enter         → only the one word
gs + label + ; + ;         → the syntax around the word
```

Before the last key you can still grow the selection with the keys of [Target Expansion](#target-expansion). With `*` you pick several pieces. Visual mode can only select one, so there you press Enter and then `d`, `y`, `c` or `S`.

### Label Conflict Avoidance

When searching, labels are chosen to avoid ambiguity. If you're searching for "fu" and there's a match followed by "n", the label won't be "n", because that could be continuing your search.

---

## delete

Delete operations with visual feedback.

| Key | Modes | What it does |
|-----|-------|--------------|
| `d` | n | **Composable delete**: press `d` then any composable motion (jumps to target, deletes) |
| `rdw` | n | **Remote delete word**: delete a word without moving cursor |
| `rdl` | n | **Remote delete line**: delete a line without moving cursor |

### Composable Delete (`d`)

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

```
Press d → press w → labels appear on words → select target → cursor jumps there, word deleted
Press d → press ]] → labels appear on functions → select one → text from the cursor to it is deleted
Press d → press s → live search → type text → labels appear → select → text from the cursor to the end of the match is deleted (with `surround` on, ds deletes surrounding pairs instead)
```

Works with ANY composable SmartMotion motion (`w`, `b`, `e`, `j`, `k`, `s`, `S`, `f`, `F`, `t`, `T`). Unknown keys fall through to native vim (`d$`, `d0`, `dG` work as expected).

Registers and counts work as in Vim: `"add`, `"_dww`, `d3w`, `2d2w`.

### Repeating with `.`

`.` is Vim's own and repeats the last change, including changes made through labels:

| After | `.` does |
|-------|----------|
| `dww`, `dw` + label, `dj` + label | The same to the word or line under the cursor. Between words, the next word. |
| `dt)` + label, `d2t)` | Deletes up to the same numbered match, counted from the cursor. No match, no change. |
| `di(` + label | The same to the pair around the cursor, or else the next pair. |
| `cw`, `ct`, `ci(` + label | The same, and types the same text again. |

Changes to several targets at once, and ranges grown by hand, are not repeated. A count before `.` replaces the count of the change, so `2.` after `d3w` deletes two words.

### Repeat Motion Key (Quick Action)

When labels appear, pressing the motion key **again** acts on the target under your cursor:

```
dww    delete the word under the cursor (repeat 'w')
djj    delete the line under the cursor (repeat 'j')
```

This gives you the best of both worlds: `dw` shows labels so you can pick any target, but `dww` is a fast shortcut for the common case of acting right where you are. The motion key is excluded from the label pool so there's never ambiguity.

### Delete Until (`dt`/`dT`)

```
Press dt → type ")" → pause briefly → press a label → deletes from cursor to just before that ")"
```

Like native `dt)`, but you pick which match, even if there is only one. This is `d` with the `t` of the `search` preset, so enable both. It works with `y` and `c` too.

### Remote Delete (`rdw`/`rdl`)

```
Press rdw → labels appear on words, before and after the cursor → select one → that word is deleted, cursor stays put
Press rdl → labels appear on lines → select one → that line is deleted, cursor stays put
```

Edit code without losing your place.

---

## yank

Yank (copy) operations.

| Key | Modes | What it does |
|-----|-------|--------------|
| `y` | n | **Composable yank**: press `y` then any composable motion (yanks the target) |
| `ryw` | n | **Remote yank word**: yank a word without moving cursor |
| `ryl` | n | **Remote yank line**: yank a line without moving cursor |

Same patterns as delete, but yanks to the register. The cursor does not move.

Repeat motion key works here too: `yww` yanks the word under cursor, `yw` + label yanks a specific word.

---

## change

Change (delete + insert) operations.

| Key | Modes | What it does |
|-----|-------|--------------|
| `c` | n | **Composable change**: press `c` then any composable motion (jumps to target, deletes, enters insert) |

```
Press c → press w → labels appear → select target → cursor jumps there, text deleted, insert mode
```

Repeat motion key works here too: `cww` changes the word under cursor, `cw` + label changes a specific word.

---

## paste

Paste at target location.

| Key | Modes | What it does |
|-----|-------|--------------|
| `p` | n | **Paste after**: press `p` then a motion, jump to target, paste after it |
| `P` | n | **Paste before**: press `P` then a motion, jump to target, paste before it |

```
Yank some text → press pw → select a word target → cursor jumps there, yanked text pastes right after the word
```

---

## objects

More text objects. They work after any operator (`dii`, `yiv`, `>ii`, `gUik`) and in visual mode (`vii`). Labels appear on every one in view, and you pick.

| Key | Modes | Inside (`i`) | Around (`a`) |
|-----|-------|--------------|--------------|
| `ii`, `ai` | x, o | The lines of an indented block | Also the line that opens it, and the one that closes it, like `end` or `}` |
| `id`, `ad` | x, o | A number (`12.5`, `0xFF`, `1_000`) | Also its sign and unit (`-12.5px`, `50%`) |
| `iu`, `au` | x, o | A URL | The same |
| `ik`, `ak` | x, o | The key of a key and value | Also the `=` or `:` after it |
| `iv`, `av` | x, o | The value of a key and value | Also the comma or semicolon after it |
| `ig`, `ag` | x, o | The whole file, without blank lines at the start and end | All of it |

**Examples:**
```
civ    change a value: pick it → type the new one
dai    delete a block together with its if and end
yig    copy the file, the cursor stays where it is
cid    change a number
```

**Keys and values** are found in assignments, table and object fields, settings, default arguments and HTML attributes: `local x = 5`, `{ a: 1 }`, `margin: 0 1px`, `class="b"`. This uses the treesitter parser of the file, for any language. In a file without a parser, `key = value` and `key: value` work when they are on a line of their own.

**The whole file** needs no label, because there is only one.

> `d` stands for digits. Neovim uses `in` and `an` itself.

> With the `surround` preset, `ysi` and `ysa` take these keys as text objects as well: `ysiv`, a label and `"` puts quotes around a value.

---

## subwords

Move and edit inside names: `get`, `HTTP` and `Response` in `getHTTPResponse`, or `user` and `name` in `user_name`.

| Key | Modes | What it does |
|-----|-------|--------------|
| `]w` | n, v, o | Jump to a subword **after** cursor |
| `[w` | n, v, o | Jump to a subword **before** cursor |
| `iS` | x, o | **Inside subword** |
| `aS` | x, o | **Around subword**: also the `_` or `-` next to it, so `daS` on `bar` in `foo_bar_baz` leaves `foo_baz` |

**Examples:**
```
ciS     change a part of a name
d2]w    delete two parts, counted from the cursor
gUiS    uppercase a part
```

To make `w`, `b` and `e` themselves stop at every subword, give them the same pattern:

```lua
local subwords = { options = { word_pattern = require("smart-motion.consts").SUBWORD_PATTERN } }

presets = {
  words = { w = subwords, b = subwords, e = subwords, ge = subwords },
}
```

---

## treesitter

Syntax-aware navigation and editing. Works across Lua, Python, JavaScript, TypeScript, Rust, Go, C, C++, Java, C#, Ruby, and more.

### Navigation

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `]]` | n, o | Yes | Jump to next **function** |
| `[[` | n, o | Yes | Jump to previous **function** |
| `]c` | n, o | Yes | Jump to next **class/struct** |
| `[c` | n, o | Yes | Jump to previous **class/struct** |
| `]b` | n, o | Yes | Jump to next **block/scope** (if, for, while, try) |
| `[b` | n, o | Yes | Jump to previous **block/scope** |

```
Press ]] → labels appear on all function definitions → select one → jump there
Works in operator-pending: >]] indents to labeled function
```

### Text Objects

| Key | Modes | What it does |
|-----|-------|--------------|
| `af` | x, o | **Around function**: select entire function (works with any operator: `daf`, `yaf`, `gqaf`) |
| `if` | x, o | **Inside function**: select function body only |
| `ac` | x, o | **Around class/struct**: select entire class |
| `ic` | x, o | **Inside class/struct**: select class body only |
| `aa` | x, o | **Around argument**: includes comma/separator |
| `ia` | x, o | **Inside argument**: argument text only |
| `fn` | o | **Function name**: select function name (works with operators: `dfn`, `cfn`, `yfn`) |
| `saa` | n | **Swap arguments**: pick two, swap positions |

A function or class without a body, like an empty Lua function, gets no label for `if` or `ic`. In C a class is a struct with a body, in Go a struct or interface type.

```
In: calculate(first, second, third)
Press daa → labels appear on arguments → select "second" → becomes: calculate(first, third)
Press vaf → labels appear on functions → select one → entire function visually selected
Press daf → labels appear on functions → select one → entire function deleted
Press saa → labels appear on arguments → pick two → they swap places
Press cfn → labels appear on function names → select one → name deleted, insert mode
Press gqaf → labels appear on functions → select one → function formatted
```

![daf labels every function](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-function.svg)

![saa swaps two arguments](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/swap-arguments.svg)

Text objects compose with **any vim operator** automatically. No explicit mappings needed. `daf`, `yaf`, `cif`, `>af`, `=if`, `gqaf` all work out of the box.

**Multi-char infer (`fn`):** When you type `dfn` quickly, the infer system resolves `fn` as a function name motion. If you type `df` and pause (up to `timeoutlen`), it falls through to find-char. This timeout-based resolution avoids conflicts between `f` (find-char) and `fn` (function name).

### Selection

| Key | Modes | What it does |
|-----|-------|--------------|
| `gS` | n, x | **Incremental select**: `;` grows to the syntax around it, `,` goes back |
| `R` | n, x, o | **Treesitter search**: search text, pick match, pick ancestor scope |

```
Press gS → smallest syntax at the cursor → press ; → the syntax around it → etc.
Any other key goes on in visual mode: gS;;d deletes it, gS;S) wraps it. ESC cancels.

Press R → type "error" → labels on matches → pick match → labels on ancestors → pick scope
Press dR → type "error" → pick match → pick ancestor → entire node deleted
Press yR → type "func" → pick match → pick ancestor → entire node yanked (with highlight flash)
```

**Two-phase selection:** SmartMotion's approach differs from Flash. Instead of labeling all ancestor nodes of all matches at once (which can flood the screen), you first pick which match location you care about, then pick how much of the syntax tree to select. See **[Advanced Features: Treesitter Search](Advanced-Features.md#treesitter-search)** for details.

---

## diagnostics

Navigate LSP diagnostics with labels.

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `]d` | n, o | Yes | Jump to next **diagnostic** (any severity) |
| `[d` | n, o | Yes | Jump to previous **diagnostic** |
| `]e` | n, o | Yes | Jump to next **error** only |
| `[e` | n, o | Yes | Jump to previous **error** only |

```
Press ]d → labels appear on all diagnostics ahead → select one → jump there
Press ]e → only errors shown
```

---

## git

Navigate git changed regions. Works best with [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim).

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `]g` | n, o | Yes | Jump to next **git hunk** (changed region) |
| `[g` | n, o | Yes | Jump to previous **git hunk** |

```
Press ]g → labels appear on all changed regions → select one → jump there
```

Without gitsigns, the buffer is compared with the staged version of the file (or with the last commit when those are the same), so lines that are not saved yet count too.

---

## quickfix

Navigate quickfix and location list entries.

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `]q` | n, o | Yes | Jump to next **quickfix entry** |
| `[q` | n, o | Yes | Jump to previous **quickfix entry** |
| `]l` | n, o | Yes | Jump to next **location list entry** |
| `[l` | n, o | Yes | Jump to previous **location list entry** |

Quickfix entries come from `:vimgrep`, `:make`, `:grep`, LSP, etc.

```
:vimgrep /TODO/ **/*.lua
Press ]q → labels appear on all TODO matches → select one → jump there
```

---

## marks

Jump to marks or set marks remotely.

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `g'` | n, o | Yes | Show labels on all **marks**, jump to selected |
| `gm` | n | Yes | **Set mark** at labeled target (prompts for mark name) |

```
Press g' → labels appear on all marks (a-z local, A-Z global) → select one → jump there

Press gm → labels appear on words → select target → type 'a' → mark 'a' set at that location
```

---

## surround

Pair text objects and surround operators. Adds labeled delimiter navigation that works with any vim operator, plus dedicated surround add/delete/change commands.

### Pair Text Objects

Unlike native vim text objects that act on the nearest pair, SmartMotion labels **all** matching pairs on screen and lets you pick which one.

| Key | Modes | What it does |
|-----|-------|--------------|
| `i(`, `i)` | x, o | **Inside parentheses**: select content between `()` |
| `a(`, `a)` | x, o | **Around parentheses**: select `()` including delimiters |
| `i{`, `i}` | x, o | **Inside braces**: select content between `{}` |
| `a{`, `a}` | x, o | **Around braces**: select `{}` including delimiters |
| `i[`, `i]` | x, o | **Inside brackets**: select content between `[]` |
| `a[`, `a]` | x, o | **Around brackets**: select `[]` including delimiters |
| `i<`, `i>` | x, o | **Inside angle brackets**: select content between `<>` |
| `a<`, `a>` | x, o | **Around angle brackets**: select `<>` including delimiters |
| `i"` | x, o | **Inside double quotes**: select content between `""` |
| `a"` | x, o | **Around double quotes**: select `""` including delimiters |
| `i'` | x, o | **Inside single quotes**: select content between `''` |
| `a'` | x, o | **Around single quotes**: select `''` including delimiters |
| `` i` `` | x, o | **Inside backticks**: select content between `` `` `` |
| `` a` `` | x, o | **Around backticks**: select `` `` `` including delimiters |
| `iq` | x, o | **Inside a quote**: matches `"`, `'`, or `` ` `` |
| `aq` | x, o | **Around a quote**: matches `"`, `'`, or `` ` `` |
| `ib`, `ab`, `iB`, `aB` | x, o | Vim's names for `i(`, `a(`, `i{` and `a{` |
| `it` | x, o | **Inside tag**: select content between HTML/XML tags |
| `at` | x, o | **Around tag**: select entire tag pair including delimiters |

```
In: foo(bar(baz), qux(123))

Press di( → labels appear on ALL () pairs → select one → content inside that pair deleted
Press va{ → labels appear on ALL {} pairs → select one → entire pair visually selected
```

**A count** goes further out: `d2i(` takes the pair around the pair you are in, without labels. It works for tags, functions and classes too.

**The pair around the cursor** has a label like the others, and two shortcuts: repeat the key (`di((`, `vi""`, `diqq`) or press Enter. If the cursor is not in a pair, you get the next one on screen, or else the one before.

If a pair starts or ends outside the window but the cursor is in it, it counts too.

**Works with any operator**, no explicit mappings needed:
```
di(    delete inside parens
ya{    yank around braces
ci"    change inside double quotes
>a[    indent around brackets
gqa(   format around parens
=i{    auto-indent inside braces
```

**Key resolution:** The `i`/`a` prefix triggers a textobject lookup. If the next character is a registered text object key (like `(`, `{`, `"`, or treesitter keys like `f`, `c`, `a`), SmartMotion handles it. Unregistered keys (like `w` in `diw`) fall back to native vim.

### Surround Operators

| Key | Modes | What it does |
|-----|-------|--------------|
| `ds` | n | **Delete surround**: type pair char, labels appear on all matching pairs, pick one, delimiters removed |
| `cs` | n | **Change surround**: type pair char, labels appear, pick pair, delimiters highlight in blue, type replacement char |
| `dsq` | n | **Delete a quote**: labels all `"`, `'`, `` ` `` pairs, pick one, quotes removed |
| `csq` | n | **Change a quote**: labels all quotes, pick one, type replacement char |
| `dst` | n | **Delete surrounding tag**: `<div>foo</div>` → `foo` |
| `cst` | n | **Change surrounding tag**: pick tag → name deleted → insert mode with real-time sync to closing tag |
| `dsf` | n | **Unwrap function call**: `print(foo, bar)` → `foo, bar` |
| `csf` | n | **Change function name**: pick call → name deleted → insert mode at name position |
| `ys` | n | **Add surround**: `ys` + a motion or text object + delimiter char |
| `yss` | n | **Surround the line**, without its indent. `3yss` takes three lines |
| `gza` | n | **Quick surround add**: shows keyword-only word hints, pick target, type delimiter to wrap |
| `gzp` | n | **Paste surround**: wrap target with the delimiter pair last removed by `ds` |
| `S` | x | **Visual surround**: select text, press `S`, type delimiter to wrap selection |

### The Pair You Are In

Labels are for the pairs you are not in. For the one around the cursor, type on without looking:

| You type | What happens |
|----------|--------------|
| `cs(]` | The replacement comes straight after the pair: the parentheses around the cursor become brackets |
| `ds((`, `dsqq`, `dstt` | The key a second time: the closest pair |
| `ds(<CR>`, `cs(<CR>]` | Enter: the closest pair |
| `ysiw)` | The delimiter straight after the motion: the word under the cursor |

This works because `( ) [ ] { } < > " ' `` ` `` are never used as labels here. Letters can be labels, so for a tag, a function call, `b` or `B` press Enter first: `cs"<CR>t`, `ysiw<CR>t`.

With `auto_select_target = true` and one pair on screen there is nothing to pick, so `ds(` acts at once. A second `(` is then a normal Vim key, and after `ci(` it is typed as text. The same goes for a pair picked right after another motion, in [flow](Advanced-Features.md#flow-state).

### Delete Surround (`ds`)

```
In: foo(bar, baz)

Press ds( → labels appear on all () pairs → press label → parens removed → foobar, baz
Press ds" → labels appear on all "" pairs → press label → quotes removed
```

Works with all pair types: `()`, `{}`, `[]`, `<>`, `""`, `''`, `` `` ``.

**Special types:**

```
Press dsq → labels appear on ALL quote pairs (", ', `) → press label → quotes removed
Press dst → labels appear on ALL HTML/XML tag pairs → press label → tags removed, content kept
Press dsf → labels appear on ALL function calls → press label → unwrapped: print(foo) → foo
```

`q` searches all three quote types simultaneously, so there is no need to remember which kind of quote you're targeting. `t` uses treesitter for HTML/JSX/TSX files with a pattern-based fallback for others. `f` targets function call expressions (name + parens), not function definitions.

### Change Surround (`cs`)

![cs( labels every pair of parentheses](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/change-pair.svg)

```
In: foo(bar, baz)

Press cs( → labels appear on () pairs → press label → parens highlight blue → type ] → foo[bar, baz]
Press cs( → pick pair → type ( → foo( bar, baz )  (opening char adds padding)
Press cs(] with the cursor on bar → foo[bar, baz], no label needed
```

**Padding convention:** Opening chars (`(`, `{`, `[`, `<`) add padding around content. Closing chars (`)`, `}`, `]`, `>`) don't. Quotes never pad. Configurable via `surround_pad`.

**Special types:**

```
Press csq → labels on all quotes → pick one → quotes highlight → type replacement char
```

**`cst` — In-place tag rename with live sync:**

```
Press cst → labels on all tags → pick one → tag name deleted from BOTH opening and closing tags
  → cursor enters insert mode in the opening tag, right after <
  → as you type, the closing tag mirrors your input in real-time (multi-cursor style)
  → the closing tag name highlights in blue as it syncs
  → press ESC when done — both tags have the new name
```

Example: `cst` on `<div>foo</div>` → `<|>foo</>` → type `span` → `<span>foo</span>`

**`csf` — In-place function name change:**

```
Press csf → labels on all function calls → pick one → function name deleted
  → cursor enters insert mode at the name position
  → type the new name directly in-place
  → press ESC when done
```

Example: `csf` on `console.log(x)` → `|(x)` in insert mode → type `warn` → `warn(x)`

Unlike `cs(` and `csq` which prompt for a replacement character, `cst` and `csf` use in-place insert mode editing. This is faster and more natural — you see the change happen live in the buffer.

### Add Surround (`ys`)

Fully composable — works with any motion and textobject:

```
ysaw    ys + around + word      → labels on words → pick one → type ( → ( word )
ysiw    ys + inside + word      → labels on words → pick one → type " → "word"
ysaf    ys + around + function  → labels on functions → pick one → type { → wraps with { ... }
```

Type the delimiter instead of a label to wrap what the cursor is on: `ysiw)` wraps the word under it, and `ysw)` wraps from the cursor to the end of the word.

Works with any composable motion (`w`, `b`, `e`) and textobjects (`f`, `c`, `a`). Vim finds the text for motions that SmartMotion does not have, so these work as well:

```
ysiW)   the WORD under the cursor
ys$"    from the cursor to the end of the line
ysip{   the paragraph, with the braces on lines of their own
yss)    the line, without its indent
```

`.` repeats any surround with the same delimiter at the new cursor position.

**Tag and function wrapping:**

```
ysiw → pick a word → t → prompts "Tag:" → type "div" → <div>word</div>
ysiw → Enter → t → "div" → wraps the word under the cursor
ysiw → pick a word → f → prompts "Function:" → type "print" → print(word)
```

Visual `S` then type `t` also prompts for a tag name. `q` does not work for adding, type the quote you want.

### Quick Surround Add (`gza`)

```
Press gza → keyword-only word labels appear → pick target → type ( → word becomes ( word )
Press gza → pick target → type " → word becomes "word"
```

Faster than `ys` when you just want to wrap a single word.

### Paste Surround (`gzp`)

```
ds( on foo(bar)  → parens removed, pair stored → bar
gzp → word labels appear → pick "baz" → baz becomes (baz)
```

Re-wraps a target with the delimiter pair most recently removed by `ds`.

### Target Expansion

After picking a target with `ys` or `gza`, you can still change what it covers before typing the delimiter:

![A picked word grows to the syntax around it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/grow.svg)

| Key | What it does |
|-----|--------------|
| `+` | Add the next target |
| `-` | Add the previous target |
| `v` | Show the labels again, and grow to the one you pick |
| `;` | Grow to the syntax around it |
| `,` | Go back to what it was before `;` |
| `*` | Pick more targets. Each one gets its own delimiters |
| `<BS>` | Undo the last step |
| Any other key | Go on: the key is the delimiter |

Dim `+`/`-` hints appear on adjacent targets so you can see what will be included next.

```
In: foo bar baz qux

ysiw → pick "foo" → + + → (         → ( foo bar baz ) qux
ysiw → pick "foo" → v → pick "baz" → )  → (foo bar baz) qux
ysiw → pick "foo" → * → pick "qux" → Enter → )  → (foo) bar baz (qux)
```

For the target you are on, leave out the first label: `ysiw+)` wraps this word and the next.

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

After `*`, the same keys grow the piece you picked last, so every piece can have its own size. Press a label again to drop that piece. Pieces that touch become one. This part works for other motions too, such as `dw*`.

`ds` and `cs` work on delimiters that are already there. They take `*`, but do not grow.

### Visual Surround (`S`)

```
Select text in visual mode → press S → type ( → selection wrapped with ( text )
Select text → press S → type " → selection wrapped with "text"
```

Whole lines (`V`) get the delimiters on lines of their own, and a bracket indents what is in it. In a block (`<C-v>`), every line gets its own.

No conflict with search preset `S` — search uses `n`/`o` modes, visual surround uses `x` mode.

### Padding Convention

| Delimiter | Padding | Example |
|-----------|---------|---------|
| `(` `{` `[` `<` (opening) | Yes | `( word )`, `{ word }` |
| `)` `}` `]` `>` (closing) | No | `(word)`, `{word}` |
| `"` `'` `` ` `` (quotes) | Never | `"word"`, `'word'` |

Configurable via `surround_pad` in your config:
- `"opening"` (default) — opening chars pad, closing chars don't
- `"closing"` — reversed: closing chars pad, opening chars don't
- `false` — no padding ever

### How It Works

Pair text objects use a **separate textobject registry** from composable motions. This means the same key can exist in both registries without conflict:

- `f` as a composable motion = 2-char find
- `f` as a textobject = function (from treesitter preset)

The **key resolver** buffers input and resolves in priority order:
1. Pre-set `textobject_key` (used by `ds`/`cs` operators)
2. `i`/`a` prefix followed by a registered textobject key
3. Composable motion lookup (existing behavior)

**Pattern-based matching** finds the pairs when treesitter can't parse the buffer (e.g., while editing broken syntax), and the ones in comments and strings. So `di(` works even in a plain text file.

**Dual-behavior textobjects:** The `f` textobject demonstrates how the same key can behave differently per prefix. `dif`/`daf` come from the `treesitter` preset and target function bodies. `dsf`/`csf` use the `function_calls` collector to target function call expressions, and work without that preset.

**Native fallback:** When an `i`/`a` key sequence doesn't match a registered textobject (like `w` in `diw`), it falls through to native vim. Your existing muscle memory works unchanged.

---

## misc

History, pins, and multi-cursor operations.

| Key | Modes | What it does |
|-----|-------|--------------|
| `g/` | n | **Key list**: search every SmartMotion key you have turned on, Enter uses it |
| `g.` | n | **History browser** (needs [nui.nvim](https://github.com/MunifTanjim/nui.nvim)): browse pins and past targets with frecency ranking and action mode |
| `g0` | n | **Jump to most recent**: instant jump to your last location |
| `g1`-`g9` | n | **Direct pin jump**: jump to pin N without opening browser |
| `gp` | n | **Toggle pin**: bookmark/unbookmark the current cursor position |
| `gp1`-`gp9` | n | **Set pin at slot**: set current location as pin N |
| `gP` | n | **Toggle global pin**: cross-project bookmark (prompts A-Z) |
| `gA`-`gZ` | n | **Jump to global pin**: jump to cross-project pin (not `gP` and `gS`). Native keys like `gU` and `gJ` keep working until you pin that letter |
| `gPA`-`gPZ` | n | **Set global pin**: set current location as global pin |
| `gmd` | n | **Multi-cursor delete**: toggle-select multiple words, delete all |
| `gmy` | n | **Multi-cursor yank**: toggle-select multiple words, yank all |

### Key List (`g/`)

```
Press g/ → type "quote" → every key for quotes: iq, aq, dsq, csq, ...
Enter    → uses the key: dsq starts, iq selects, d waits for what comes next
```

The list is made from your keymaps and what is registered, so it has your own motions and text objects, and leaves out what you turned off or mapped to something else.

It uses `vim.ui.select`. With a picker that takes that over (snacks, telescope-ui-select, fzf-lua, mini.pick), you can search by typing. Without one, `:SmartMotionKeys quote delete` shows only the lines with both words.

### Lists (`gQ`, `gT`)

Show targets in a list instead of with labels:

| Quickfix | Picker | Lists |
|----------|--------|-------|
| `gQf` | `gTf` | Functions in the buffer |
| `gQd` | `gTd` | Diagnostics |
| `gQe` | `gTe` | Errors only |
| `gQg` | `gTg` | Git changes |

The picker is snacks, Telescope or fzf-lua, whichever you have, and `vim.ui.select` without one of them. Set [`picker`](Configuration.md#picker) to choose. Any motion of your own can use it, see [Show Targets in a Picker](Building-Custom-Motions.md#show-targets-in-a-picker).

### History Browser (`g.`)

```
Press g. → floating window with pins at top, frecency-ranked entries below, help bar at bottom
→ j/k to navigate with live preview
→ / to search/filter entries
→ press number (1-9) to jump to a pin
→ press letter label to jump to an entry
→ d/y/c to enter action mode, then press label to act on that target remotely
→ Enter to select highlighted entry, Esc to cancel
```

The browser shows:
- **Pins** (numbered `1`-`9` with `*` marker)
- **Entries** (letter labels, sorted by frecency with `█` bar indicators)
- **Help bar** (contextual hints that update based on mode)
- **Preview window** (shows the lines around the target)

**Navigation:** Use `j`/`k` to move through entries with a live preview. Press `Enter` to jump to the highlighted entry.

**Search:** Press `/` to filter entries by target text, filename, or motion key. The list updates live as you type.

**Action mode:** Press `d`, `y`, or `c`. The title changes to `[D]`/`[Y]`/`[C]`, then press a label to delete, yank, or change that target without navigating there.

History persists across Neovim sessions. Visit counts accumulate over time, pushing frequently-visited locations to the top. See **[Advanced Features: Motion History](Advanced-Features.md#motion-history)** for full details.

### Direct Pin Jumps (`g1`-`g9`)

```
gp at location A → "Pinned (1/9)"
gp at location B → "Pinned (2/9)"
g1 → instantly jumps to location A
g2 → instantly jumps to location B
```

Jump directly to numbered pins without opening the browser. Pure muscle memory.

### Jump to Most Recent (`g0`)

```
Navigate around, use motions...
g0 → instantly jump back to your most recent location
```

Quick "go back" without opening the history browser.

### Pins (`gp`)

```
Press gp → "Pinned (1/9)", current location bookmarked
Press gp again at same spot → "Unpinned"
```

Up to 9 pins. Pins persist across sessions and appear at the top of the history browser with number labels for instant access.

### Pin Slot Assignment (`gp1`-`gp9`)

```
gp3 → current location becomes pin 3, or the next free number if you have fewer than 2 pins
```

Set current location at a specific pin slot, replacing any existing pin there. Useful for organizing your pins in a consistent order.

### Global Pins (`gP`, `gA`-`gZ`)

Cross-project bookmarks that work across all your projects.

```
gP → prompts "Global pin letter (A-Z):" → type "A" → "Global pin A set"
gA → jumps to global pin A (even if it's in a different project)
gPA → directly sets global pin A at cursor (no prompt)
```

Global pins are stored separately from project pins and persist across all Neovim sessions. Use them for frequently-accessed files like your dotfiles, notes, or commonly-edited configs.

**Note:** `gP` (toggle global pin) and `gS` (treesitter incremental select) are reserved. `gPP` and `gPS` can set those two pins, but no key jumps to them.

Some letters are commands in Vim, such as `gU`, `gJ`, `gT` and `gI`. Those keep working as long as you have no global pin on that letter. To keep one for Vim in any case, turn it off: `misc = { gU = false }`.

### Multi-Cursor (`gmd`/`gmy`)

```
Press gmd → labels appear on all words → press labels to TOGGLE selection (turns blue)
→ press more labels to select more → press Enter → all selected words deleted
```

Selection is toggle-based: press a label once to select, again to deselect. ESC cancels.

---

## Configuring Presets

### Enable All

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
  git = true,
  quickfix = true,
  marks = true,
  surround = true,
  misc = true,
}
```

### Enable Selectively

```lua
presets = {
  search = true,
  treesitter = true,
  diagnostics = true,
  -- others are disabled
}
```

### Exclude Specific Keys

```lua
presets = {
  words = {
    e = false,   -- don't override native 'e'
    ge = false,  -- don't override native 'ge'
  },
  search = {
    s = false,   -- keep native 's' (substitute)
  },
  surround = {
    ds = false,  -- disable delete surround
    S = false,   -- disable visual surround
    gza = false, -- disable quick surround add
  },
}
```

A list of keys does the same: `words = { "e", "ge" }`.

### Override Motion Settings

```lua
presets = {
  words = {
    w = {
      map = false,  -- register but don't map (map manually later)
    },
  },
}
```

Then map manually:
```lua
require("smart-motion").motions.map_motion("w")
```

---

## Mode Reference

| Mode | Meaning |
|------|---------|
| `n` | Normal mode |
| `v` | Visual mode |
| `o` | Operator-pending mode |
| `x` | Visual mode only (not select mode) |

Motions in `o` mode work with **any vim operator**: `>`, `<`, `gU`, `gu`, `=`, `gq`, `!`, `zf`, etc.

---

## Multi-Window

Motions marked with **Multi-window: Yes** show labels across all visible (non-floating) windows.

- Current window gets label priority (closer targets get shorter labels)
- Selecting a label in another window switches to that window
- Disabled automatically in operator-pending mode

---

## Next Steps

→ **[Advanced Features](Advanced-Features.md)**: Flow state, operator-pending details, more

→ **[Build Your Own Motions](Building-Custom-Motions.md)**: Create custom motions

→ **[Configuration](Configuration.md)**: All settings explained
