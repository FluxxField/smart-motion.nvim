# Advanced Features

Deep dive into SmartMotion's advanced capabilities.

---

## Flow State

Labels are the quickest way to a word across the screen, and in the way when you only want the next one. Flow state is a simple answer to that: **while you keep moving, SmartMotion skips the labels and takes the next target.**

So you can hold `w`, and it moves word by word like Vim's own `w`. `b`, `e`, `j` and `k` do the same. Pause for a moment, and the next press shows labels again.

![After a label, w and j just move](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/flow.svg)

### What You Press Decides

Labels come up at once after `w`. What happens then depends on the key you press next:

| After `w`, press | What happens |
|------------------|--------------|
| A label | You go to that word. You are in flow now |
| `w` again | You move to the next word. You are in flow now |
| A key that isn't one of the labels, like `x` | You move to the next word, and Vim handles the key there. So `wx` deletes a letter, as in Vim: [more below](#keys-that-arent-labels) |
| `Esc` | You stay where you are |

In flow, `w`, `b`, `e`, `j`, `k`, `]]` and the others move at once, without labels. Every motion gives you another 300ms for the next one. Pause for longer, and the next motion shows labels again.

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

Holding a key down is the same thing: the key repeats, so you keep moving until you let go. The first press shows the labels, and from the second on you stop where Vim stops. That is why a motion never uses its own key as a label.

### Under the Hood

To decide when to skip the labels and take the next target, SmartMotion keeps one number: the time of your last motion. There is no mode to enter or leave, and no timer that runs.

1. **A motion starts.** SmartMotion compares the time with that number, and then stores the new time.
2. **It finds the targets.** This part is always the same. The collector, extractor, modifier and filter of the motion run, and give a list of places to go.
3. **300ms or more since the last motion?** The visualizer draws the labels, and SmartMotion waits for a key. The key you press stores the time again.
4. **Less than 300ms?** It skips the labels and the waiting, and takes the closest target.
5. **The action runs.** For `w` it moves the cursor.

A few things follow from that:

- **You can mix motions.** The number belongs to the plugin and not to a key, so `w`, `j` and `b` pressed one after another all stay in flow.
- **Your own motions flow too.** They run through the same steps, so there is nothing to add.
- **You never wait for it.** Labels do not hold off for 300ms to see whether you press another key, like a mapping does with `timeoutlen`.
- **`Esc` during labels clears the number,** so the next motion shows labels, however fast you press it.

The code is in `core/flow_state.lua` (the number) and `core/engine/init.lua` (the choice).

### What Never Skips Labels

Flow only ever moves the cursor. These always wait for you to pick, even while you are in flow:

- **Operators.** `dw` right after a jump shows its labels, so it never deletes something you did not pick.
- **Searches.** `f`, `t`, `s` and `S` need their text first.

A count also overrides flow: `3w` moves three words.

### Keys That Aren't Labels

In Vim, `ea` adds text to the end of a word. In SmartMotion, `e` shows labels, but `a` isn't one of them. So SmartMotion moves to the end of the word and lets Vim handle the `a`, and `ea` works as you know it.

The same goes for combos like `wx`, `jA`, `w.` and `bcww`, for visual mode (`vec`), and for your own mappings.

