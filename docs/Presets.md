# Presets Guide

SmartMotion ships with **16 presets** containing **175+ keybindings**. Each preset is a logical group of related motions. Turn on the ones you need and leave the rest off.

> **Every preset can be customized.** Do you want `f` to take one character, word motions to go both ways, or search to stay on the current line? See the [Recipes](Recipes.md) guide for practical examples.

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

Jump between words with labels on home-row keys.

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

![w labels every word, and you press a label to jump to that word](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/jump-word.svg)

**Works with operators:**
```
>w     indent from cursor to labeled word
gUw    uppercase from cursor to labeled word
dw     delete the labeled word
```

> **Labels and counts:** `dw`, `yw` and `cw` with a label act on that word only. With a count (`d3w`) they cover the same text as in Vim. Other operators, like `>w` and `gUw`, act on the text from the cursor up to the labeled word.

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

A count skips the label step and selects the Nth target. Counts also work with `w`, `b`, `e`, `ge`, `f`, `F`, `t`, `T`, and with operators (`3dw`, `d2t)`). If you want Vim's own behavior instead, set `count_behavior = "native"` in your config. See **[Configuration](Configuration.md#count-behavior)**.

---

## search

Several ways to search and jump.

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
| `gs` | n | Yes | **Visual select**: select from one word to another, or pick several pieces |

### Live Search (`s`)

```
Press s → type "func" → labels appear on all "func" matches → press label → jump
```

You can press a label as soon as you see it. You do not have to wait. A label is never a letter that could be the next letter of your search, and labels do not change when you stop typing. Backspace works. Press ESC to cancel.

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

This works like the 2-character search in leap.nvim.

### Till (`t`/`T`)

```
Press t → type ")" → pause briefly → press the label → cursor lands just BEFORE that ")"
```

### Visual Select (`gs`)

```
Press gs → pick first word → pick second word → any other key continues in visual mode
gs + label + label + d     → delete from one word to the other
gs + label + label + S + ) → wrap the selection
gs + label + Enter         → select only that word
gs + label + ; + ;         → grow to the syntax around the word
```

