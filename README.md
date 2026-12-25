# SmartMotion.nvim

```
   _____                      __  __  ___      __  _                          _
  / ___/____ ___  ____ ______/ /_/  |/  /___  / /_(_)___  ____    ____ _   __(_)___ ___
  \__ \/ __ `__ \/ __ `/ ___/ __/ /|_/ / __ \/ __/ / __ \/ __ \  / __ \ | / / / __ `__ \
 ___/ / / / / / / /_/ / /  / /_/ /  / / /_/ / /_/ / /_/ / / / / / / / / |/ / / / / / / /
/____/_/ /_/ /_/\__,_/_/   \__/__/  /_/\____/\__/_/\____/_/ /_(_)__/ /_/|___/_/_/ /_/ /_/
```

A motion framework for Neovim. Enable a motion, enable an operator. They compose automatically.

![SmartMotion in action](assets/smart-motion-showcase.gif)

---

## Quick Start

Needs Neovim 0.13 or newer.

```lua
{
  "FluxxField/smart-motion.nvim",
  opts = {
    presets = {
      words = true,        -- w, b, e, ge
      lines = true,        -- j, k
      search = true,       -- s, S, f, F, t, T, ;, ,
      delete = true,       -- d + any motion
      yank = true,         -- y + any motion
      change = true,       -- c + any motion
      treesitter = true,   -- ]], [[, af, if, ac, ic, aa, ia, fn, saa, gS, R
      objects = true,      -- ii, ai, id, ad, iu, ik, ak, iv, av, ig, ag
      subwords = true,     -- ]w, [w, iS, aS
      surround = true,     -- ds, cs, ys, gza, gzp, visual S + i(/a(/di"/dsq/dst/dsf/etc.
      diagnostics = true,  -- ]d, [d, ]e, [e
      misc = true,         -- g/ g. g1-g9 gp gP gA-gZ gmd gmy (key list, history, pins, multi-cursor)
    },
  },
}
```

Everything is opt-in. Enable only what you want. Disable individual keys within a preset too:

```lua
presets = {
  words = { e = false, ge = false },  -- only w and b
  search = { s = false },             -- keep native s (substitute)
}
```

---

## What Happens When You Use It

**Press `w`.** Labels appear on every word ahead of your cursor. Press a label and you're there. No counting, no guessing. You looked at the word, you pressed `w`, you pressed the label.

**Press `dw`.** Same labels appear. Press one and that word is deleted. Press `w` again instead (`dww`) and the word under your cursor is deleted. `yw`, `cw`, `pw` all work the same way.

**That's the entire mental model.** Motion key shows targets. Label picks one. Operator + motion shows targets and acts on your pick.

---

## Why This Is Different

### Composable operators with zero explicit mappings

Enable `words` and `delete` as presets. Now `dw`, `db`, `de`, `dge` all work. Enable `search` and `df`, `dt`, `dS` work too. Enable `lines` and you get `dj`, `dk`. Every motion preset **multiplies** with every operator preset:

```
11 composable motions  ×  5 operators  =  55+ compositions  (+ surround operators)
         from 16 keys, zero mappings defined
```

Unknown keys fall through to native Vim. `d$`, `d0`, `dG` work exactly as expected.

### Flow State chains motions without labels

Select a target, then press any motion key within 300ms for instant movement with no labels (searches and counts still ask). Chain different motions: `w` → `j` → `b` → `w`, all without hints.

**Hold `w`.** Labels flash once, then it moves word-by-word like native Vim. That's Flow State.

```
w  [labels]  f  → jump        (within 300ms)
                  j  → instant   (within 300ms)
                       b  → instant   (within 300ms)
                            w  → instant
```

### Text objects that work with any operator

`af`, `if`, `ac`, `ic`, `aa`, `ia` are real text objects in operator-pending and visual mode. They work with everything, not just `d`/`y`/`c`:

```
daf   delete a function       gqaf  format a function
yaa   yank an argument        =if   indent a function body
cic   change inside a class   >ac   indent a class
```

### Surround with labeled targets

SmartMotion replaces nvim-surround with something better: **every pair on screen gets a label.**

```
ds(   → labels appear on every () pair → pick one → delimiters deleted
cs(   → labels appear → pick one → delimiters highlight → type replacement
ysaw  → word labels appear → pick one → type ( → wrapped as ( word )
dsq   → labels on all quotes ("/'/`) → pick one → quotes deleted
dst   → labels on all HTML/XML tags → pick one → tags removed
dsf   → labels on all function calls → pick one → unwrapped
cst   → labels on tags → pick one → tag name deleted → insert mode with live sync
csf   → labels on calls → pick one → name deleted → insert mode at name position
```

**The pair you are in needs no label.** Type on as you always did: `cs(]` changes the parentheses around the cursor, `ds((` deletes them, and `ysiw)` wraps the word you are on. Enter takes that one too.

`di(`, `da{`, `ci"`, `vi[` also show labels on every matching pair visible, and `ci((` or `ci(` and Enter takes the one around the cursor. `q` matches any quote type. `t` matches HTML/XML tags. `f` targets function calls for surround operations (while `dif`/`daf` still act on function bodies).

Opening chars add padding (`ysaw(` → `( word )`), closing chars don't (`ysaw)` → `(word)`). Visual mode `S` wraps a selection, `yss)` wraps the line, and `ys` takes Vim's own motions too, like `ys$)`. `gza` is a quick "wrap this word" shortcut.

### Grow your target, or pick several

After picking a target for `ys`, `gza` or `gs`, you can still change what it covers. Dim `+` and `-` show what comes next:

```
ysiw  [word labels] → pick "foo"
  +   → "foo bar"            add the next one (- adds the one before)
  v   → labels again         pick the word to grow to
  ;   → the syntax around it, and again for more (, goes back)
  *   → pick more words      each one gets its own pair
  BS  → undo the last step
  )   → any other key is for the action, here the pair
```

So `ysiwv`, a label and `)` wraps everything from one word to another, and `ysiw*` with five labels and `)` wraps five words one by one. For the word you are on, leave out the first label: `ysiw+)`. Growing also works after `*` in other motions, such as `dw*`.

### You don't have to remember the keys

Stop halfway, and SmartMotion lists what you can press next: the pairs after `ds`, the text objects after `di`, the keys that grow a target. It only shows when you wait (`key_help_delay_ms`, half a second by default), so it is never in the way when you know the keys. which-key cannot show these, because it only knows mappings.

For everything else there is `g/`: a list of every SmartMotion key you have turned on. Type `quote` or `delete` to search, and Enter uses the key you pick. It opens in your own picker (snacks, telescope, fzf-lua, ...) when that handles `vim.ui.select`. `:SmartMotionKeys quote` does the same without a picker.

### Modify the search mid-selection

Other motion plugins lock you in once labels appear. SmartMotion lets you change the search context without cancelling:

```
w  [labels appear]  <M-d>  → labels flip to backward words
w  [labels appear]  <M-w>  → labels expand to all visible windows
w  [labels appear]  <M-h>  → labels move to the end of each word
```

Toggle direction, toggle multi-window, expand scope and flip hint positions while labels are on screen. Add the keys you want to `selection_keys` first. Pipeline-modifying handlers re-run the entire motion pipeline and regenerate labels in place. You can register your own handlers too.

### It's a framework, not just a plugin

Every built-in motion uses the same public API:

```lua
require("smart-motion").motions.register("<leader>j", {
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  map = true,
  modes = { "n", "v" },
})
```

Collector → Extractor → Modifier → Filter → Visualizer → Selection → Action. Every stage is swappable. Register custom collectors, extractors, filters, actions. Build motions that don't exist yet.

---

## All Presets

<details>
<summary><b>Words</b>: <code>w</code> <code>b</code> <code>e</code> <code>ge</code></summary>

| Key  | Mode    | Description                          |
|------|---------|--------------------------------------|
| `w`  | n, v, o | Jump to start of word after cursor   |
| `b`  | n, v, o | Jump to start of word before cursor  |
| `e`  | n, v, o | Jump to end of word after cursor     |
| `ge` | n, v, o | Jump to end of word before cursor    |

Works with any operator in operator-pending mode: `>w`, `gUw`, `=w`

</details>

<details>
<summary><b>Lines</b>: <code>j</code> <code>k</code></summary>

| Key | Mode    | Description                  |
|-----|---------|------------------------------|
| `j` | n, v, o | Jump to line after cursor (supports count: `5j`)  |
| `k` | n, v, o | Jump to line before cursor (supports count: `3k`) |

Works with any operator: `=j`, `gqj`, `>j`

</details>

<details>
<summary><b>Search</b>: <code>s</code> <code>S</code> <code>f</code> <code>F</code> <code>t</code> <code>T</code> <code>;</code> <code>,</code> <code>gs</code></summary>

| Key  | Mode | Description                                          |
|------|------|------------------------------------------------------|
| `s`  | n, o | Live search with labels across all visible text      |
| `S`  | n, o | Fuzzy search: type partial patterns to match words   |
| `f`  | n, o | 2-char find forward (inclusive, line-constrained)    |
| `F`  | n, o | 2-char find backward (inclusive, line-constrained)   |
| `t`  | n, o | 2-char till forward (exclusive, line-constrained)    |
| `T`  | n, o | 2-char till backward (exclusive, line-constrained)   |
| `;`  | n, v | Repeat last f/F/t/T (same direction)                 |
| `,`  | n, v | Repeat last f/F/t/T (reversed direction)             |
| `gs` | n    | Select from one word to another, or several pieces   |

Multi-window: `s` and `S` show labels across all visible splits. Label conflict avoidance ensures labels can't be valid search continuations.

`f`/`F`/`t`/`T` can be made multi-line or multi-window. See [Customizing Motions](#customizing-motions).

</details>

<details>
<summary><b>Operators</b>: <code>d</code> <code>y</code> <code>c</code> <code>p</code> <code>P</code> + any motion</summary>

Press an operator, then any motion key. Labels appear, pick a target, action runs:

| Combo | What it does |
|-------|-------------|
| `dw`  | Labels words after cursor → pick one → delete it |
| `ds`  | Live search → pick match → delete it (without surround preset) |
| `df`  | 2-char find → delete from cursor to target (inclusive) |
| `dt`  | 2-char till → delete from cursor to just before target |
| `dd`  | Delete current line |

All work identically with `y` (yank), `c` (change), `p`/`P` (paste).

Repeat the motion key for the target under cursor: `dww` = delete this word, `yww` = yank this word.

**Remote operations** (cursor stays in place):

| Key   | Description                |
|-------|----------------------------|
| `rdw` | Remote delete word         |
| `rdl` | Remote delete line         |
| `ryw` | Remote yank word           |
| `ryl` | Remote yank line           |

</details>

<details>
<summary><b>Treesitter</b>: <code>]]</code> <code>[[</code> <code>]c</code> <code>[c</code> <code>]b</code> <code>[b</code> + text objects + <code>saa</code> <code>gS</code> <code>R</code></summary>

**Navigation** (multi-window):

| Key   | Mode    | Description                          |
|-------|---------|--------------------------------------|
| `]]`  | n, o    | Jump to next function                |
| `[[`  | n, o    | Jump to previous function            |
| `]c`  | n, o    | Jump to next class/struct            |
| `[c`  | n, o    | Jump to previous class/struct        |
| `]b`  | n, o    | Jump to next block/scope             |
| `[b`  | n, o    | Jump to previous block/scope         |

**Text objects** (work with ANY operator: `daf`, `gqaf`, `=if`, `>ac`):

| Key   | Mode    | Description                          |
|-------|---------|--------------------------------------|
| `af`  | x, o    | Around function                      |
| `if`  | x, o    | Inside function body                 |
| `ac`  | x, o    | Around class/struct                  |
| `ic`  | x, o    | Inside class/struct body             |
| `aa`  | x, o    | Around argument (includes separator) |
| `ia`  | x, o    | Inside argument                      |
| `fn`  | o       | Function name (`dfn`, `cfn`, `yfn`)  |

**Advanced**:

| Key   | Mode       | Description                                    |
|-------|------------|------------------------------------------------|
| `saa` | n          | Swap two arguments                             |
| `gS`  | n, x       | Select the syntax at the cursor (`;` grow, `,` back) |
| `R`   | n, x, o    | Search text → pick match → pick syntax scope   |

Works across Lua, Python, JavaScript, TypeScript, Rust, Go, C, C++, Java, C#, Ruby.

</details>

<details>
<summary><b>Diagnostics</b>: <code>]d</code> <code>[d</code> <code>]e</code> <code>[e</code></summary>

| Key  | Mode | Description                         |
|------|------|-------------------------------------|
| `]d` | n, o | Jump to next diagnostic             |
| `[d` | n, o | Jump to previous diagnostic         |
| `]e` | n, o | Jump to next error                  |
| `[e` | n, o | Jump to previous error              |

Multi-window. Works with operators: `d]d`, `y]e`

</details>

<details>
<summary><b>Git</b>: <code>]g</code> <code>[g</code></summary>

| Key  | Mode | Description                              |
|------|------|------------------------------------------|
| `]g` | n, o | Jump to next git hunk (changed region)   |
| `[g` | n, o | Jump to previous git hunk                |

Works best with [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim). Multi-window.

</details>

<details>
<summary><b>Quickfix</b>: <code>]q</code> <code>[q</code> <code>]l</code> <code>[l</code></summary>

| Key  | Mode | Description                              |
|------|------|------------------------------------------|
| `]q` | n, o | Jump to next quickfix entry              |
| `[q` | n, o | Jump to previous quickfix entry          |
| `]l` | n, o | Jump to next location list entry         |
| `[l` | n, o | Jump to previous location list entry     |

</details>

<details>
<summary><b>Marks</b>: <code>g'</code> <code>gm</code></summary>

| Key  | Mode | Description                                        |
|------|------|----------------------------------------------------|
| `g'` | n, o | Show labels on all marks, jump to selected         |
| `gm` | n    | Set mark at labeled target (prompts for mark name) |

</details>

<details>
<summary><b>Objects</b>: <code>ii</code> <code>id</code> <code>iu</code> <code>ik</code> <code>iv</code> <code>ig</code> and <b>Subwords</b>: <code>]w</code> <code>[w</code> <code>iS</code></summary>

Text objects for ANY operator and visual mode. With `a` instead of `i` they take more:

| Key  | Inside                         | Around                                    |
|------|--------------------------------|-------------------------------------------|
| `ii` | Lines of an indented block     | `ai`: also the lines that open and close it |
| `id` | Number                         | `ad`: also its sign and unit              |
| `iu` | URL                            | `au`: the same                            |
| `ik` | Key of a key and value         | `ak`: also the `=` or `:`                 |
| `iv` | Value of a key and value       | `av`: also the comma or semicolon         |
| `ig` | The whole file, no label needed | `ag`: also blank lines at start and end  |
| `iS` | Part of a name, `Name` in `getName` | `aS`: also the `_` or `-` next to it |

`]w` and `[w` jump to the next and previous part of a name. `d]w`, `c2]w` and other operators work too.

</details>

<details>
<summary><b>Surround</b>: <code>ds</code> <code>cs</code> <code>ys</code> <code>gza</code> <code>gzp</code> <code>S</code> + pair text objects + <code>q</code> <code>t</code> <code>f</code></summary>

**Pair text objects** (work with ANY operator: `di(`, `ya{`, `ci"`, `>a[`):

| Key   | Mode    | Description                          |
|-------|---------|--------------------------------------|
| `i(`  | x, o    | Inside parentheses                   |
| `a(`  | x, o    | Around parentheses                   |
| `i{`  | x, o    | Inside braces                        |
| `a{`  | x, o    | Around braces                        |
| `i[`  | x, o    | Inside brackets                      |
| `a[`  | x, o    | Around brackets                      |
| `i<`  | x, o    | Inside angle brackets                |
| `a<`  | x, o    | Around angle brackets                |
| `i"`  | x, o    | Inside double quotes                 |
| `a"`  | x, o    | Around double quotes                 |
| `i'`  | x, o    | Inside single quotes                 |
| `a'`  | x, o    | Around single quotes                 |
| `iq`  | x, o    | Inside a quote (any type)            |
| `aq`  | x, o    | Around a quote (any type)            |
| `it`  | x, o    | Inside HTML/XML tag                  |
| `at`  | x, o    | Around HTML/XML tag                  |

Closing chars work too: `di)` = `di(`, `da}` = `da{`, etc. So do Vim's names `b` for `(` and `B` for `{`: `dib`, `caB`.

**Surround operators**:

| Key   | Mode | Description                                          |
|-------|------|------------------------------------------------------|
| `ds(` | n    | Delete surrounding parens (leaves content)           |
| `cs(` | n    | Change surrounding parens (prompts for replacement)  |
| `dsq` | n    | Delete a surrounding quote (any type)                |
| `csq` | n    | Change a quote to something else                     |
| `dst` | n    | Delete surrounding HTML/XML tag                      |
| `cst` | n    | Change surrounding tag (in-place, live multi-cursor) |
| `dsf` | n    | Unwrap function call: `print(x)` → `x`              |
| `csf` | n    | Change function name (in-place insert mode)          |
| `ys`  | n    | Add surround: `ysaw`, pick a word, `(` wraps it      |
| `yss` | n    | Surround the line, without its indent                |
| `gza` | n    | Quick surround: word hints → pick → type delimiter   |
| `gzp` | n    | Paste surround: wrap with the pair `ds` last removed |
| `S`   | x    | Surround visual selection (type delimiter to wrap)   |

**Padding**: opening chars add spaces (`ysaw(` → `( word )`), closing chars don't (`ysaw)` → `(word)`). Configure with `surround_pad`.

Unlike native text objects, SmartMotion pair text objects label ALL matching pairs on screen. `di(` shows hints on every `()` pair visible, pick the one you want. For the pair around the cursor, repeat the key (`di((`, `ds((`, `dsqq`) or press Enter. After `cs(` you can also type the replacement straight away: `cs(]`.

**Special surround types**: `t` prompts for a tag name (`ysiw` → pick → `t` → "Tag: " → type `div` → `<div>word</div>`). `f` prompts for a function name. `q` matches all three quote types at once in `ds`, `cs` and text objects. `cst` and `csf` use in-place editing instead of prompts.

**Target expansion**: After picking a target with `ys` or `gza`, press `+` or `-` to add the next or previous one, `v` to grow to a label, `;` to grow to the syntax around it, `*` to pick more, and `BS` to undo. Wrap multiple words in one go: `ysaw` → pick → `++` → `(` → `( three words here )`.

</details>

<details>
<summary><b>Misc</b>: history, pins, global pins, multi-cursor</summary>

| Key          | Mode | Description                                          |
|--------------|------|------------------------------------------------------|
| `g/`         | n    | Search every SmartMotion key you have turned on |
| `g.`         | n    | History browser with pins, frecency, preview, search, remote actions (needs [nui.nvim](https://github.com/MunifTanjim/nui.nvim)) |
| `g0`         | n    | Jump to most recent location                         |
| `g1`-`g9`   | n    | Jump to pin 1-9                                      |
| `gp`         | n    | Toggle pin at cursor (up to 9)                       |
| `gp1`-`gp9` | n    | Set pin at specific slot                             |
| `gP`         | n    | Toggle global pin (cross-project, prompts A-Z)       |
| `gA`-`gZ`   | n    | Jump to global pin. Native `gU`, `gJ` and others work until you pin that letter |
| `gmd`        | n    | Multi-cursor delete: toggle-select, Enter to delete  |
| `gmy`        | n    | Multi-cursor yank: toggle-select, Enter to yank      |

**Pins workflow:** `gp` at main file → `gp` at test file → `gp` at config → now `g1` = main, `g2` = tests, `g3` = config.

**Global pins** use `gA`-`gZ` (not `gP` and `gS`), and native keys such as `gU` and `gJ` keep working as long as you have no pin on that letter.

</details>

---

## Operator-Pending Mode

SmartMotion motions work with **any Vim operator**:

```
>w    indent to labeled word       gUw   uppercase to labeled word
=j    auto-indent to labeled line  gqj   format to labeled line
>]]   indent to labeled function   zf]]  fold to labeled function
```


---

## Multi-Window

`s`, `S`, treesitter jumps, diagnostic, git, quickfix, and mark motions show labels across all visible splits. Select a label in another window and jump there.

Word and line motions stay in the current window, and `f`, `F`, `t`, `T` on the cursor line. See [Customizing Motions](#customizing-motions) for multi-window overrides.

---

## Customizing Motions

Every motion is **Collector -> Extractor -> Filter -> Visualizer -> Selection -> Action**. Swap any part:

```lua
presets = {
  search = {
    f = { filter = "filter_words_after_cursor" },  -- make f multiline
    F = { filter = "filter_words_before_cursor" },  -- make F multiline
  },
}
```

Here's a taste of what you can change with a single override:

| I want to...                        | Change this   | Example override                             |
|-------------------------------------|---------------|----------------------------------------------|
| Make `f` single-char                | extractor     | `extractor = "text_search_1_char"`           |
| Make `f` multiline                  | filter        | `filter = "filter_words_after_cursor"`       |
| Make `f` a live search              | extractor     | `extractor = "live_search"`                  |
| Jump to camelCase boundaries        | options       | `options = { word_pattern = require("smart-motion.consts").SUBWORD_PATTERN }` |
| Make word jump bidirectional        | filter        | `filter = "filter_words_around_cursor"`      |
| Delete without moving cursor        | action        | `action = "remote_delete"`                   |
| Make any motion cross-window        | options       | `options = { multi_window = true }`          |
| Auto-jump to closest target         | selection     | `selection = "select_first"`                 |
| Match by vim regex instead of TS    | collector     | `collector = "patterns"`, `extractor = "pass_through"`, `options = { patterns = { "\\v\\f+" } }` |
| Adapt per filetype                  | when          | `when = { filetype = { gitcommit = { ... } } }` |
| Customize labels for a motion       | keys          | `keys = "fdsarewq"`                          |
| Exclude keys from labels            | exclude_keys  | `exclude_keys = "jk"`                        |

See the [Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Recipes) guide for 20+ practical examples, or [Advanced Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Recipes) for treesitter motions, custom text objects, and composable operators.

---

## What You're Replacing

With all presets enabled, SmartMotion consolidates:

```
flash.nvim          →  search, treesitter, labels
nvim-surround       →  ds, cs, ys, visual S + pair text objects + tags + function calls
harpoon             →  pins (g1-g9, gp) + history (g.)
nvim-treesitter-    →  af/if/ac/ic/aa/ia text objects
  textobjects
mini.ai             →  around/inside objects
```

One plugin, one config. Your pins know about your history. Your text objects work with flow state. Your operators compose with motions you haven't thought of yet.

---

## Honest Comparison

<details>
<summary>Feature matrix vs hop, leap, flash</summary>

| Feature | hop | leap | flash | SmartMotion |
|---------|-----|------|-------|-------------|
| Word/line jumping | yes | yes | yes | yes |
| 2-char search | | yes | yes | yes |
| Live incremental search | | | yes | yes |
| Fuzzy search | | | yes | yes |
| Treesitter navigation | partial | yes | yes | yes |
| Treesitter text objects | | | | yes |
| Surround (ds/cs/ys) | | | | yes |
| Pair text objects (di(/a{) | | | | yes |
| Target expansion | | | | yes |
| Composable d/y/c/p | partial | partial | partial | full |
| Remote operations | partial | yes | yes | yes |
| Multi-window | yes | yes | yes | yes |
| Operator-pending mode | yes | yes | yes | yes |
| Label conflict avoidance | not needed | not needed | yes | yes |
| Flow state chaining | | | | yes |
| Multi-cursor selection | | | | yes |
| Argument swap | | | | yes |
| Visual range selection | | | | yes |
| Motion history + pins | | | | yes |
| Global cross-project pins | | | | yes |
| Extensible pipeline | | | | yes |
| Build custom motions | limited | limited | limited | full |

</details>

### When to choose something else

**[leap.nvim](https://codeberg.org/andyg/leap.nvim)**: The 2-character search UX is beautifully refined. If that's your primary motion pattern, leap's polish is hard to beat.

**[flash.nvim](https://github.com/folke/flash.nvim)**: The most feature-complete alternative. Excellent treesitter integration, large community. If you're happy with flash, it's a great plugin.

**[hop.nvim](https://github.com/smoka7/hop.nvim)**: Simpler and battle-tested. If you just need word/line jumping with hints, hop does its job with less surface area.

SmartMotion wouldn't exist without these plugins. See [Why SmartMotion](https://github.com/FluxxField/smart-motion.nvim/wiki/Why-SmartMotion) for the full story.

---

## Configuration

```lua
{
  keys = "fjdksleirughtynm",        -- label characters, home row first
  flow_state_timeout_ms = 300,       -- chaining window, 0 to disable
  dim_background = true,              -- dim non-target text
  auto_select_target = false,        -- auto-jump on single target
  native_search = true,              -- labels during / search
  count_behavior = "target",         -- "target" or "native", see Count Behavior
  history_max_size = 100,             -- persistent history entries
  open_folds_on_jump = true,         -- open folds at target position
  save_to_jumplist = true,           -- save position to jumplist before jumping (j/k excluded to match native vim)
  max_pins = 9,                      -- maximum pin slots
  search_timeout_ms = 500,           -- auto-proceed after typing in search
  search_idle_timeout_ms = 2000,     -- exit search with no input
  key_help_delay_ms = 500,           -- list the next keys when you wait this long, false for never
  surround_pad = "opening",          -- "opening", "closing", or false
  expansion_keys = {                  -- keys for a target you have picked
    ["+"] = "expand_forward",
    ["-"] = "expand_backward",
    v = "expand_to_label",
    [";"] = "expand_to_node",
    [","] = "shrink_to_node",
    ["<BS>"] = "shrink",
    ["*"] = "multi_select",
  },
  yank_highlight_duration = 150,     -- yank flash duration (ms)
  history_max_age_days = 30,         -- prune history entries older than this
  selection_keys = {                  -- key-action map during label selection
    ["<CR>"] = "select_first",       -- Enter picks the closest target
    ["*"] = "multi_select",          -- pick several targets, Enter confirms
  },
  multi_select = {                    -- pick several targets with a count (d3w: pick 3 labels)
    enabled = false,
    unlimited_on_zero = false,        -- without a count too: pick any number, Enter confirms
  },
}
```

### Selection Keys

During label selection, special keys can trigger actions instead of picking a label. `<CR>` (closest target) and `*` (pick several targets) are enabled by default. Enable the others to modify the search mid-selection:

```lua
selection_keys = {
    ["<CR>"]   = "select_first",         -- Enter picks the closest target
    ["*"]      = "multi_select",         -- Pick several targets, Enter confirms
    ["<M-h>"]  = "toggle_hint_position", -- Flip hints between start/end of targets
    ["<M-d>"]  = "toggle_direction",     -- Flip search direction (forward/backward)
    ["<M-w>"]  = "toggle_multi_window",  -- Toggle single/multi-window
    ["<M-e>"]  = "expand_search_scope",  -- Double the search scope
}
```

Disable all selection keys with `selection_keys = false`. Remap to different keys by changing the key string. See [Configuration: Selection Keys](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration#selection-keys) for custom handlers.

See [Configuration](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration) for the full reference.

---

## Documentation

- [Presets Guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Presets): every preset explained in detail
- [Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Recipes): customize built-in motions with practical examples
- [Advanced Recipes](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Recipes): treesitter motions, text objects, and composable operators
- [Migration Guide](https://github.com/FluxxField/smart-motion.nvim/wiki/Migration): coming from flash, leap, hop, or mini.jump
- [Advanced Features](https://github.com/FluxxField/smart-motion.nvim/wiki/Advanced-Features): flow state, operator-pending, multi-window, history browser
- [Building Custom Motions](https://github.com/FluxxField/smart-motion.nvim/wiki/Building-Custom-Motions): create your own with the pipeline API
- [Pipeline Architecture](https://github.com/FluxxField/smart-motion.nvim/wiki/Pipeline-Architecture): how the framework works internally
- [API Reference](https://github.com/FluxxField/smart-motion.nvim/wiki/API-Reference): full module and motion_state reference
- [Configuration](https://github.com/FluxxField/smart-motion.nvim/wiki/Configuration): all settings

---

## License

[GPL-3.0](https://www.gnu.org/licenses/gpl-3.0.html)

Built by [FluxxField](https://github.com/FluxxField)
