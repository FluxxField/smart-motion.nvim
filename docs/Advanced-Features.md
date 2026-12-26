# Advanced Features

Deep dive into SmartMotion's advanced capabilities.

---

## Flow State

Labels are the quickest way to a word across the screen, and in the way when you only want the next one. Flow state is a simple answer to that: **while you keep moving, SmartMotion skips the labels and takes the next target.**

So you can hold `w`, and it walks through the text like Vim's own `w`. `b`, `e`, `j` and `k` do the same. Pause, and the labels are back for when you want to aim.

![After a label, w and j just move](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/flow.svg)

### What You Press Decides

Labels come up at once after `w`. What you press next says what you meant:

| After `w`, press | What happens |
|------------------|--------------|
| A label | You go to that word. You are in flow now |
| `w` again | You take one step, to the next word. You are in flow now |
| Another key that is no label, like `x` | You take one step, and the key does its normal job there: [more below](#keys-that-are-no-label) |
| `Esc` | You stay where you are |

In flow, `w`, `b`, `e`, `j`, `k`, `]]` and the others move at once, without labels. Every step gives you another 300ms for the next one. Pause for longer, and the next motion shows labels again.

This is what that looks like with real times:

```
time     you press    what happens
0 ms     w            labels come up
900 ms   j            j is a label: you go to that word
1050 ms  w            150 ms later: next word, no labels
1180 ms  b            130 ms later: back a word, no labels
1300 ms  j            120 ms later: a line down, no labels
2000 ms  w            700 ms later: labels come up
```

At 900 ms you took your time to read the label, and that is fine. The clock starts again when you pick one. And the two `j`s are not the same: with labels on the screen `j` is a label, and in flow it is the motion.

Holding a key down is the same thing: the key repeats, so you walk until you let go. The first press shows the labels, and from the second on you stop where Vim stops. That is why a motion never uses its own key as a label.

### Under the Hood

Skip the labels, take the next target. To know when, SmartMotion keeps one number: the time of your last motion. There is no mode to enter or leave, and no timer that runs.

1. **A motion starts.** SmartMotion compares the time with that number, and then stores the new time.
2. **It finds the targets.** This part is always the same. The collector, extractor, modifier and filter of the motion run, and give a list of places to go.
3. **300ms or more since the last motion?** The visualizer draws the labels, and SmartMotion waits for a key. The key you press stores the time again.
4. **Less than 300ms?** It skips the labels and the waiting, and takes the closest target.
5. **The action runs.** For `w` it moves the cursor.

A few things follow from that:

- **You can mix motions.** The number belongs to the plugin and not to a key, so `w` → `j` → `b` is one walk.
- **Your own motions flow too.** They run through the same steps, so there is nothing to add.
- **You never wait for it.** Labels do not hold off for 300ms to see whether you go on, like a mapping does with `timeoutlen`.
- **`Esc` during labels clears the number,** so the next motion shows labels, however fast you press it.

The code is in `core/flow_state.lua` (the number) and `core/engine/init.lua` (the choice).

### What Never Skips Labels

Flow can only move you. These always ask, also in the middle of a walk:

- **Operators.** `dw` right after a jump shows its labels, so it never deletes something you did not pick.
- **Searches.** `f`, `t`, `s` and `S` need their text first.

A count wins over flow as well: `3w` goes three words.

### Keys That Are No Label

`ea` in Vim is "append to this word". Here `e` shows labels, and `a` is none of them, so SmartMotion goes to the end of the word and then lets `a` do its work. The same goes for `wx`, `bcwwname`, `jA;`, `w.` and everything else that starts with a key that is no label, also in visual mode (`vec`) and for your own mappings.

- **Which motions:** `w` `b` `e` `ge` `j` `k` `f` `F` `t` `T` `;` `,`. For your own motions, set [`jump_on_other_keys`](API-Reference.md#label-customization-fields).
- **Not after an operator.** `dw` changes text, so a key that is no label cancels it.
- **Keys that are labels stay labels.** With the default `keys`, those are `f` `j` `d` `k` `s` `l` `e` `i` `r` `u` `g` `h` `t` `y` `n` `m`. So `bi` goes to the word labelled `i`. Once you are in flow there are no labels, and `wwi` inserts.

To free a key for this, take it out of the labels of a motion:

```lua
presets = {
  words = {
    b = { exclude_keys = "i" }, -- bi inserts in front of the word
  },
}
```

To have such a key only cancel the motion, as in v2.0:

```lua
presets = {
  words = {
    e = { options = { jump_on_other_keys = false } },
  },
}
```

### Configuration

```lua
flow_state_timeout_ms = 300  -- default
flow_state_timeout_ms = 500  -- more time between two steps
flow_state_timeout_ms = 150  -- labels come back sooner
flow_state_timeout_ms = 0    -- no flow: every motion shows labels
```

If labels come up while you are still walking, make it longer. If you miss them when you want to aim, make it shorter.

---

## Repeat Motion Key (Quick Action)

When using composable operators (`d`, `y`, `c`), pressing the motion key shows labels on all targets. The operator **jumps to the selected target** and then performs its action. But what if you just want to act on the target under your cursor?

**Repeat the motion key.** The third keystroke being the same as the second means "act here":

```
dww    jump to and delete the word under cursor
yww    jump to and yank the word under cursor
cww    jump to and change the word under cursor
djj    jump to and delete the current line target
```

### Why Not Just Act Instantly?

A naive approach would be to immediately act on the cursor target when you type `dw`. But then you'd never see labels, and you couldn't pick a *different* word to delete. By always showing labels first, you get both options:

- **`dw` + label**: jump to and delete a specific word anywhere on screen
- **`dww`**: jump to and delete the word right here

### How It Works

1. Type `dw`. The infer system reads `w`, looks up the composable `w` motion, inherits its extractor/filter/visualizer, runs the pipeline, and labels appear on all word targets
2. The motion key (`w`) is **excluded from the label pool**. It's reserved for quick action
3. Press `w` again. The target under your cursor is selected, cursor jumps there, and the action runs
4. Or press any label key. That target is selected instead

There's no timeout. You can take as long as you want to read the labels before deciding. It also works on the last word of the file, where there is nothing ahead to label.

### Works With All Motions

Any single-character composable motion key works with the repeat pattern:

```
dw + w = delete word here       dw + label = delete word there
dj + j = delete line here       dj + label = delete line there
yw + w = yank word here         yw + label = yank word there
cw + w = change word here       cw + label = change word there
```

After a search (`dfab`, `dtab`) there is no such key, because it can be a label there. Use Enter for the closest match.

---

## Selection Handlers

During label selection, special keys can trigger **selection handlers**: registered actions that modify the selection flow. See [Configuration](Configuration.md#built-in-handlers) for the full list.

### Select First / Select Last

Press `<CR>` during label selection to instantly select the first target. This bridges the gap between SmartMotion's label-based selection and vanilla Vim behavior.

Search motions like `f`, `t`, and `s` always require reading and pressing a label, even when you want the closest match. Unlike `dww` (repeat the motion key) or flow state (`jj`), there's no quick shortcut for "just give me the first one."

```
fa<CR><CR>    jump to the first "a" (vanilla f behavior)
ta<CR><CR>    jump to just before the first "a" (vanilla t behavior)
sa<CR><CR>    jump to the first "a" on screen
dw<CR>        delete the first word target
```

Searches need two: the first `<CR>` ends the typing (a short pause does that too), the second takes the first target.

`select_last` does the inverse — selects the furthest target. Not mapped by default; add it to your config:

```lua
selection_keys = {
    ["<CR>"] = "select_first",
    ["<S-CR>"] = "select_last",
}
```

### Multi-Select

Press `*` during label selection to pick several targets. Enter confirms:

```
dw*  then labels, then <CR>     delete all the picked words
```

See **[Configuration: Multi-Select](Configuration.md#multi-select)**.

### Toggle Hint Position

Flips hint labels between the start and end of each target. The cursor then lands on that end too. Not mapped by default:

```lua
selection_keys = {
    ["<CR>"] = "select_first",
    ["<M-h>"] = "toggle_hint_position",
}
```

Press the toggle key during label selection — hints re-render at the opposite end of each target. Press it again to flip back. Then pick your label as usual.

### Pipeline-Modifying Handlers

Some selection handlers can re-run the entire motion pipeline during label selection.
This lets you change the search context without cancelling and re-triggering the motion.

**Built-in pipeline-modifying handlers:**

- `toggle_direction` (`<M-d>`) — Flip between forward and backward search. Press during
  `w` labels to switch to backward words. Searches that look in both directions, like `s`, stay the same.

- `toggle_multi_window` (`<M-w>`) — Toggle between single-window and multi-window target
  collection. Expand a word motion to show targets across all visible windows.

- `expand_search_scope` (`<M-e>`): Double how many lines are searched (`max_lines`). This is for
  custom motions that look beyond the screen. The built-in motions stop at the visible lines.

**How it works:** When these handlers are triggered, the plugin:
1. Resets targets and labels
2. Re-runs the pipeline with the modified `motion_state`
3. Regenerates and renders new hint labels
4. Returns to the selection loop for your next keypress

If the re-run produces no targets (e.g., toggling direction when nothing is behind the
cursor), the motion cancels gracefully.

### Relationship to Other Shortcuts

SmartMotion has several ways to "skip" or modify label selection:

| Method | How | Best for |
|--------|-----|----------|
| **Flow state** | Press motion key quickly after a previous motion | Chaining motions (`w` → `w` → `j`) |
| **Repeat motion key** | Press motion key during labels (`dww`) | Acting on cursor target |
| **Any other key** | Press a key that is no label after a motion (`ea`, `wx`) | Editing at the next word or line |
| **Select first target** | Press `<CR>` during labels | Picking the first target |
| **Multi-select** | Press `*` during labels | Acting on several targets |
| **Toggle hint position** | Press configured key during labels | Reading obscured text |
| **Toggle direction** | Press `<M-d>` during labels | Flipping search direction |
| **Toggle multi-window** | Press `<M-w>` during labels | Expanding to all windows |
| **Expand search scope** | Press `<M-e>` during labels | Reaching further targets in custom motions |

All coexist. Selection keys are checked before the repeated motion key, so do not use a motion key in `selection_keys`.

### Configuration

`<CR>` → `select_first` and `*` → `multi_select` are enabled by default. Enable the others by adding them to `selection_keys`:

```lua
-- Default
selection_keys = {
    ["<CR>"] = "select_first",
    ["*"] = "multi_select",
}

-- Enable all handlers
selection_keys = {
    ["<CR>"]   = "select_first",
    ["<S-CR>"] = "select_last",
    ["<M-h>"]  = "toggle_hint_position",
    ["<M-d>"]  = "toggle_direction",
    ["<M-w>"]  = "toggle_multi_window",
    ["<M-e>"]  = "expand_search_scope",
}

-- Disable
selection_keys = false
```

See **[Configuration: Selection Keys](Configuration.md#selection-keys)** for details.

---

## Operator-Pending Mode

SmartMotion motions work with **any vim operator**.

### Examples

```
>w     indent from cursor to labeled word
<j     dedent from cursor to labeled line
gUw    uppercase from cursor to labeled word
guw    lowercase from cursor to labeled word
=j     auto-indent from cursor to labeled line
gqj    format paragraph from cursor to labeled line
!w     filter through external command
zf]]   create fold from cursor to labeled function
```

### How It Works

1. You type an operator (`>`, `gU`, `=`, etc.)
2. Vim enters operator-pending mode
3. You press a SmartMotion key (`w`, `j`, `]]`)
4. Labels appear
5. You select a target
6. Cursor moves to target
7. Operator applies from original cursor to new position

`Esc`, or a key that is not a label, cancels the operator too. Nothing changes.

### What the Operator Covers

The same as in Vim:

| Motion | The operator covers |
|--------|---------------------|
| `w`, `b`, `s`, `S`, `]]`, `]d`, `]g` and other jumps | Up to the target, without its first character |
| `t`, `T` | Up to the match |
| `f`, `e`, `ge` | The match, or the last character of the word, as well |
| `j`, `k` | Whole lines |
| Text objects | The object you pick |

Closed folds are taken whole. A count skips the labels: `>3j`, `gU2w`.

### Which Motions Support It

All **jump-only** motions register in `"o"` mode:

- `w`, `b`, `e`, `ge` (words)
- `j`, `k` (lines)
- `s`, `S`, `f`, `F`, `t`, `T`, `;`, `,` (search)
- `]w`, `[w` (subwords)
- `]]`, `[[`, `]c`, `[c`, `]b`, `[b` (treesitter navigation)
- `]d`, `[d`, `]e`, `[e` (diagnostics)
- `]g`, `[g` (git)
- `]q`, `[q`, `]l`, `[l` (quickfix)
- `g'` (marks)

### Which Motions Don't

SmartMotion's **own operators** and **standalone actions** are not in `"o"` mode:

- `d`, `y`, `c`, `p`, `P` (composable operators)
- `dt`, `yt`, `ct` (until operations)
- `rdw`, `rdl`, `ryw`, `ryl` (remote operations)
- `saa` (swap)
- `gs` (visual select)
- `gmd`, `gmy` (multi-cursor)
- `gm` (set mark)

**Note:** Treesitter text objects (`af`, `if`, `ac`, `ic`, `aa`, `ia`, `fn`) **are** registered in `"o"` mode. They work with any operator via operator-pending composition.

These handle their operations internally.

### Special Behaviors

In operator-pending mode:
- **No centering**: `jump_centered` becomes plain `jump`
- **Multi-window disabled**: operators expect same-buffer movement
- **Till motions work**: `dt)` deletes to just before `)`, as expected
- **`w` is exclusive**: `dw` stops before the first character of the target word, matching native vim. `b`, `e`, and `ge` also match their native equivalents.

### Different in One Mode

A motion can work differently in some modes. The built-in `w` stops before the target in operator-pending mode, and is not affected in normal or visual mode:

```lua
modes = { "n", "x", "o" },
when = {
  operator_pending = { options = { exclude_target = true } },
}
```

See [When Something Differs](Building-Custom-Motions.md#when-something-differs).

---

## Multi-Window

Search, navigation, and diagnostic motions show labels across **all visible windows**.

### How It Works

1. Motion triggers with `multi_window = true`
2. Collector runs for each visible (non-floating) window
3. Each target gets `metadata.winid` and `metadata.bufnr`
4. Current window's targets get label priority (closer = shorter labels). When two windows show the same text, it has one label
5. Selecting a target in another window:
   - Switches to that window
   - Moves cursor to target position

![Labels in every window](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/windows.svg)

### Which Motions Use It

**Enabled by default:**
- `s`, `S`, `;`, `,`, `gs` (search)
- `]]`, `[[`, `]c`, `[c`, `]b`, `[b` (treesitter navigation)
- `]d`, `[d`, `]e`, `[e` (diagnostics)
- `]g`, `[g` (git)
- `]q`, `[q`, `]l`, `[l` (quickfix)
- `g'`, `gm` (marks)

**Single-window only:**
- `w`, `b`, `e`, `ge` (words): directional within one buffer
- `j`, `k` (lines): directional within one buffer
- `f`, `F`, `t`, `T`: the cursor line only

### Directional Filters

Directional filters (`filter_words_after_cursor`, etc.) apply only to the current window. Targets from other windows pass through. They're shown regardless of "direction" since direction is relative to your cursor.

### Custom Motions with Multi-Window

```lua
require("smart-motion").motions.register("<leader>s", {
  collector = "lines",
  extractor = "live_search",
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

---

## Till Motions and Repeat

### Till (`t`/`T`)

Till motions place the cursor **before** the match, not on it.

```
t)  then a label: jump to just BEFORE that )
T(  then a label: jump to just AFTER that (
```

They read up to two characters. After one, press `<CR>` or pause briefly to go to the labels.

This is perfect for operations like `dt)` (delete to, but not including, the closing paren).

### Repeat (`;`/`,`)

After any `f`, `F`, `t`, or `T`:

- `;` - repeat same direction, show labels
- `,` - repeat reversed direction, show labels

They work in normal and visual mode and after an operator (`d;`), with a count (`3;`), and `.` repeats them.

Unlike native vim, these show **labels** for selection rather than jumping to the next match. You choose which match to go to.

Works across windows when multi-window is enabled.

---

## Native Search Labels

SmartMotion enhances vim's built-in `/` and `?` search.

### How It Works

1. Press `/` and start typing
2. Matches highlight incrementally
3. Labels appear on matches as you type
4. Press Enter. Cmdline closes, labels remain
5. Press a label to jump, or any other key. A key that is no label does what it always does

`n` and `N` are Vim's own and show no labels.

### Toggle

Press `<C-s>` during search to toggle labels on/off.

### Configuration

```lua
native_search = true   -- enabled (default)
native_search = false  -- disabled
```

### Not Available In

- Operator-pending and visual mode, where the search has to stay Vim's own
- Searches that are more than plain text, like `/\v(foo|bar)`

---

## Label Conflict Avoidance

In search modes, labels are chosen to avoid ambiguity.

### The Problem

You're searching for "fu". There's a match "fun" in the buffer. If the label is "n", you can't tell if pressing "n" means:
- Select this target (the label)
- Continue typing "fun" (extending search)

### The Solution

SmartMotion excludes characters that could be valid search continuations from the label pool. If the next character after a match is "n", "n" won't be used as a label.

### Where It Applies

- `s` / `S` (live search / fuzzy search)
- `f` / `F` / `t` / `T`
- `/` / `?` (native search)
- `R` (treesitter search)

---

## Visual Range Selection

`gs` selects from one word to another, across windows and with all the keys of [Target Expansion](#target-expansion).

### How It Works

1. Press `gs`. Labels appear on all words
2. Pick the first word, or press Enter for the closest one
3. Labels show again. Pick the last word, or press Enter for only the first one
4. Press any key to go on in visual mode with that key. Enter only selects

The order does not matter: the last word can be before the first one. Both have to be in the same buffer. If they are in another window, the cursor moves there.

### Several Pieces

Press `*` to pick more pieces, and Enter when you have them. Visual mode can only select one, so SmartMotion waits for what to do with them:

| Key | What it does with every piece |
|-----|-------------------------------|
| `d`, `x` | Delete |
| `y` | Yank |
| `c`, `s` | Change, you type the text once |
| `S` | Wrap in the pair you type next |

---

## Argument Swap

`saa` swaps two treesitter arguments.

### How It Works

1. Press `saa`
2. Labels appear on all arguments in the buffer
3. Pick the first argument. It highlights
4. Labels re-render for second pick
5. Pick the second argument
6. Text swaps between them

![saa swaps two arguments](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/swap-arguments.svg)

### Implementation Detail

The later position is replaced first to avoid offset corruption. After the first pick, arguments inside it get no label, because those cannot trade places with it.

---

## Multi-Cursor Selection

`gmd` (delete) and `gmy` (yank) provide toggle-based multi-selection.

### How It Works

1. Press `gmd` or `gmy`
2. Labels appear on all words
3. Press labels to **toggle** selection (blue highlight)
4. Press more labels to select more
5. Press Enter to confirm, ESC to cancel
6. Action applies to all selected

### For Delete (`gmd`)

Targets are processed bottom-to-top to maintain position stability.

### For Yank (`gmy`)

Selected text is joined with newlines and placed in the register, `"` or the one you typed. `gmd` does the same with what it deletes.

### Two-Character Labels

Double-char labels work. Press first char, then second to toggle.

---

## Treesitter Incremental Select

`gS` selects the syntax at the cursor, and grows from there.

### How It Works

1. Press `gS`. The smallest piece of syntax at the cursor is selected. In visual mode it also starts at the cursor
2. Press `;` to grow to the syntax around it, as often as you like
3. Press `,` to go back
4. Press any other key to go on in visual mode with that key. Enter only selects, ESC cancels

The other keys of [Target Expansion](#target-expansion) work too. `;` is also available after `gs`, `ys` and `gza`, so `ysiw;)` wraps the syntax around the word you are on. It needs a treesitter parser for the language, and works in code inside other code, like a script in HTML.

![A picked word grows to the syntax around it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/grow.svg)

---

## Treesitter Search

`R` searches for text and lets you select the surrounding syntax node at any level of the tree.

### Two-Phase Selection

Unlike Flash's single-step approach (which labels all ancestor nodes of all matches at once), SmartMotion uses a deliberate two-phase flow:

**Phase 1 - Pick the match:**
1. Press `R` (or `dR`, `yR`, `cR`)
2. Type search text
3. Labels appear on the smallest named node at each match
4. Select a label to choose which match you care about

**Phase 2 - Pick the scope:**
1. Labels appear on all ancestor nodes (identifier → statement → block → function → class, etc.)
2. Select which level of the tree to operate on
3. If there are no ancestors above (already at root), the match target is used directly

### Why Two Phases?

With many matches, Flash's single-step can flood the screen with labels, since every match generates labels for itself AND all its ancestors simultaneously. SmartMotion's approach narrows down first (which match?), then shows a clean set of ancestors (how much to select?).

The end result is identical: the operator applies to the full treesitter node range you select. The path to get there is just more deliberate.

### In Normal/Visual Mode

```
Press R → type "config" → labels on matches → pick one → labels on ancestors → pick scope → visual selection
```

### With Operators (`dR`, `yR`, `cR`)

```
dR → type "error" → pick match → pick ancestor → entire node deleted
yR → type "func" → pick match → pick ancestor → entire node yanked (with highlight flash)
cR → type "name" → pick match → pick ancestor → node deleted, insert mode
```

Cursor moves to the target start, and for yank operations, the full multiline range flashes to confirm what was copied.

---

## Scope Motions

`]b` and `[b` jump to control flow and loop boundaries.

### Supported Structures

- **Control flow:** if, switch, match, case, else, elif
- **Loops:** for, while, do, repeat, loop
- **Exception handling:** try, catch, except, finally
- **Blocks/closures:** block, lambda, closure, with, do_block

### Works Across Languages

Uses broad node type lists that match across Lua, Python, JavaScript, TypeScript, Rust, Go, C, C++, Java, Ruby.

### Works in Operator-Pending

```
>]b   indent to next block
d[b   delete to previous block
```

---

## Textobject System

SmartMotion has a dedicated textobject registry, separate from the composable motion registry. The same key can exist in both registries because they're consulted in different contexts: `f` as a composable motion is 2-char find, while `f` as a textobject is function.

### How the Registry Works

Each textobject registers once, and says in `when` what differs for inside, around and surround:

```lua
-- How the "(" textobject is defined internally
["("] = {
    collector = "pairs",
    extractor = "pairs",
    when = {
        inside   = { options = { pair_scope = "inside" } },
        around   = { options = { pair_scope = "around" } },
        surround = { options = { pair_scope = "surround", is_surround = true } },
    },
    default = "around",
}
```

When you type `di(`, the system resolves `(` in the textobject registry, and applies its `inside` case. The pipeline then collects all `()` pairs, extracts the content between delimiters, labels them, and the `d` operator deletes your selection.

With a count, `d2i(` takes the pair one level further out than the one you are in, without labels.

Treesitter textobjects (`f`, `c`, `a`) and pair textobjects (`(`, `[`, `{`, `<`, `"`, `'`, `` ` ``) share the same registry. Both kinds work with `i`/`a` prefixes, with any vim operator, and in visual mode.

### Key Resolution (`i`/`a` Prefix)

When an infer operator (`d`, `y`, `c`, `ys`, `ds`, `cs`) reads the next key, the **key resolver** buffers input and resolves it in priority order:

1. **Pre-set `textobject_key`**: Some operators (like `ds` and `cs`) pre-set which textobject mode to use (`surround`). The next character is looked up directly in the textobject registry.
2. **`i`/`a` prefix**: If the first character is `i` or `a`, the resolver reads the next character and checks the textobject registry. `di(` resolves as delete + inside + `(` textobject.
3. **Composable motion**: Otherwise, multi-char resolution with `timeoutlen` handles composable motions (`dw`, `dfn`, etc.).
4. **Fallback**: If nothing matches, the key sequence is fed back to vim for native handling (`diW`, `da"` with no registered textobject, etc.). For an operator that Vim does not have, like `ys`, Vim finds the text and the operator's own action gets it (`ysiW`, `ys$`).

This means `i` and `a` are **not consumed** when they don't match a registered textobject. Type `diG` and the `i` prefix reads `G`, finds no textobject, and the full sequence `iG` feeds back to vim as a native text object.

### Dual-Level `i`/`a` Handling

The `i`/`a` prefix is handled at two levels:

- **In infer operators** (`d`, `y`, `c`): The key resolver detects the prefix and routes to the textobject registry. This is how `dif` (delete inside function) works.
- **In native vim operators and visual mode**: The `textobject_keymaps` module registers `i` and `a` in `x` and `o` modes. When you type `vif` or `=af`, the keymap reads the next character, checks the textobject registry, and either runs the SmartMotion pipeline or falls back to native vim.

Both paths converge on the same textobject pipeline. Labels appear, you pick a target, and the operator applies.

---

## Surround Operations

The `surround` preset provides `ds`, `cs`, `ys`, `gza`, `gzp`, and visual `S`.

### Labels, or the Pair You Are In

While the labels show, a delimiter key does not pick a label. It takes the pair or word at the cursor and is then used as the answer to the next question:

```
cs(]    the () around the cursor becomes []
ds((    the () around the cursor is deleted
ysiw)   the word under the cursor is wrapped
```

Enter takes the same target, for answers that are letters: `cs"<CR>t` asks for a tag. The options behind this are [`skip_label_keys`](API-Reference.md#label-customization-fields) and `allow_quick_action`, so your own operators can do it too.

### Delete Surround (`ds`)

```
ds(   labels all () pairs → pick one → delimiters removed
ds"   labels all "" pairs → pick one → quotes removed
ds{   labels all {} pairs → pick one → braces removed
```

`ds` pre-sets `textobject_key = "surround"` so the next character is looked up directly in the textobject registry. No `i`/`a` prefix is needed. The textobject's `surround` overrides activate, the pipeline collects all matching pairs, and you pick which one to act on.

### Change Surround (`cs`)

```
cs(   labels all () pairs → pick one → delimiters highlight → type replacement char
cs"   labels all "" pairs → pick one → quotes highlight → type replacement char
```

After you pick a target, SmartMotion **highlights the selected delimiters** so you can see exactly what you're changing. Then it prompts for a replacement character. Opening chars (like `(`) add padding (`( word )`), closing chars (like `)`) don't (`(word)`), controlled by the `surround_pad` config.

### Add Surround (`ys`)

`ys` is an infer operator that composes with both textobjects and composable motions:

```
ysaw   → around + w composable → labels on words → pick target → type delimiter
ysaf   → around + f textobject → labels on functions → pick target → type delimiter
ysiw   → inside + w composable → labels on words → pick target → type delimiter
ysif   → inside + f textobject → labels on functions → pick target → type delimiter
```

After you pick a target, SmartMotion **highlights the target region** so you can see what will be wrapped. Then it prompts for a delimiter character.

The `ys` operator opts into `ia_resolve_composable`, which means when `i`/`a` is followed by a character that isn't a registered textobject, the resolver tries composable motion lookup instead of falling back to vim. This is how `ysaw` works: `a` reads `w`, `w` isn't a textobject, so the resolver looks up `w` as a composable motion and carries the `around` scope through.

If there is no composable motion either, Vim's own motions and text objects do the job: `ysiW)`, `ys$"`, `ysip{`. `yss)` wraps the line. That key is the `line_key` option of `ys`.

### Standalone Add (`gza`)

```
gza   → labels on words → pick target → type delimiter → target wrapped
```

Skips the `i`/`a` prefix entirely. Labels appear on all words immediately.

### Visual Surround (`S`)

In visual mode, `S` wraps the current selection:

```
(visually select text) S(   → selection highlighted → type delimiter → text wrapped
```

The visual selection is highlighted with `SmartMotionSelected` while you choose a delimiter. Whole lines (`V`) get the delimiters on lines of their own, and a block (`<C-v>`) is wrapped line by line.

### Surround Paste (`gzp`)

Wraps a word in the pair you last removed with `ds`:

```
ds(    → removes a () pair and remembers it
gzp    → labels on words → pick target → target wrapped with ()
```

`cs` does not change what `gzp` puts back.

### Quote Alias (`q`)

The `q` key matches any quote type (`"`, `'`, `` ` ``) simultaneously:

```
dsq   → labels appear on ALL quote pairs (double, single, backtick) → pick one → removed
csq   → labels on all quotes → pick one → type replacement delimiter
diq   → delete inside nearest quote (any type)
vaq   → visually select around nearest quote
```

Internally, `q` reuses the `pairs` collector with `pair_chars` set to all three quote types. Labels appear on every quote pair on screen regardless of type, so you can target a double-quoted string and a backtick-quoted string in the same operation.

### HTML/XML Tags (`t`)

The `t` textobject targets HTML/XML tag pairs:

```
dst   → labels on all tag pairs → pick one → tags removed: <div>foo</div> → foo
dit   → delete inside tag: <div>hello world</div> → <div></div>
vat   → visually select around tag (including delimiters)
ysiw t → word labels → pick one → prompts "Tag:" → type "span" → <span>word</span>
Visual S then type t → prompts "Tag:" → wraps selection with tag
```

Tag detection uses a `tags` collector that tries treesitter first (for HTML, JSX, TSX files where tag nodes exist in the tree) and falls back to pattern-based scanning for other file types. The pattern fallback matches `<tagname ...>...</tagname>` structures.

When used as a surround delimiter in `ys`/`S`, typing `t` triggers a `vim.fn.input` prompt for the tag name.

**`cst` — Live multi-cursor tag rename:**

`cst` does not use a command-line prompt. Instead, it uses in-place editing with real-time synchronization between opening and closing tags:

```
cst → labels on all tag pairs → pick one
    → tag name deleted from BOTH opening and closing tags simultaneously
    → cursor enters insert mode in the opening tag, right after <
    → as you type, the closing tag mirrors your input in real-time
    → the closing tag name highlights in blue as it syncs
    → press ESC when done — both tags have the new name
```

Example: `cst` on `<div>foo</div>` → `<|>foo</>` → type `span` → both update live → `<span>foo</span>`

This is a unique feature — no other surround plugin does real-time multi-cursor tag rename. Other plugins (like nvim-surround) use a command-line prompt to read the new tag name, then apply it. SmartMotion lets you see both tags update as you type, directly in the buffer.

### Function Calls (`f` surround)

The `f` textobject has dual behavior depending on the prefix:

```
dif   → delete inside function BODY (treesitter function definition) — unchanged
daf   → delete around function BODY (treesitter function definition) — unchanged
dsf   → unwrap function CALL: print(foo, bar) → foo, bar
csf   → change function name (in-place insert mode, see below)
```

The `f` textobject is registered once, but its `surround` case changes the collector from `treesitter` (for inside/around) to `function_calls` (for surround). The `surround` preset has that case on its own as well, so `dsf` works without the `treesitter` preset. The `function_calls` collector finds `call_expression` nodes via treesitter with a pattern-based fallback.

`dsf` specifically targets the function *call* (name + parentheses), not the function *definition*. This means on `print(foo, bar)`, `dsf` removes the `print(` and `)`, leaving `foo, bar`.

**`csf` — In-place function name change:**

`csf` does not use a command-line prompt. Instead, it deletes the function name and enters insert mode at that position:

```
csf → labels on all function calls → pick one
    → function name is deleted, cursor enters insert mode at the name position
    → type the new name directly in-place
    → press ESC when done
```

Example: `csf` on `console.log(x)` → cursor at `|(x)` in insert mode → type `warn` → `warn(x)`

This behaves like `ci` — delete the target and enter insert mode for you to type the replacement. It's faster than a prompt because you see the result in the buffer as you type.

### Pattern-Based Pair Detection

The pairs collector uses a two-tier detection strategy:

1. **Treesitter first**: Walks the syntax tree looking for nodes whose first and last children match the delimiter characters. This gives structurally correct results.
2. **Pattern scanner**: Finds the pairs in comments and strings, and all pairs if the parse tree has errors (common while actively editing) or there is no parser. Asymmetric pairs (`()`, `[]`, `{}`, `<>`) use stack matching. Symmetric pairs (`""`, `''`, `` `` ``) pair adjacent occurrences on the same line.

Pairs that start on screen are collected, plus the ones around the cursor that start or end further away.

This means pair textobjects work reliably even in broken syntax, unparsed file types, or mid-edit states where treesitter can't produce a clean tree.

---

## Target Expansion

After you pick a target, you can still change what the action works on: grow the target, or pick more of them.

### Keys

| Key | What it does |
|-----|--------------|
| `+`, `-` | Add the next or the previous target. Dim hints show which |
| `v` | Show the labels again, and grow to the one you pick |
| `;`, `,` | Grow to the syntax around it, and back |
| `*` | Pick more targets. After that, the keys above change the one you picked last |
| `<BS>` | Undo the last step |
| Enter | Done picking, or go on |

Any other key goes on, and is meant for the action: for `ys` it is the delimiter.

For the target at the cursor you can leave out its label: `ysiw+)` is this word and the next, and `ysiwv` asks for a label right away.

### Several Pieces

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

- Each piece has its own size: `ysiw` + label + `+` + `*` + label + `)` wraps two words together and a third one on its own
- The label of a piece you have already picked, or one inside it, drops that piece
- Pieces that touch become one

### Where It Hooks In

```
... → Visualizer → Selection → [Expansion] → Action
```

### Which Motions Support It

Motions with `expansion_enabled = true` wait after the first target: `ys`, `gza`, `gs` and `gS`.

Every motion with labels supports it after `*`. In `dw*` or `cw*`, the keys grow the word you picked last.

`ds` and `cs` take `*` to pick more pairs, but do not grow: they work on delimiters that are already there.

### Configuration

See **[Configuration: Expansion Keys](Configuration.md#expansion-keys)** for remapping or disabling.

---

## Key Help

When you stop in the middle of a command, SmartMotion lists the keys that can come next:

![di shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

- After an operator (`d`, `ys`, ...): `i`, `a` and the motions
- After `i` or `a`, and after `ds` or `cs`: the text objects
- After picking a target for `ys`, `gza` or `gs`: the keys that change it
- When it asks for a pair: what each key puts around a word
- After picking several pieces with `gs`: what you can do with them

The list comes from what is registered, so your own text objects and motions are in it with the `label` from their `metadata`. It does not show while there are labels on the screen, because it could cover them.

which-key shows the keys that start a motion. It cannot show these, because it only knows mappings.

For a searchable list of every key, see **[Presets: Key List](Presets.md#key-list-g)**.

See **[Configuration: Key Help](Configuration.md#key-help)** for the delay.

---

## Action Composition

Merge actions, and register the result under a name you can use as an `action`:

```lua
local sm = require("smart-motion")

-- Jump, delete, center
sm.actions.register("delete_and_center", sm.merge_actions({ "jump", "delete", "center" }))

-- Yank that moves the cursor to the target, instead of leaving it where it was
sm.actions.register("jump_and_yank", sm.merge_actions({ "jump", "yank" }))
```

Actions execute in order. This is how SmartMotion builds compound operations without defining every combination.

---

## Motion History

`g.` opens a floating window showing your motion history. It needs [nui.nvim](https://github.com/MunifTanjim/nui.nvim). This isn't just a list of recent jumps. It's a full-featured history browser with **pins**, **frecency ranking**, **remote actions**, **navigation**, **preview**, and **search**.

### The Browser

```
 1  *  "authenticate"          auth.lua:42
 2  *  "render"                app.tsx:15
────────────────────────────────────────────────
 f  s   "config"        ████   config.lua:8     just now
 a  d   "handle_error"  ███    server.lua:30    5m ago
 s  w   "validate"      ██     utils.lua:12     2h ago
────────────────────────────────────────────────
 j/k navigate  /search  d/y/c action  Enter select  Esc cancel
```

Two sections plus a help bar:
- **Pins** (top): your bookmarked locations, numbered `1`-`9`, marked with `*`
- **Entries** (middle): the top entries by frecency, one for each free label letter (12 with the default keys)
- **Help bar** (bottom): contextual hints for available actions

**Note:** `j`, `k`, `d`, `y`, and `c` are reserved keys and won't appear as labels.

### Navigation (`j`/`k`)

Navigate the list with `j` (down) and `k` (up):

- Cursor highlights the current entry
- A **preview window** on the left shows the lines around the target
- Preview updates as you navigate
- Press `Enter` to jump to the highlighted entry
- Or press a label to jump directly

This gives you two modes:
- **Quick mode**: press a label and you're there instantly
- **Browse mode**: `j`/`k` to explore with preview, `Enter` to confirm

### Search (`/`)

Press `/` to enter search mode:

```
 j/k navigate  /search  d/y/c action  Enter select  Esc cancel
```

becomes:

```
 /config█  Backspace clear  Enter done  Esc cancel
```

- Type to fuzzy-filter entries by target text, filename, or motion key
- List updates live as you type
- Backspace to delete characters
- `Enter` to confirm filter and return to normal mode
- `ESC` clears the filter and returns to the list

### Pins (`gp`)

Pin any cursor position as a persistent bookmark:

```
gp    toggle pin at cursor location
```

- Press `gp` on a location → "Pinned (1/9)"
- Press `gp` on the same location → "Unpinned"
- Up to 9 pins, persisted across sessions
- Pins show at the top of the history browser with number labels

Pins are your anchors, the places you keep coming back to. Pin your main function, your test file entry point, your config section.

### Frecency Ranking

History entries are ranked by **frecency**, a combination of visit frequency and recency:

```
score = visit_count * decay
```

| Time since last visit | Decay |
|----------------------|-------|
| < 1 hour             | 1.0   |
| < 1 day              | 0.8   |
| < 1 week             | 0.5   |
| Older                | 0.3   |

The more you visit a location, the higher it climbs. The frecency bar (`█` to `████`) shows relative ranking at a glance. Locations you visit repeatedly rise to the top; rarely-visited entries sink.

### Action Mode (`d`/`y`/`c`)

Inside the history browser, press `d`, `y`, or `c` to enter action mode:

1. Press `d`. Title changes to `[D]`
2. Press a label. That entry's text is deleted remotely (without navigating there)
3. The deleted text goes into the `"` register

All three actions:

| Key | Action | What happens |
|-----|--------|--------------|
| `d` | Delete | Text deleted at target, saved to register |
| `y` | Yank   | Text yanked from target into register |
| `c` | Change | Navigates to target, deletes text, enters insert mode |

Actions work **remotely**: `d` and `y` operate on the target's buffer without leaving your current position. The buffer is loaded silently if needed. Before `d`, `y` or `c` act, the text is checked: when it has moved, it is looked for near its old place (its own line first, then the nearest line with that text), and when it is nowhere, nothing happens and you are told so.

### What Each Entry Shows

- **Label**: number for pins, letter for entries
- **Pin marker**: `*` for pinned locations
- **Motion key**: which motion triggered it (`w`, `s`, `d`, etc.; an operator shows only its own key)
- **Target text**: the text at the target location
- **Frecency bar**: relative ranking indicator (`█` to `████`)
- **File:line**: where the target is
- **Time elapsed**: how long ago (just now, 5m ago, 2h ago, 3d ago)

### Persistent History

History and pins are saved to disk automatically and restored when you reopen Neovim.

- **Storage location:** `~/.local/share/nvim/smart-motion/history/`
- **Per-project:** Each git repo (or working directory) gets its own history file. After a `:cd` to another project, entries and pins still go to the file of the project they were made in
- **Saved on exit:** `VimLeavePre` autocmd writes history to disk
- **Loaded on startup:** `setup()` loads previous session's history
- **Visit counts persist**: frecency scoring works across sessions

### Deduplication

Jumping to the same location multiple times doesn't fill history with duplicates. When a new entry matches an existing one (same file and position), the old entry is replaced, its `visit_count` is carried forward (and incremented), and the new entry goes to the top.

Using the same motion key twice in a row also keeps only the latest entry.

### Session Merging

Multiple Neovim sessions in the same project merge their history and pins on save. If session A saved entries and session B exits later, B's save merges both. No entries are lost.

- **Entries:** current session takes priority at the same location; `visit_count` takes the max from both
- **Pins:** a session changes only the pins that it set or removed. A pin that was unpinned or replaced stays gone, and pins made in another session stay. A session that changed a pin writes its own order first. Deduped by location

The merged result is trimmed to `history_max_size` for entries and 9 for pins.

Global pins are shared by all sessions. A session changes only the letters that it set or removed, so pins made in another session stay.

### Stale Entry Pruning

Entries and pins pointing to files that no longer exist on disk are automatically removed when history is loaded at startup.

### Entry Expiry

Entries older than 30 days are automatically discarded during load.

### Configuration

```lua
history_max_size = 100  -- default, controls both in-memory and on-disk size
history_max_size = 200  -- keep more history
history_max_size = 0    -- keep no history (pins are still saved)
```

### Navigating to Entries

The history browser handles three cases:
1. **Buffer in a visible window**: switches to that window
2. **Buffer loaded but hidden**: opens it in the current window
3. **Buffer closed**: reopens the file from disk

Jumplist integration: `m'` is saved before navigating, so `<C-o>` takes you back.

### Version Migration

History files are versioned. Version 1 files (before pins and frecency) are loaded seamlessly. `visit_count` defaults to 1 and pins start empty. No manual migration needed.

### Direct Pin Jumps (`g1`-`g9`)

Jump instantly to numbered pins without opening the browser:

```
g1   jump to pin 1
g2   jump to pin 2
...
g9   jump to pin 9
```

Set your frequently-visited files as pins, then access them with pure muscle memory.

### Jump to Most Recent (`g0`)

```
g0   jump to your most recent history entry
```

Quick "go back" to wherever you just were. No browser, no labels, just instant navigation.

### Pin Slot Assignment (`gp1`-`gp9`)

Set the current location as a specific numbered pin:

```
gp3   current location becomes pin 3, or the next free number if you have fewer than 2 pins
```

Useful for organizing your pins in a consistent order (e.g., "pin 1 is always my main file, pin 2 is always tests").

### Global Pins (`gP`, `gA`-`gZ`)

Cross-project bookmarks that work anywhere:

```
gP    prompts "Global pin letter (A-Z):"
       type "A" → "Global pin A set"
gA    jumps to global pin A (even from a different project)
gPA   directly sets global pin A at cursor (no prompt)
```

Global pins are stored separately from project-specific history and work across all your Neovim sessions. Use them for:
- Your dotfiles (`.zshrc`, `init.lua`)
- Notes or TODO files
- Frequently-edited configs across projects

There are 26 slots (A-Z). `P` and `S` can be set but have no jump key, because `gP` and `gS` do other things. They persist across sessions and are pruned if the target file no longer exists.

---

## Next Steps

→ **[Building Custom Motions](Building-Custom-Motions.md)**: Create your own

→ **[Pipeline Architecture](Pipeline-Architecture.md)**: How it works internally

→ **[Configuration](Configuration.md)**: All settings explained