- **Which motions:** `w` `b` `e` `ge` `j` `k` `f` `F` `t` `T` `;` `,`. For your own motions, set [`jump_on_other_keys`](API-Reference.md#label-customization-fields).
- **Not after an operator.** `dw` changes text, so a key that isn't a label cancels it.
- **A letter that is showing as a label jumps there.** With the default `keys`, the labels are `f` `j` `d` `k` `s` `l` `e` `i` `r` `u` `g` `h` `t` `y` `n` `m`. So `bi` goes to the word labelled `i`. Once you are in flow there are no labels, and `wwi` inserts.

If you want a label letter to work as it does in Vim after a motion, remove it from that motion's labels:

```lua
presets = {
  words = {
    b = { exclude_keys = "i" }, -- bi inserts in front of the word
  },
}
```

If you want a key that isn't a label to only cancel the motion, as it did in v2.0, turn `jump_on_other_keys` off:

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

If labels come up while you are still moving, make the timeout longer. If you don't get labels when you want them, make it shorter.

---

## Repeat Motion Key (Quick Action)

When you use an operator that combines with motions (`d`, `y`, `c`), pressing the motion key shows labels on all targets. The operator then acts on the target you pick. But what if you just want to act on the target under your cursor?

**Repeat the motion key.** If your third key is the same as the second, the operator acts where your cursor is:

```
dww    delete the word under the cursor
yww    yank the word under the cursor
cww    change the word under the cursor
djj    delete the current line
```

### Why Not Just Act Instantly?

A naive approach would be to immediately act on the cursor target when you type `dw`. But then you'd never see labels, and you couldn't pick a *different* word to delete. By always showing labels first, you get both options:

- **`dw` + label**: jump to and delete a specific word anywhere on screen
- **`dww`**: delete the word under your cursor

### How It Works

1. Type `dw`. The infer system (the part that combines an operator with a motion) reads `w`, looks up the `w` motion and uses its extractor, filter and visualizer. Labels appear on all word targets
2. The motion key (`w`) is **excluded from the label pool**. It's reserved for quick action
3. Press `w` again. The target under your cursor is selected, the cursor jumps there, and the action runs
4. Or press any label key. That target is selected instead

There's no timeout. You can take as long as you want to read the labels before deciding. Repeating the motion key also works on the last word of the file, where there is no word after it to label.

### Works With All Motions

Any single-character composable motion key works with the repeat pattern:

```
dw + w = delete the word at the cursor      dw + label = delete the labeled word
dj + j = delete the line at the cursor      dj + label = delete the labeled line
yw + w = yank the word at the cursor        yw + label = yank the labeled word
cw + w = change the word at the cursor      cw + label = change the labeled word
```

Searches such as `dfab` and `dtab` have no key to repeat, because after a search `f` or `t` can be an ordinary label. Press Enter to take the closest match.

---

## Selection Handlers

While labels are showing, some special keys do something other than pick a label. The actions behind these keys are called **selection handlers**. See [Configuration](Configuration.md#built-in-handlers) for the full list.

### Select First / Select Last

Press `<CR>` during label selection to select the first target right away. You don't have to read a label, which is closer to how plain Vim behaves.

Without `<CR>`, search motions like `f`, `t` and `s` make you read a label and press it, even when you want the closest match. You can't repeat the motion key (as in `dww`) or use flow state (as in `jj`) to skip that.

```
fa<CR><CR>    jump to the first "a" (vanilla f behavior)
ta<CR><CR>    jump to just before the first "a" (vanilla t behavior)
sa<CR><CR>    jump to the first "a" on screen
dw<CR>        delete the first word target
```

Searches need two presses of `<CR>`: the first one ends your typing (a short pause does that too), and the second one takes the first target.

`select_last` does the opposite: it selects the furthest target. It isn't mapped by default, so add it to your config:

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

This moves the hint labels between the start and the end of each target, and the cursor then lands on that end too. It isn't mapped by default:

```lua
selection_keys = {
    ["<CR>"] = "select_first",
    ["<M-h>"] = "toggle_hint_position",
}
```

Press the toggle key during label selection, and the hints move to the other end of each target. Press it again to move them back. Then pick your label as usual.

### Pipeline-Modifying Handlers

Some selection handlers can re-run the entire motion pipeline during label selection.
This lets you change what is searched without cancelling the motion and starting it again.

**Built-in pipeline-modifying handlers:**

- `toggle_direction` (`<M-d>`): Switch between searching forward and backward. Press it while `w`
  is showing labels to label the words behind the cursor instead. Searches that look in both directions, like `s`, don't change.

- `toggle_multi_window` (`<M-w>`): Switch between targets in the current window and targets in
  all visible windows. For example, you can make a word motion label words in every window.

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
| **Any other key** | Press a key that isn't a label after a motion (`ea`, `wx`) | Editing at the next word or line |
| **Select first target** | Press `<CR>` during labels | Picking the first target |
| **Multi-select** | Press `*` during labels | Acting on several targets |
| **Toggle hint position** | Press configured key during labels | Reading obscured text |
| **Toggle direction** | Press `<M-d>` during labels | Flipping search direction |
| **Toggle multi-window** | Press `<M-w>` during labels | Expanding to all windows |
| **Expand search scope** | Press `<M-e>` during labels | Reaching further targets in custom motions |

You can use all of these together. Selection keys are checked before the repeated motion key, so do not use a motion key in `selection_keys`.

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

If you press `Esc` or a key that isn't a label, the operator is cancelled as well and nothing changes.

### What the Operator Covers

It covers the same text as it would in Vim:

| Motion | The operator covers |
|--------|---------------------|
| `w`, `b`, `s`, `S`, `]]`, `]d`, `]g` and other jumps | Up to the target, without its first character |
| `t`, `T` | Up to the match |
| `f`, `e`, `ge` | Up to and including the match, or the last character of the word |
| `j`, `k` | Whole lines |
| Text objects | The object you pick |

An operator takes a closed fold as a whole. A count skips the labels: `>3j`, `gU2w`.

### Which Motions Support It

All motions that only move the cursor work after an operator (they are registered in `"o"` mode, Vim's operator-pending mode):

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

**Note:** Treesitter text objects (`af`, `if`, `ac`, `ic`, `aa`, `ia`, `fn`) **are** registered in `"o"` mode. They work with any operator.

The keys in the list above do the whole job themselves, so they don't take an operator.

### Special Behaviors

In operator-pending mode:
- **No centering**: `jump_centered` becomes plain `jump`
- **Multi-window disabled**: an operator can only work inside one buffer
- **Till motions work**: `dt)` deletes to just before `)`, as expected
- **`w` is exclusive**: `dw` stops before the first character of the target word, matching native vim. `b`, `e`, and `ge` also match their native equivalents.

### Change a Motion for One Mode

A motion can work differently in some modes. The built-in `w` stops before the target in operator-pending mode, and behaves as usual in normal and visual mode:

```lua
modes = { "n", "x", "o" },
when = {
  operator_pending = { options = { exclude_target = true } },
}
```

See [Change a Motion for One Case](Building-Custom-Motions.md#change-a-motion-for-one-case).

---

## Multi-Window

Search, navigation, and diagnostic motions show labels across **all visible windows**.

### How It Works

1. Motion triggers with `multi_window = true`
2. Collector runs for each visible (non-floating) window
3. Each target gets `metadata.winid` and `metadata.bufnr`
4. Targets in the current window get labels first, and closer targets get shorter labels. If two windows show the same part of a buffer, each target there gets only one label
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
- `w`, `b`, `e`, `ge` (words): they look in one direction, inside one buffer
- `j`, `k` (lines): they look in one direction, inside one buffer
- `f`, `F`, `t`, `T`: the cursor line only

### Directional Filters

Directional filters (`filter_words_after_cursor`, etc.) apply only to the current window. Targets in other windows are all kept, because "before" and "after" are measured from your cursor, which is not in those windows.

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
t)  then a label    you jump to just BEFORE the ) you picked
T(  then a label    you jump to just AFTER the ( you picked
```

`t` and `T` read up to two characters. If you only want to type one, press `<CR>` or pause briefly to get the labels.

This is perfect for operations like `dt)` (delete to, but not including, the closing paren).

### Repeat (`;`/`,`)

After any `f`, `F`, `t`, or `T`:

- `;` - repeat same direction, show labels
- `,` - repeat reversed direction, show labels

They work in normal mode, in visual mode and after an operator (`d;`). They also take a count (`3;`), and `.` repeats them.

Unlike native vim, these show **labels** for selection rather than jumping to the next match. You choose which match to go to.

They work across windows when multi-window is enabled.

---

## Native Search Labels

SmartMotion enhances vim's built-in `/` and `?` search.

### How It Works

1. Press `/` and start typing
2. Matches highlight incrementally
3. Labels appear on matches as you type
4. Press Enter. The command line closes and the labels stay
5. Press a label to jump. A key that isn't a label does what it normally does

`n` and `N` are Vim's own and show no labels.

### Toggle

Press `<C-s>` during search to toggle labels on/off.

### Configuration

```lua
native_search = true   -- enabled (default)
native_search = false  -- disabled
```

### Not Available In

- Operator-pending and visual mode, where `/` and `?` need to work exactly as they do in Vim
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

`gs` selects from one word to another. It shows labels in all visible windows, and all the keys of [Target Expansion](#target-expansion) work.

### How It Works

1. Press `gs`. Labels appear on all words
2. Pick the first word, or press Enter for the closest one
3. Labels show again. Pick the last word, or press Enter for only the first one
4. Press any other key: SmartMotion selects the text in visual mode, and Vim handles your key there. Enter only selects

The order does not matter: the last word can be before the first one. Both have to be in the same buffer. If they are in another window, the cursor moves there.

### Several Pieces

Press `*` to pick more pieces, and Enter when you have them. Visual mode can only select one piece, so SmartMotion waits for you to press the key that says what to do with them:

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
3. Pick the first argument. It gets highlighted
4. Labels appear again for the second pick
5. Pick the second argument
6. The two arguments swap places

![saa swaps two arguments](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/swap-arguments.svg)

### Implementation Detail

SmartMotion replaces the argument that comes later first, so that the earlier one doesn't move before its turn. After the first pick, arguments inside the picked one get no label, because they cannot be swapped with it.

---

## Multi-Cursor Selection

With `gmd` (delete) and `gmy` (yank), you can pick several words. Pressing a word's label turns it on, and pressing it again turns it off.

### How It Works

1. Press `gmd` or `gmy`
2. Labels appear on all words
3. Press labels to **toggle** selection (blue highlight)
4. Press more labels to select more
5. Press Enter to confirm, ESC to cancel
6. Every selected word is deleted or yanked

### For Delete (`gmd`)

SmartMotion deletes from the bottom up, so that deleting one word doesn't move the words that are still waiting.

### For Yank (`gmy`)

The selected words are joined, one per line, and put in the register: the one you typed, or `"`. `gmd` does the same with what it deletes.

### Two-Character Labels

Two-character labels work too. Press the first character and then the second to turn a word on or off.

---

## Treesitter Incremental Select

`gS` selects the smallest piece of code at the cursor, such as a name, and lets you make the selection bigger from there.

### How It Works

1. Press `gS`. The smallest piece of syntax at the cursor is selected. In visual mode, `gS` also starts at the cursor
2. Press `;` to grow the selection to the code around it, as often as you like
3. Press `,` to go back
4. Press any other key, and SmartMotion switches to visual mode, where Vim handles that key. Enter only selects, and ESC cancels

The other keys of [Target Expansion](#target-expansion) work too. `;` is also available after `gs`, `ys` and `gza`, so `ysiw;)` wraps the code around the word you are on. Growing needs a treesitter parser for the language. It also works in code that sits inside other code, like a script in HTML.

![A picked word grows to the code around it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/grow.svg)

---

## Treesitter Search

`R` searches for text, then lets you select the code around a match, from a single name up to a whole class. Treesitter calls these pieces of code syntax nodes, and they are arranged in a tree.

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
3. If there is nothing around the match (it is already at the top of the tree), SmartMotion uses the match itself

### Why Two Phases?

With many matches, Flash's single-step can flood the screen with labels, since every match generates labels for itself AND all its ancestors simultaneously. SmartMotion's approach narrows down first (which match?), then shows a clean set of ancestors (how much to select?).

The end result is identical: the operator applies to the full treesitter node range you select. SmartMotion only takes one more step to get there.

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

The cursor moves to the start of the target. When you yank, all the copied lines flash so you can see what was copied.

---

## Scope Motions

`]b` and `[b` jump to the next and previous block, such as an `if`, a loop or a `try`.

### Supported Structures

- **Control flow:** if, switch, match, case, else, elif
- **Loops:** for, while, do, repeat, loop
- **Exception handling:** try, catch, except, finally
- **Blocks/closures:** block, lambda, closure, with, do_block

### Works Across Languages

These motions look for many kinds of treesitter nodes, so they work in Lua, Python, JavaScript, TypeScript, Rust, Go, C, C++, Java, Ruby.

### Motions That Work After an Operator

```
>]b   indent to next block
d[b   delete to previous block
```

---

## Textobject System

SmartMotion keeps text objects in their own list (the textobject registry), apart from the motions. The same key can be in both, because SmartMotion looks in one or the other depending on what you typed: `f` as a composable motion is 2-char find, while `f` as a textobject is function.

### How the Registry Works

Each textobject is registered once. Its `when` table says what is different for inside, around and surround:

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

When you type `di(`, the system looks up `(` in the textobject registry and uses its `inside` case. The pipeline then finds all `()` pairs, takes the text between the parentheses and labels each one. The `d` operator deletes the one you pick.

With a count, `d2i(` takes the pair one level further out than the one you are in, without labels.

Treesitter textobjects (`f`, `c`, `a`) and pair textobjects (`(`, `[`, `{`, `<`, `"`, `'`, `` ` ``) share the same registry. Both kinds work with `i`/`a` prefixes, with any vim operator, and in visual mode.

### Key Resolution (`i`/`a` Prefix)

Some operators work out their target from the keys that follow (`d`, `y`, `c`, `ys`, `ds`, `cs`). They are called infer operators. When one reads the next key, the **key resolver** collects what you type and tries these in order:

1. **Pre-set `textobject_key`**: Some operators (like `ds` and `cs`) pre-set which textobject mode to use (`surround`). The next character is looked up directly in the textobject registry.
2. **`i`/`a` prefix**: If the first character is `i` or `a`, the resolver reads the next character and checks the textobject registry. `di(` means delete + inside + the `(` textobject.
3. **Composable motion**: Otherwise it looks for a motion (`dw`, `dfn`, etc.). If the keys so far could be the start of a longer motion, it waits up to `timeoutlen` for the next key.
4. **Fallback**: If nothing matches, the keys are passed back to Vim, which handles them as usual (`diW`, `da"` with no registered textobject, etc.). Vim has no `ys` operator, so there Vim only finds the text, and then `ys` does its own work on it (`ysiW`, `ys$`).

So `i` and `a` are **not lost** when they don't match a registered textobject. For example, when you type `diW`, SmartMotion reads the `W` after the `i`, finds no textobject, and passes `iW` back to Vim.

### Dual-Level `i`/`a` Handling

The `i`/`a` prefix is handled at two levels:

- **In infer operators** (`d`, `y`, `c`): The key resolver sees the prefix and looks in the textobject registry. This is how `dif` (delete inside function) works.
- **In native vim operators and visual mode**: The `textobject_keymaps` module registers `i` and `a` in `x` and `o` modes. When you type `vif` or `=af`, the keymap reads the next character, checks the textobject registry, and either runs the SmartMotion pipeline or falls back to native vim.

Both ways end up in the same textobject pipeline. Labels appear, you pick a target, and the operator applies.

---

## Surround Operations

The `surround` preset provides `ds`, `cs`, `ys`, `gza`, `gzp`, and visual `S`.

### Skip the Label for the Pair Around the Cursor

While the labels show, a delimiter key such as `(` or `]` does not pick a label. SmartMotion takes the pair or word at the cursor, and then uses the same key for the next step, for example as the new delimiter:

```
cs(]    the () around the cursor becomes []
ds((    the () around the cursor is deleted
ysiw)   the word under the cursor is wrapped
```

If the next thing you want to type is a letter, press Enter first to take the same target: with `cs"<CR>t`, SmartMotion then asks you for a tag name. The options behind this are [`skip_label_keys`](API-Reference.md#label-customization-fields) and `allow_quick_action`, so your own operators can work this way too.

### Delete Surround (`ds`)

```
ds(   labels all () pairs → pick one → delimiters removed
ds"   labels all "" pairs → pick one → quotes removed
ds{   labels all {} pairs → pick one → braces removed
```

`ds` pre-sets `textobject_key = "surround"` so the next character is looked up directly in the textobject registry. No `i`/`a` prefix is needed. SmartMotion uses the textobject's `surround` settings, the pipeline collects all matching pairs, and you pick which one to act on.

### Change Surround (`cs`)

```
cs(   labels all () pairs → pick one → delimiters highlight → type replacement char
cs"   labels all "" pairs → pick one → quotes highlight → type replacement char
```

After you pick a target, SmartMotion **highlights the selected delimiters** so you can see exactly what you're changing. Then it prompts for a replacement character. By default, an opening character (like `(`) adds spaces inside the pair (`( word )`), and a closing one (like `)`) doesn't (`(word)`). The `surround_pad` option changes this.

### Add Surround (`ys`)

`ys` is an infer operator, so you can follow it with a textobject or a motion:

```
ysaw   → around + w motion → labels on words → pick target → type delimiter
ysaf   → around + f textobject → labels on functions → pick target → type delimiter
ysiw   → inside + w motion → labels on words → pick target → type delimiter
ysif   → inside + f textobject → labels on functions → pick target → type delimiter
```

After you pick a target, SmartMotion **highlights the target region** so you can see what will be wrapped. Then it prompts for a delimiter character.

The `ys` operator turns on `ia_resolve_composable`. With it, when the character after `i` or `a` isn't a registered textobject, the resolver looks for a motion on that key before it falls back to Vim. This is how `ysaw` works: after `a` comes `w`, which isn't a textobject, so the resolver uses the `w` motion and keeps the "around" meaning of `a`.

If there is no composable motion either, Vim's own motions and text objects do the job: `ysiW)`, `ys$"`, `ysip{`. `yss)` wraps the line. The second `s` is set by the `line_key` option of `ys`.

### Standalone Add (`gza`)

```
gza   → labels on words → pick target → type delimiter → target wrapped
```

`gza` needs no `i` or `a`. Labels appear on all words right away.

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

The `q` key stands for any kind of quote (`"`, `'`, `` ` ``):

```
dsq   → labels appear on ALL quote pairs (double, single, backtick) → pick one → removed
csq   → labels on all quotes → pick one → type replacement delimiter
diq   → delete inside nearest quote (any type)
vaq   → visually select around nearest quote
```

Internally, `q` reuses the `pairs` collector with `pair_chars` set to all three quote types. Labels appear on every quote pair on screen regardless of type, so double-quoted and backtick-quoted strings are both there to pick from at the same time.

### HTML/XML Tags (`t`)

The `t` textobject targets HTML/XML tag pairs:

```
dst   → labels on all tag pairs → pick one → tags removed: <div>foo</div> → foo
dit   → delete inside tag: <div>hello world</div> → <div></div>
vat   → visually select around tag (including delimiters)
ysiw   → word labels → pick one → type t → prompts "Tag:" → type "span" → <span>word</span>
Visual S then type t → prompts "Tag:" → wraps selection with tag
```

Tag detection uses a `tags` collector that tries treesitter first (for HTML, JSX, TSX files where tag nodes exist in the tree) and falls back to pattern-based scanning for other file types. The pattern fallback matches `<tagname ...>...</tagname>` structures.

When you type `t` as the delimiter for `ys` or `S`, SmartMotion asks for the tag name (with `vim.fn.input`).

**`cst`: live multi-cursor tag rename**

`cst` does not use a command-line prompt. Instead, you type the new name right in the buffer, and the opening and closing tags stay the same as you type:

```
cst → labels on all tag pairs → pick one
    → tag name deleted from BOTH opening and closing tags simultaneously
    → cursor enters insert mode in the opening tag, right after <
    → as you type, the closing tag gets the same text
    → the closing tag name is highlighted in blue while it updates
    → press ESC when done: both tags have the new name
```

Example: `cst` on `<div>foo</div>` → `<|>foo</>` → type `span` → both update live → `<span>foo</span>`

nvim-surround asks for the new tag name on the command line, and then applies it. SmartMotion lets you see both tags change in the buffer as you type.

### Function Calls (`f` surround)

What the `f` textobject does depends on the keys before it:

```
dif   → delete the function body (treesitter function definition), as usual
daf   → delete the whole function (treesitter function definition), as usual
dsf   → unwrap function CALL: print(foo, bar) → foo, bar
csf   → change function name (you type it in the buffer, see below)
```

The `f` textobject is registered once, but its `surround` case changes the collector from `treesitter` (for inside/around) to `function_calls` (for surround). The `surround` preset also registers that case itself, so `dsf` works without the `treesitter` preset. The `function_calls` collector finds `call_expression` nodes with treesitter, and falls back to pattern matching.

`dsf` specifically targets the function *call* (name + parentheses), not the function *definition*. This means on `print(foo, bar)`, `dsf` removes the `print(` and `)`, leaving `foo, bar`.

**`csf`: in-place function name change**

`csf` does not use a command-line prompt. Instead, it deletes the function name and enters insert mode at that position:

```
csf → labels on all function calls → pick one
    → function name is deleted, cursor enters insert mode at the name position
    → type the new name directly in-place
    → press ESC when done
```

Example: `csf` on `console.log(x)` → cursor at `|(x)` in insert mode → type `warn` → `warn(x)`

This works like Vim's `ci`: the old name is deleted and you are in insert mode to type the new one. It's faster than a prompt because you see the result in the buffer as you type.

### Pattern-Based Pair Detection

The pairs collector finds pairs in two ways:

1. **Treesitter first**: SmartMotion walks the syntax tree and looks for nodes whose first and last children are the delimiter characters. These pairs follow the real structure of the code.
2. **Pattern scanner**: Finds the pairs in comments and strings, and all pairs if the parse tree has errors (common while actively editing) or there is no parser. When the opening and closing characters differ (`()`, `[]`, `{}`, `<>`), it matches them by nesting. When they are the same (`""`, `''`, `` `` ``), it pairs them up in order along one line.

You get the pairs that start on screen, plus the ones around the cursor, even if they start or end off screen.

So pair textobjects still work when the code has errors, when you are in the middle of an edit, or when there is no treesitter parser.

---

## Target Expansion

After you pick a target, you can still change what the action works on: grow the target, or pick more of them.

### Keys

| Key | What it does |
|-----|--------------|
| `+`, `-` | Add the next or the previous target. Dim hints show which |
| `v` | Show the labels again, and grow to the one you pick |
| `;`, `,` | Grow to the code around it, or shrink back |
| `*` | Pick more targets. After that, the keys above change the one you picked last |
| `<BS>` | Undo the last step |
| Enter | Finish picking, or carry on to the action |

Any other key ends the picking and is passed to the action. For `ys`, that key is the delimiter.

If you want the target at the cursor, you don't need to type its label: `ysiw+)` wraps this word and the next one, and `ysiwv` shows labels right away so you can pick where to grow to.

### Several Pieces

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

- You can grow each piece separately: `ysiw` + label + `+` + `*` + label + `)` wraps two words together and a third one on its own
- To drop a piece you have picked, press its label, or a label inside it
- Pieces that touch become one

### Where It Hooks In

```
... → Visualizer → Selection → [Expansion] → Action
```

### Which Motions Support It

Motions with `expansion_enabled = true` wait for more keys after you pick the first target: `ys`, `gza`, `gs` and `gS`.

Every motion with labels supports expansion after `*`. In `dw*` or `cw*`, the expansion keys grow the word you picked last.

With `ds` and `cs`, `*` lets you pick more pairs, but you can't grow them, because these commands work on delimiters that are already there.

### Configuration

See **[Configuration: Expansion Keys](Configuration.md#expansion-keys)** to change these keys or turn them off.

---

## Key Help

When you stop in the middle of a command, SmartMotion lists the keys that can come next:

![di shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

- After an operator (`d`, `ys`, ...): `i`, `a` and the motions
- After `i` or `a`, and after `ds` or `cs`: the text objects
- After picking a target for `ys`, `gza` or `gs`: the keys that change it
- When it asks for a pair: what each key puts around a word
- After picking several pieces with `gs`: what you can do with them

The list comes from what is registered, so your own text objects and motions are in it with the `label` from their `metadata`. The list does not show while there are labels on the screen, because it could cover them.

which-key shows the keys that start a motion. It cannot show the keys that come after, because it only knows about mappings.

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

`g.` opens a floating window showing your motion history. It needs [nui.nvim](https://github.com/MunifTanjim/nui.nvim). It is more than a list of recent jumps. It has **pins**, **frecency ranking** (how often and how recently you visit a place), **remote actions**, **navigation**, **preview**, and **search**.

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
- **Help bar** (bottom): hints about the keys you can use right now

**Note:** `j`, `k`, `d`, `y`, and `c` are reserved keys and won't appear as labels.

### Navigation (`j`/`k`)

Navigate the list with `j` (down) and `k` (up):

- The current entry is highlighted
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

Use pins for the places you keep coming back to, such as your main function, the entry point of your test file or a config section.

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

The more often you visit a location, the higher it is in the list. The frecency bar (`█` to `████`) shows relative ranking at a glance. Places you visit again and again are at the top, and places you rarely visit are further down.

### Action Mode (`d`/`y`/`c`)

Inside the history browser, press `d`, `y`, or `c` to enter action mode:

1. Press `d`. Title changes to `[D]`
2. Press a label. The text of that entry is deleted, and you stay where you are
3. The deleted text goes into the `"` register

All three actions:

| Key | Action | What happens |
|-----|--------|--------------|
| `d` | Delete | Text deleted at target, saved to register |
| `y` | Yank   | Text yanked from target into register |
| `c` | Change | Navigates to target, deletes text, enters insert mode |

`d` and `y` work **remotely**: they act on the target's buffer while you stay where you are. SmartMotion loads that buffer in the background if it has to. Before `d`, `y` or `c` act, SmartMotion checks that the text is still there. If it has moved, SmartMotion looks on its old line first, and then on the nearest line with that text. If the text is gone, nothing happens and you get a message.

### What Each Entry Shows

- **Label**: number for pins, letter for entries
- **Pin marker**: `*` for pinned locations
- **Motion key**: the motion you used (`w`, `s`, `d`, etc.; for an operator you only see the operator's key)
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

If you use the same motion key twice in a row, only the newest entry is kept.

### Session Merging

Multiple Neovim sessions in the same project merge their history and pins on save. If session A saved entries and session B exits later, B merges its own entries with A's when it saves. No entries are lost.

- **Entries:** when both have the same location, the current session's entry wins, and `visit_count` is the higher of the two
- **Pins:** a session changes only the pins that it set or removed. A pin that was unpinned or replaced stays gone, and pins made in another session stay. A session that changed a pin writes its own order first. Two pins at the same location are saved only once

The merged result is trimmed to `history_max_size` for entries and 9 for pins.

Global pins are shared by all sessions. A session changes only the pin letters that it set or removed, so pins made in another session stay.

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

Before it jumps, SmartMotion saves your position in the jumplist (with `m'`), so `<C-o>` takes you back.

### Version Migration

History files are versioned. Version 1 files (before pins and frecency) still load without problems. `visit_count` defaults to 1 and pins start empty. You don't need to convert anything.

### Direct Pin Jumps (`g1`-`g9`)

Jump instantly to numbered pins without opening the browser:

```
g1   jump to pin 1
g2   jump to pin 2
...
g9   jump to pin 9
```

Pin the files you visit often, and you will soon jump to them without thinking about it.

### Jump to Most Recent (`g0`)

```
g0   jump to your most recent history entry
```

Use `g0` to go back to where you were last. No browser opens and you don't have to pick a label.

### Pin Slot Assignment (`gp1`-`gp9`)

Set the current location as a specific numbered pin:

```
gp3   the current location becomes pin 3 (if you have fewer than 2 pins, it gets the next free number)
```

This helps you keep your pins in the same order (e.g., "pin 1 is always my main file, pin 2 is always tests").

### Global Pins (`gP`, `gA`-`gZ`)

Global pins are bookmarks that work in every project:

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

There are 26 slots (A-Z). `P` and `S` can be set but have no jump key, because `gP` and `gS` do other things. Global pins are kept from one session to the next, and a pin is removed if its file no longer exists.

---

## Next Steps

→ **[Building Custom Motions](Building-Custom-Motions.md)**: Create your own

→ **[Pipeline Architecture](Pipeline-Architecture.md)**: How it works internally

→ **[Configuration](Configuration.md)**: All settings explained