After you pick the words, you can still grow the selection with the [Target Expansion](#target-expansion) keys. With `*` you can pick several pieces. Visual mode can only select one piece, so in that case press Enter and then `d`, `y`, `c` or `S`.

### Label Conflict Avoidance

When you search, SmartMotion picks labels that can't be confused with your search. If you're searching for "fu" and there's a match followed by "n", the label won't be "n", because you might be typing "n" as the next letter of your search.

---

## delete

Delete text by picking a label.

| Key | Modes | What it does |
|-----|-------|--------------|
| `d` | n | **Composable delete**: press `d`, then any composable motion. SmartMotion jumps to the target and deletes |
| `rdw` | n | **Remote delete word**: delete a word without moving cursor |
| `rdl` | n | **Remote delete line**: delete a line without moving cursor |

### Composable Delete (`d`)

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

```
Press d → press w → labels appear on words → select target → cursor jumps there, word deleted
Press d → press ]] → labels appear on functions → select one → text from the cursor to it is deleted
Press d → press s → live search → type text → labels appear → select → text from the cursor to the end of the match is deleted (with `surround` on, ds deletes surrounding pairs instead)
```

`d` works with ANY composable SmartMotion motion, which means a motion you can use after an operator (`w`, `b`, `e`, `j`, `k`, `s`, `S`, `f`, `F`, `t`, `T`). Vim handles keys that SmartMotion does not know, so `d$`, `d0` and `dG` work as usual.

Registers and counts work as in Vim: `"add`, `"_dww`, `d3w`, `2d2w`.

### Repeating with `.`

`.` works as it does in Vim: it repeats the last change, including changes you made with labels:

| After | `.` does |
|-------|----------|
| `dww`, `dw` + label, `dj` + label | Does the same to the word or line under the cursor. If the cursor is between words, it acts on the next word. |
| `dt)` + label, `d2t)` | Deletes up to the same numbered match, counted from the cursor. If there is no such match, nothing changes. |
| `di(` + label | Does the same to the pair around the cursor. If there is none, it acts on the next pair. |
| `cw`, `ct`, `ci(` + label | Does the same, and types the same text again. |

`.` does not repeat a change to several targets at once, or to a range you grew by hand. A count before `.` replaces the count of the change, so `2.` after `d3w` deletes two words.

### Repeat Motion Key (Quick Action)

When labels appear, pressing the motion key **again** acts on the target under your cursor:

```
dww    delete the word under the cursor (repeat 'w')
djj    delete the line under the cursor (repeat 'j')
```

So `dw` shows labels and you can pick any target, while `dww` is a fast way to delete the word you are on. The motion key is never used as a label, so the two can't be confused.

### Delete Until (`dt`/`dT`)

```
Press dt → type ")" → pause briefly → press a label → deletes from cursor to just before that ")"
```

This is like Vim's `dt)`, but you pick which match with a label. You get a label even if there is only one match. `dt` uses `d` from the `delete` preset and `t` from the `search` preset, so enable both. It works with `y` and `c` too.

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

These keys work like the delete keys, but they copy the text to a register instead. The cursor does not move.

Repeating the motion key works here too: `yww` yanks the word under cursor, `yw` + label yanks a specific word.

---

## change

Change (delete + insert) operations.

| Key | Modes | What it does |
|-----|-------|--------------|
| `c` | n | **Composable change**: press `c`, then any composable motion. SmartMotion jumps to the target, deletes it and enters insert mode |

```
Press c → press w → labels appear → select target → cursor jumps there, text deleted, insert mode
```

Repeating the motion key works here too: `cww` changes the word under cursor, `cw` + label changes a specific word.

---

## paste

Paste at target location.

| Key | Modes | What it does |
|-----|-------|--------------|
| `p` | n | **Paste after**: press `p`, then a motion. SmartMotion jumps to the target and pastes after it |
| `P` | n | **Paste before**: press `P`, then a motion. SmartMotion jumps to the target and pastes before it |

```
Yank some text → press pw → select a word target → cursor jumps there, yanked text pastes right after the word
```

---

## objects

More text objects. They work after any operator (`dii`, `yiv`, `>ii`, `gUik`) and in visual mode (`vii`). SmartMotion labels every match you can see, and you pick one.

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

> The `d` in `id` and `ad` stands for digits. The keys are not `in` and `an`, because Neovim already uses those.

> With the `surround` preset, you can also use these text objects after `ys`. For example, `ysiv`, then a label, then `"` puts quotes around a value.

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
Also works after an operator: >]] indents up to the labeled function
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
| `saa` | n | **Swap arguments**: pick two arguments, and they swap places |

For `if` and `ic`, SmartMotion does not label a function or class that has no body, like an empty Lua function. In C, "class" means a struct with a body. In Go, it means a struct or interface type.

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

Text objects work with **any vim operator** automatically. You don't need to add any mappings: `daf`, `yaf`, `cif`, `>af`, `=if` and `gqaf` all work right away.

**Multi-char infer (`fn`):** When you type `dfn` quickly, SmartMotion reads `fn` as the function name motion. If you type `df` and wait for `timeoutlen`, SmartMotion uses `f` as find-char instead. Because of this wait, `f` (find-char) and `fn` (function name) don't get in each other's way.

### Selection

| Key | Modes | What it does |
|-----|-------|--------------|
| `gS` | n, x | **Incremental select**: `;` grows the selection to the syntax around it, and `,` goes back |
| `R` | n, x, o | **Treesitter search**: type some text, pick a match, then pick one of the blocks of code around it |

```
Press gS → selects the smallest syntax at the cursor → press ; → grows to the syntax around it → and so on
Any other key continues in visual mode: gS;;d deletes the selection, gS;S) wraps it. ESC cancels.

Press R → type "error" → labels on matches → pick match → labels on the code blocks around it → pick one
Press dR → type "error" → pick match → pick ancestor → entire node deleted
Press yR → type "func" → pick match → pick ancestor → entire node yanked (with highlight flash)
```

**Two-phase selection:** SmartMotion's approach differs from Flash. Flash labels every block of code around every match at once, which can fill the screen with labels. In SmartMotion you first pick the match you want, then pick how much of the code around it to select. See **[Advanced Features: Treesitter Search](Advanced-Features.md#treesitter-search)** for details.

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
Press ]e → labels appear on errors only
```

---

## git

Jump between the parts of a file that you changed, as git sees them. Works best with [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim).

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `]g` | n, o | Yes | Jump to next **git hunk** (changed region) |
| `[g` | n, o | Yes | Jump to previous **git hunk** |

```
Press ]g → labels appear on all changed regions → select one → jump there
```

Without gitsigns, SmartMotion compares the buffer with the staged version of the file. If the buffer and the staged version are the same, it compares with the last commit instead. Lines that you have not saved yet count too.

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

Jump to marks, or set a mark somewhere else without moving your cursor.

| Key | Modes | Multi-window | What it does |
|-----|-------|--------------|--------------|
| `g'` | n, o | Yes | Show labels on all **marks** and jump to the one you pick |
| `gm` | n | Yes | **Set mark** at labeled target (prompts for mark name) |

```
Press g' → labels appear on all marks (a-z local, A-Z global) → select one → jump there

Press gm → labels appear on words → select target → type 'a' → mark 'a' set at that location
```

---

## surround

This preset adds text objects for pairs, such as brackets and quotes. SmartMotion labels the pairs, and you can use them with any vim operator. The preset also has keys that add, delete and change the characters around text.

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

**A count** picks a pair further out: `d2i(` takes the pair around the pair you are in, without labels. Counts work for tags, functions and classes too.

**The pair around the cursor** has a label like the others. You also have two shortcuts for it: repeat the key (`di((`, `vi""`, `diqq`) or press Enter. If the cursor is not in a pair, these shortcuts pick the next pair on screen. If there is no next pair, they pick the one before.

A pair that starts or ends outside the window also counts, if the cursor is inside it.

**Works with any operator**, and you don't need to add any mappings:
```
di(    delete inside parens
ya{    yank around braces
ci"    change inside double quotes
>a[    indent around brackets
gqa(   format around parens
=i{    auto-indent inside braces
```

**Key resolution:** After `i` or `a`, SmartMotion checks the next character. If it is a registered text object key (like `(`, `{`, `"`, or treesitter keys like `f`, `c`, `a`), SmartMotion handles it. Vim handles any other key (like `w` in `diw`).

### Surround Operators

| Key | Modes | What it does |
|-----|-------|--------------|
| `ds` | n | **Delete surround**: type the pair character, then pick one of the labeled pairs. Its delimiters are removed |
| `cs` | n | **Change surround**: type the pair character, then pick a labeled pair. Its delimiters turn blue, and you type the replacement character |
| `dsq` | n | **Delete a quote**: labels all `"`, `'`, `` ` `` pairs. Pick one, and its quotes are removed |
| `csq` | n | **Change a quote**: labels all quotes. Pick one, then type the replacement character |
| `dst` | n | **Delete surrounding tag**: `<div>foo</div>` → `foo` |
| `cst` | n | **Change surrounding tag**: pick a tag → its name is deleted → type the new name, and the closing tag updates as you type |
| `dsf` | n | **Unwrap function call**: `print(foo, bar)` → `foo, bar` |
| `csf` | n | **Change function name**: pick a call → its name is deleted → type the new name in its place |
| `ys` | n | **Add surround**: `ys` + a motion or text object + delimiter char |
| `yss` | n | **Surround the line**, without its indent. `3yss` takes three lines |
| `gza` | n | **Quick surround add**: labels words, but not punctuation. Pick a target, then type the delimiter to wrap it |
| `gzp` | n | **Paste surround**: wrap a target with the delimiter pair that `ds` removed last |
| `S` | x | **Visual surround**: select text, press `S`, type delimiter to wrap selection |

### The Pair You Are In

You only need a label for a pair the cursor is not in. For the pair around the cursor, you can keep typing without reading any labels:

| You type | What happens |
|----------|--------------|
| `cs(]` | Type the replacement right after the pair character: the parentheses around the cursor become brackets |
| `ds((`, `dsqq`, `dstt` | Press the key a second time to pick the closest pair |
| `ds(<CR>`, `cs(<CR>]` | Press Enter to pick the closest pair |
| `ysiw)` | Type the delimiter right after the motion to wrap the word under the cursor |

This works because `( ) [ ] { } < > " ' `` ` `` are never used as labels here. Letters can be labels, so for a tag, a function call, `b` or `B` press Enter first: `cs"<CR>t`, `ysiw<CR>t`.

With `auto_select_target = true` and one pair on screen there is nothing to pick, so `ds(` acts at once. If you type a second `(` anyway, it works as a normal Vim key, and after `ci(` it is typed as text. The same happens when a pair is picked right after another motion, in [flow](Advanced-Features.md#flow-state).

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

`q` searches for all three kinds of quote at once, so you don't need to remember which kind you want. `t` uses treesitter in HTML/JSX/TSX files and pattern matching in other files. `f` finds function calls (a name and parentheses), not function definitions.

### Change Surround (`cs`)

![cs( labels every pair of parentheses](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/change-pair.svg)

```
In: foo(bar, baz)

Press cs( → labels appear on () pairs → press label → parens highlight blue → type ] → foo[bar, baz]
Press cs( → pick pair → type ( → foo( bar, baz )  (opening char adds padding)
Press cs(] with the cursor on bar → foo[bar, baz], no label needed
```

**Padding convention:** Opening characters (`(`, `{`, `[`, `<`) add a space inside each side of the pair. Closing characters (`)`, `}`, `]`, `>`) don't. Quotes never add spaces. You can change this with `surround_pad`.

**Special types:**

```
Press csq → labels on all quotes → pick one → quotes highlight → type replacement char
```

**`cst`: rename both halves of a tag as you type:**

```
Press cst → labels on all tags → pick one → tag name deleted from BOTH opening and closing tags
  → cursor enters insert mode in the opening tag, right after <
  → as you type, the closing tag mirrors your input in real-time (multi-cursor style)
  → the closing tag name highlights in blue as it syncs
  → press ESC when done: both tags have the new name
```

Example: `cst` on `<div>foo</div>` → `<|>foo</>` → type `span` → `<span>foo</span>`

**`csf`: change a function name in place:**

```
Press csf → labels on all function calls → pick one → function name deleted
  → cursor enters insert mode at the name position
  → type the new name directly in-place
  → press ESC when done
```

Example: `csf` on `console.log(x)` → `|(x)` in insert mode → type `warn` → `warn(x)`

`cs(` and `csq` wait for you to type a replacement character. `cst` and `csf` are different: you type the new name in insert mode, right where the old name was, and you see the change in the buffer as you type.

### Add Surround (`ys`)

`ys` works with any motion and textobject:

```
ysaw    ys + around + word      → labels on words → pick one → type ( → ( word )
ysiw    ys + inside + word      → labels on words → pick one → type " → "word"
ysaf    ys + around + function  → labels on functions → pick one → type { → wraps with { ... }
```

Type the delimiter instead of a label to wrap what the cursor is on: `ysiw)` wraps the word under it, and `ysw)` wraps from the cursor to the end of the word.

`ys` works with any composable motion (`w`, `b`, `e`) and with textobjects (`f`, `c`, `a`). For motions that SmartMotion does not have, Vim finds the text, so these work as well:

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

In visual mode, press `S` and then `t`, and you also get a prompt for a tag name. You can't use `q` to add quotes, so type the quote you want.

### Quick Surround Add (`gza`)

```
Press gza → keyword-only word labels appear → pick target → type ( → word becomes ( word )
Press gza → pick target → type " → word becomes "word"
```

This is faster than `ys` when you only want to wrap a single word.

### Paste Surround (`gzp`)

```
ds( on foo(bar)  → parens removed, pair stored → bar
gzp → word labels appear → pick "baz" → baz becomes (baz)
```

This wraps a new target with the delimiter pair that `ds` removed most recently.

### Target Expansion

After picking a target with `ys` or `gza`, you can still change what it covers before typing the delimiter:

![A picked word grows to the syntax around it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/grow.svg)

| Key | What it does |
|-----|--------------|
| `+` | Add the next target |
| `-` | Add the previous target |
| `v` | Show the labels again, and grow to the one you pick |
| `;` | Grow to the syntax around it |
| `,` | Go back to the selection you had before `;` |
| `*` | Pick more targets. Each one gets its own delimiters |
| `<BS>` | Undo the last step |
| Any other key | Finish: the key you press is the delimiter |

Dim `+`/`-` hints appear on adjacent targets so you can see what will be included next.

```
In: foo bar baz qux

ysiw → pick "foo" → + + → (         → ( foo bar baz ) qux
ysiw → pick "foo" → v → pick "baz" → )  → (foo bar baz) qux
ysiw → pick "foo" → * → pick "qux" → Enter → )  → (foo) bar baz (qux)
```

To start with the target you are on, leave out the first label: `ysiw+)` wraps this word and the next.

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

After `*`, the same keys grow the piece you picked last, so every piece can have its own size. Press a label again to drop that piece. Pieces that touch become one. You can grow pieces like this after `*` in other motions too, such as `dw*`.

`ds` and `cs` work on delimiters that are already there. You can use `*` with them, but you can't grow their targets.

### Visual Surround (`S`)

```
Select text in visual mode → press S → type ( → selection wrapped with ( text )
Select text → press S → type " → selection wrapped with "text"
```

If you select whole lines (`V`), the delimiters go on lines of their own, and brackets also indent the text inside. If you select a block (`<C-v>`), every line of the block gets its own delimiters.

This `S` does not conflict with the `S` of the search preset. Search uses the `n` and `o` modes, and visual surround uses the `x` mode.

### Padding Convention

| Delimiter | Padding | Example |
|-----------|---------|---------|
| `(` `{` `[` `<` (opening) | Yes | `( word )`, `{ word }` |
| `)` `}` `]` `>` (closing) | No | `(word)`, `{word}` |
| `"` `'` `` ` `` (quotes) | Never | `"word"`, `'word'` |

Configurable via `surround_pad` in your config:
- `"opening"` (default): opening chars pad, closing chars don't
- `"closing"`: reversed, so closing chars pad and opening chars don't
- `false`: no padding ever

### How It Works

Pair text objects use a **separate textobject registry** from composable motions. This means the same key can exist in both registries without conflict:

- `f` as a composable motion = 2-char find
- `f` as a textobject = function (from treesitter preset)

The **key resolver** collects the keys you type and checks them in this order:
1. A `textobject_key` that is already set (used by `ds`/`cs` operators)
2. `i`/`a` prefix followed by a registered textobject key
3. Composable motion lookup (existing behavior)

**Pattern-based matching** finds the pairs when treesitter can't parse the buffer (e.g., while editing broken syntax). It also finds the pairs in comments and strings. So `di(` works even in a plain text file.

**Dual-behavior textobjects:** The `f` textobject shows how the same key can do different things after different prefixes. `dif` and `daf` come from the `treesitter` preset: `dif` deletes the body of a function, and `daf` the whole function. `dsf`/`csf` use the `function_calls` collector to target function call expressions, and work without that preset.

**Native fallback:** When an `i`/`a` key sequence doesn't match a registered textobject (like `w` in `diw`), Vim handles it, so the keys you already know work the same as before.

---

## misc

History, pins, and multi-cursor operations.

| Key | Modes | What it does |
|-----|-------|--------------|
| `g/` | n | **Key list**: search every SmartMotion key you have turned on. Press Enter to use one |
| `g.` | n | **History browser** (needs [nui.nvim](https://github.com/MunifTanjim/nui.nvim)): browse pins and past targets. Targets are ranked by frecency (how often and how recently you visited), and there is an action mode |
| `g0` | n | **Jump to most recent**: instant jump to your last location |
| `g1`-`g9` | n | **Direct pin jump**: jump to pin N without opening browser |
| `gp` | n | **Toggle pin**: bookmark/unbookmark the current cursor position |
| `gp1`-`gp9` | n | **Set pin at slot**: set current location as pin N |
| `gP` | n | **Toggle global pin**: cross-project bookmark (prompts A-Z) |
| `gA`-`gZ` | n | **Jump to global pin**: jump to cross-project pin (not `gP` and `gS`). Vim keys like `gU` and `gJ` keep working until you set a global pin on that letter |
| `gPA`-`gPZ` | n | **Set global pin**: set current location as global pin |
| `gmd` | n | **Multi-cursor delete**: pick several words, then delete them all |
| `gmy` | n | **Multi-cursor yank**: pick several words, then yank them all |

### Key List (`g/`)

```
Press g/ → type "quote" → every key for quotes: iq, aq, dsq, csq, ...
Enter    → uses the key: dsq starts, iq selects, d waits for your next key
```

SmartMotion builds the list from your keymaps and from what is registered. So the list includes your own motions and text objects. It leaves out keys that you turned off or mapped to something else.

It uses `vim.ui.select`. If a picker replaces `vim.ui.select` (snacks, telescope-ui-select, fzf-lua, mini.pick), you can search by typing. Without one, `:SmartMotionKeys quote delete` shows only the lines with both words.

### Lists (`gQ`, `gT`)

Show targets in a list instead of with labels:

| Quickfix | Picker | Lists |
|----------|--------|-------|
| `gQf` | `gTf` | Functions in the buffer |
| `gQd` | `gTd` | Diagnostics |
| `gQe` | `gTe` | Errors only |
| `gQg` | `gTg` | Git changes |

SmartMotion uses snacks, Telescope or fzf-lua as the picker, whichever you have. Without any of them, it uses `vim.ui.select`. Set [`picker`](Configuration.md#picker) to choose one. Your own motions can use the picker too. See [Show Targets in a Picker](Building-Custom-Motions.md#show-targets-in-a-picker).

### History Browser (`g.`)

```
Press g. → floating window with pins at top, frecency-ranked entries below, help bar at bottom
→ j/k to navigate with live preview
→ / to search/filter entries
→ press number (1-9) to jump to a pin
→ press letter label to jump to an entry
→ d/y/c to enter action mode, then press label to act on that target without moving there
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

Your history is kept when you restart Neovim. SmartMotion counts your visits, so places you visit often move to the top. See **[Advanced Features: Motion History](Advanced-Features.md#motion-history)** for full details.

### Direct Pin Jumps (`g1`-`g9`)

```
gp at location A → "Pinned (1/9)"
gp at location B → "Pinned (2/9)"
g1 → instantly jumps to location A
g2 → instantly jumps to location B
```

Jump directly to numbered pins without opening the browser.

### Jump to Most Recent (`g0`)

```
Navigate around, use motions...
g0 → instantly jump back to your most recent location
```

This is a quick way to go back without opening the history browser.

### Pins (`gp`)

```
Press gp → "Pinned (1/9)", current location bookmarked
Press gp again at same spot → "Unpinned"
```

You can have up to 9 pins. They are kept when you restart Neovim, and they appear at the top of the history browser with number labels, so you can jump to them right away.

### Pin Slot Assignment (`gp1`-`gp9`)

```
gp3 → current location becomes pin 3, or the next free number if you have fewer than 2 pins
```

This puts your current location in the pin slot you choose and replaces any pin that was there. It helps you keep your pins in the same order.

### Global Pins (`gP`, `gA`-`gZ`)

Global pins are bookmarks that work in all your projects.

```
gP → prompts "Global pin letter (A-Z):" → type "A" → "Global pin A set"
gA → jumps to global pin A (even if it's in a different project)
gPA → directly sets global pin A at cursor (no prompt)
```

Global pins are stored separately from project pins and persist across all Neovim sessions. Use them for frequently-accessed files like your dotfiles, notes, or commonly-edited configs.

**Note:** `gP` (toggle global pin) and `gS` (treesitter incremental select) are reserved. `gPP` and `gPS` can set those two pins, but no key jumps to them.

Some of these keys are also Vim commands, such as `gU`, `gJ`, `gT` and `gI`. They keep working as Vim commands as long as you have no global pin on that letter. To make sure a key always does what it does in Vim, turn it off: `misc = { gU = false }`.

### Multi-Cursor (`gmd`/`gmy`)

```
Press gmd → labels appear on all words → press labels to TOGGLE selection (picked words turn blue)
→ press more labels to select more → press Enter → all selected words deleted
```

Press a label once to select a word, and press it again to deselect it. ESC cancels.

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

You can also give a list of the keys to turn off: `words = { "e", "ge" }`.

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
- Multi-window is turned off automatically in operator-pending mode

---

## Next Steps

→ **[Advanced Features](Advanced-Features.md)**: Flow state, operator-pending details, more

→ **[Build Your Own Motions](Building-Custom-Motions.md)**: Create custom motions

→ **[Configuration](Configuration.md)**: All settings explained
