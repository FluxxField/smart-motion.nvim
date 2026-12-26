# Configuration

Complete guide to configuring SmartMotion.

---

## Default Configuration

```lua
{
  -- Characters used for hint labels (the first ones go to the closest targets)
  keys = "fjdksleirughtynm",

  -- Show labels as colored boxes instead of colored letters
  use_background_highlights = false,

  -- Highlight groups
  highlight = {
    hint = "SmartMotionHint",
    hint_dim = "SmartMotionHintDim",
    two_char_hint = "SmartMotionTwoCharHint",
    two_char_hint_dim = "SmartMotionTwoCharHintDim",
    dim = "SmartMotionDim",
    search_prefix = "SmartMotionSearchPrefix",
    search_prefix_dim = "SmartMotionSearchPrefixDim",
    selected = "SmartMotionSelected",
  },

  -- Enable/disable preset groups
  presets = {},

  -- Flow state timeout (ms): how long to stay in "flow" between motions
  flow_state_timeout_ms = 300,

  -- Dim non-target text for better label visibility
  dim_background = true,

  -- Maximum motions stored in repeat history
  history_max_size = 100,

  -- Automatically jump when only one target exists
  auto_select_target = false,

  -- Show labels during native / search (toggle with <C-s>)
  native_search = true,

  -- What a count does with a motion (like 5j): "target" or "native"
  count_behavior = "target",

  -- Open folds at target position after jumping
  open_folds_on_jump = true,

  -- Save position to jumplist before jumping
  save_to_jumplist = true,

  -- Maximum number of pin slots
  max_pins = 9,

  -- Search timeout: how long after typing before you move on to the labels (ms)
  search_timeout_ms = 500,

  -- Search idle timeout: exit the search if you type nothing for this long (ms)
  search_idle_timeout_ms = 2000,

  -- List the keys that can come next when you wait this long (ms), false for never
  key_help_delay_ms = 500,

  -- Yank highlight flash duration (ms)
  yank_highlight_duration = 150,

  -- Delete history entries older than this many days
  history_max_age_days = 30,

  -- Controls spacing when adding or changing surrounds
  surround_pad = "opening",

  -- Which picker shows targets in a list: "auto", "snacks", "telescope", "fzf-lua" or "select"
  picker = "auto",

  -- Extra keys you can press while labels are showing, and what each one does
  selection_keys = {
    ["<CR>"] = "select_first",       -- Enter selects the closest target
    ["*"] = "multi_select",          -- Pick several targets, Enter confirms
  },

  -- Keys that change a target after you have picked it (ys, gza, gs, gS)
  expansion_keys = {
    ["+"] = "expand_forward",        -- Add the next target
    ["-"] = "expand_backward",       -- Add the previous target
    v = "expand_to_label",           -- Grow to a label
    [";"] = "expand_to_node",        -- Grow to the syntax around it
    [","] = "shrink_to_node",        -- Shrink back again
    ["<BS>"] = "shrink",             -- Undo the last step
    ["*"] = "multi_select",          -- Pick more targets
  },

  -- Pick several targets with a count
  multi_select = {
    enabled = false,
    unlimited_on_zero = false,
  },
}
```

---

## Completion and Checks in Your Editor

SmartMotion comes with types for its settings. If you use [lazydev.nvim](https://github.com/folke/lazydev.nvim) and `lua_ls`, add two lines above `opts` to turn the types on:

```lua
{
  "FluxxField/smart-motion.nvim",
  ---@module "smart-motion"
  ---@type SmartMotionConfig
  opts = {
    presets = { words = true },
  },
}
```

Your editor then completes the settings, the presets and the names of their keys, and marks a mistake like `words = 5`. The same works for `require("smart-motion").motions.register(...)`.

---

## Hint Keys

The `keys` string defines which characters are used for labels:

```lua
keys = "fjdksleirughtynm"  -- default, home row focused
```

**Tips:**
- Put most-used keys first (they're assigned to closest targets)
- Use home row keys for speed
- With more keys, more targets get a one-character label before two-character labels are needed

**Alternative layouts:**

```lua
-- Colemak
keys = "arstneio"

-- Dvorak
keys = "aoeuhtns"

-- Minimal (fewer keys, more double-character labels)
keys = "fjdksl"

-- Extended (more one-character labels)
keys = "fjdksleirughtynmcvbxzaoqp"
```

**How labels are assigned:**
- With N keys, up to N targets get one-character labels. With more targets, some keys start two-character labels instead
- Two-character labels use combinations (N² possible)
- For most motions the closest targets get the shortest labels. `s` and `S` give out labels starting from the top of the window

---

## Presets

Enable motion groups:

```lua
presets = {
  words = true,        -- w, b, e, ge
  lines = true,        -- j, k
  search = true,       -- s, S, f, F, t, T, ;, ,, gs
  delete = true,       -- d, dt, dT, rdw, rdl
  yank = true,         -- y, yt, yT, ryw, ryl
  change = true,       -- c, ct, cT
  paste = true,        -- p, P
  objects = true,      -- ii, ai, id, ad, iu, au, ik, ak, iv, av, ig, ag
  subwords = true,     -- ]w, [w, iS, aS
  treesitter = true,   -- ]], [[, ]c, [c, ]b, [b, af, if, ac, ic, aa, ia, fn, saa, gS, R
  diagnostics = true,  -- ]d, [d, ]e, [e
  git = true,          -- ]g, [g
  quickfix = true,     -- ]q, [q, ]l, [l
  marks = true,        -- g', gm
  misc = true,         -- g/ g. g0 g1-g9 gp gP gA-gZ gmd gmy (key list, history, pins, global pins)
  surround = true,     -- ds, cs, ys, gza, gzp, visual S, pair, quote and tag text objects
}
```

### Selective Enable

```lua
presets = {
  search = true,
  treesitter = true,
  -- others disabled
}
```

### Exclude Specific Keys

```lua
presets = {
  words = {
    e = false,   -- don't override 'e'
    ge = false,  -- don't override 'ge'
  },
  search = {
    s = false,   -- keep native 's' (substitute)
  },
}
```

### Override Motion Settings

```lua
presets = {
  words = {
    w = {
      map = false,  -- register but don't auto-map
    },
  },
}
```

Map manually later:
```lua
require("smart-motion").motions.map_motion("w")
```

### Per-Motion Label Customization

Control which characters are used as labels for specific motions:

```lua
presets = {
  lines = {
    -- exclude j and k from labels so they don't interfere with line motions
    j = { exclude_keys = "jk" },
    k = { exclude_keys = "jk" },
  },
  words = {
    -- use only these characters as labels for w
    w = { keys = "fdsarewq" },
  },
}
```

| Option | Type | Description |
|--------|------|-------------|
| `keys` | string | Replaces all the default label characters: only these characters are used |
| `exclude_keys` | string | Removes these characters from the default label characters (upper and lower case) |

With either option, SmartMotion still applies its other label rules: it does not use the motion key as a label, or a letter that could continue your search. If you set both options, SmartMotion starts with the characters in `keys` and removes the ones in `exclude_keys`.

See **[Presets Guide](Presets.md)** for complete preset documentation.

For practical examples of what you can customize (multiline f, single-char find, camelCase words, and more), see the **[Recipes](Recipes.md)** guide.

---

## Highlights

Customize colors with tables or existing highlight group names:

```lua
highlight = {
  -- Custom colors
  hint = { fg = "#FF2FD0", bold = true },
  two_char_hint = { fg = "#2FD0FF" },

  -- Use existing highlight groups
  dim = "Comment",
  selected = { bg = "#444444" },  -- only a color table works here, not a group name
}
```

### Available Groups

| Group | Default | Purpose |
|-------|---------|---------|
| `hint` | SmartMotionHint | Primary single-char label |
| `hint_dim` | SmartMotionHintDim | Dimmed single-char label |
| `two_char_hint` | SmartMotionTwoCharHint | Two-char label |
| `two_char_hint_dim` | SmartMotionTwoCharHintDim | Dimmed two-char label |
| `dim` | SmartMotionDim | Background dim for non-targets |
| `search_prefix` | SmartMotionSearchPrefix | Search text prefix |
| `search_prefix_dim` | SmartMotionSearchPrefixDim | Dimmed search prefix |
| `selected` | SmartMotionSelected | Multi-cursor selected targets |

### Custom Color Table

```lua
{
  fg = "#RRGGBB",     -- foreground color
  bg = "#RRGGBB",     -- background color
  bold = true,        -- bold text
  italic = true,      -- italic text
  underline = true,   -- underlined text
}
```

### Background Mode

Show labels as colored boxes instead of colored letters:

```lua
use_background_highlights = true
```

---

## Flow State

While you keep moving, SmartMotion skips the labels and takes the next target, so you can hold `w` like in Vim:

```lua
flow_state_timeout_ms = 300  -- default
```

![After you use a label, w and j move without showing labels](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/flow.svg)

**How it works:**
1. Trigger a motion, then press a label or repeat the motion key
2. Within the timeout, press another motion key
3. SmartMotion jumps to that motion's first target at once, without labels

Combos like `ea` and `wx` work as in Vim too. See [Keys That Aren't Labels](Advanced-Features.md#keys-that-arent-labels).

**Adjust timing:**
```lua
flow_state_timeout_ms = 500  -- slower, more forgiving
flow_state_timeout_ms = 150  -- faster, for experienced users
flow_state_timeout_ms = 0    -- disable flow state
```

---

## Native Search

Show labels while you search with `/` and `?`:

```lua
native_search = true  -- default
```

**How it works:**
1. Press `/` and type your search
2. Labels appear on matches as you type
3. Press Enter → cmdline closes, labels remain
4. Press a label to jump

**Toggle during search:** Press `<C-s>` to turn labels on/off.

**Disable:**
```lua
native_search = false
```

---

## Auto Select

Automatically jump when only one target exists:

```lua
auto_select_target = true  -- default: false
```

When enabled, if your motion finds exactly one target, SmartMotion jumps right away without showing labels. Searches (`f`, `F`, `t`, `T`, `s`, `S`) still show a label.

---

## Count Behavior

Control what happens when you type a count with a motion, like `5j` or `d2t)`:

```lua
count_behavior = "target"  -- default
```

**`"target"` (default):** The count selects the Nth target directly. SmartMotion shows no labels and jumps at once. `5j` jumps to the 5th line target below the cursor. If there are fewer targets than the count, a jump goes to the last one. With an operator, `w`, `b`, `e`, `j` and `k` then go as far as Vim would, and `f`, `F`, `t` and `T` do nothing.

**`"native"`:** SmartMotion does not use the count. It passes the count and the motion on to Vim. `5j` moves 5 lines down, exactly like vanilla vim.

```lua
-- Jump to the 5th target (default)
count_behavior = "target"

-- Pass through to native vim motion
count_behavior = "native"
```

**Applies to:** `w`, `b`, `e`, `ge`, `j`, `k`, `f`, `F`, `t`, `T`, and any custom motion with a `count` case in `when`

### Counts with operators

The count can go before the operator, after it, or both (they multiply, like in Vim):

```
3dw  d3w     delete three words
d2j  3dd     delete three lines
d3aw         delete three words, spaces included
d2t)         delete up to the 2nd ")"
d2i(         delete everything inside the pair around the pair you are in
>3j          indent this line and the three below it
```

- `d`, `y` and `c` with `w`, `b`, `e`, `j` or `k` cover the same text as in Vim, in both modes. With `"target"`, SmartMotion handles the count itself, so custom operators can take counts too.
- With `f`, `F`, `t` and `T`, `"target"` acts on the Nth match and `"native"` uses Vim's one-character search.
- With `multi_select = { enabled = true }`, the count is how many labels you pick instead. See [Multi-Select](#multi-select).

---

## Background Dimming

Dim non-target text for better label visibility:

```lua
dim_background = true   -- dimming enabled (default)
dim_background = false  -- dimming disabled
```

The dimmed text is halfway between your colorscheme's text and background colors, and changes when you change colorscheme. For another color, set `dim`:

```lua
highlight = {
  dim = { fg = "#555555" },
}
```

---

## Fold Handling

Control whether folds are opened when jumping to a target:

```lua
open_folds_on_jump = true   -- open folds at target (default)
open_folds_on_jump = false  -- keep folds closed
```

When enabled, SmartMotion runs `zv` after every jump to reveal the target line. This applies to all jumps, including jumps from motions, from the history and to pins. An operator leaves folds as they are: a closed fold counts as one line, and the operator acts on the whole fold, as in Vim.

Disable this if you prefer folds to stay closed and want to open them manually.

---

## Jumplist

Control whether SmartMotion saves the current position to the jumplist before jumping:

```lua
save_to_jumplist = true   -- save to jumplist (default)
save_to_jumplist = false  -- don't save to jumplist
```

When enabled, SmartMotion sets the `m'` mark before every jump, so `<C-o>` takes you back. This applies to all jumps, including jumps from motions, from the history and to pins.

> **Note:** `j`/`k` line motions never save to the jumplist, just like in Vim, where simple line movements don't appear in `<C-o>`/`<C-i>` history. This is true for `j`/`k` on their own and after an operator, as in `dj`/`dk`.

Disable this if you don't want SmartMotion to fill your jumplist, especially with many short jumps.

---

## Pins

Configure the maximum number of pin slots:

```lua
max_pins = 9   -- default (labels 1-9)
max_pins = 20  -- more pin slots
```

Controls how many positions can be pinned via `gp`. The history browser and `g1`-`g9` only reach the first 9 pins.

---

## Search Timeouts

Set how long a search waits before it moves on to the labels or exits:

```lua
search_timeout_ms = 500       -- default: move on to the labels after you type
search_idle_timeout_ms = 2000 -- default: exit the search if you type nothing
```

**`search_timeout_ms`**: After you type in a search motion (`s`, `S`, `f`, `F`, `t`, `T`, `R`), this is how long SmartMotion waits before it moves on to label selection by itself. A lower value is quicker. A higher value gives you more time to finish your search. Press `Enter` to go to the labels without waiting.

**`search_idle_timeout_ms`**: If you trigger a search motion but don't type anything, SmartMotion exits after this timeout. Set it higher if you need more time to think. `R` keeps waiting until you type or press `Esc`.

```lua
search_timeout_ms = 300       -- shorter wait, for fast typists
search_timeout_ms = 800       -- longer wait, more time to type

search_idle_timeout_ms = 5000 -- wait much longer before exiting
```

---

## Key Help

When you stop in the middle of a command, SmartMotion lists the keys that can come next:

```lua
key_help_delay_ms = 500   -- default: half a second
key_help_delay_ms = 1000  -- only after a longer pause
key_help_delay_ms = false -- never
```

![After you type di, a list shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

If you have which-key, the list uses its colors (`WhichKey`, `WhichKeyNormal`, `WhichKeyTitle`). See **[Advanced Features: Key Help](Advanced-Features.md#key-help)**.

---

## Yank Highlight

Control how long the yank flash is shown after yanking with SmartMotion operators:

```lua
yank_highlight_duration = 150  -- default (ms)
yank_highlight_duration = 300  -- longer flash
yank_highlight_duration = 0    -- disable yank highlight
```

It does the same job as the duration setting of Neovim's `vim.hl.on_yank()`. It applies to yanks with the `y` operator and with treesitter search.

---

## History

Configure motion history size:

```lua
history_max_size = 100 -- default
history_max_size = 200  -- keep more history
history_max_size = 0   -- keep no history (pins are still saved)
```

Controls how many entries are stored for `g.` (history browser). History persists across Neovim sessions, stored per-project in `~/.local/share/nvim/smart-motion/history/`. SmartMotion automatically removes entries that point to deleted files.

Configure how long history entries are retained:

```lua
history_max_age_days = 30  -- default
history_max_age_days = 90  -- keep entries longer
history_max_age_days = 7   -- remove old entries sooner
```

SmartMotion throws away older entries when it loads the history at startup, and when it merges its history with the file on disk.

See **[Advanced Features: Motion History](Advanced-Features.md#motion-history)** for full details.

---

## Selection Keys

Configure special keys that trigger actions during label selection. These two are enabled by default:

```lua
selection_keys = {
    ["<CR>"] = "select_first",
    ["*"] = "multi_select",
}
```

**How it works:**
1. A motion triggers and labels appear
2. Instead of pressing a label, press a configured key
3. SmartMotion runs that key's handler (the function behind the action)

### Built-in Handlers

| Handler Name | Suggested Key | Return | Description |
|---|---|---|---|
| `select_first` | `<CR>` | exits | Selects the target the cursor is in. If the cursor is not in one, selects the next target, or the one before if there is no next target |
| `select_last` | `<S-CR>` | exits | Selects the last (furthest) target |
| `multi_select` | `*` | exits | Pick several targets, see [Multi-Select](#multi-select) |
| `toggle_hint_position` | `<M-h>` | stays | Toggles hint labels between start/end of targets |
| `toggle_direction` | `<M-d>` | re-runs | Flips search direction (forward/backward) |
| `toggle_multi_window` | `<M-w>` | re-runs | Toggles single/multi-window target collection |
| `expand_search_scope` | `<M-e>` | re-runs | Doubles the search scope (max_lines) |

Two more handlers, `select_by_label` and `select_nth`, are for a motion's [`selection`](API-Reference.md#registries) setting. They are not meant to be put on a key.

Enable the ones you want by adding them to your config. You can use any keys you like. Your entries are added to the defaults; to turn a default key off, set it to an empty string, like `["*"] = ""`:

```lua
selection_keys = {
    ["<CR>"]   = "select_first",
    ["<S-CR>"] = "select_last",
    ["<M-h>"]  = "toggle_hint_position",
    ["<M-d>"]  = "toggle_direction",
    ["<M-w>"]  = "toggle_multi_window",
    ["<M-e>"]  = "expand_search_scope",
}
```

### Examples

```
fa<CR><CR>  jump to the first "a": the first <CR> ends the typing, the second picks the first match
dw<CR>      delete the first word target
ds(<CR>     delete the parentheses around the cursor
w<M-h>      move the labels to the ends of the words, then pick a label
w<M-d>      switch to the words before the cursor, then pick a label
s<M-w>      toggle multi-window search, then pick a label
dw*         pick several words, then <CR> to delete them all
```

### Handler Return Values

The value a handler returns decides what happens next:

- **`true`**: accept the selection and exit (like `select_first`, `select_last`)
- **`false`**: keep the labels up and wait for the next keypress (like `toggle_hint_position`)
- **`"rerun"`**: run the whole motion again with the changed settings, then wait for a label again (like `toggle_direction`, `toggle_multi_window`, `expand_search_scope`)

### Disable

```lua
selection_keys = false
```

### Custom Handlers

Selection handlers are registered modules, like collectors, extractors, and actions:

```lua
require("smart-motion").selection_handlers.register("my_handler", {
    run = function(ctx, cfg, motion_state)
        -- Modify motion_state, re-render hints, etc.
        -- Return true to exit selection, false to stay
        return true
    end,
})

-- Then reference it in config:
selection_keys = {
    ["<CR>"] = "select_first",
    ["<Tab>"] = "my_handler",
}
```

Write keys in Vim's key notation: `<CR>`, `<Tab>` and `<M-h>` all work.

---

## Multi-Select

Act on several targets at once. There are two ways.

![Quotes around three words with one command](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/several-words.svg)

**Press `*` while labels are showing**, then pick as many labels as you want. This is on by default:

```
dw*  then labels, then <CR>     delete all the picked words
cw*  then labels, then <CR>     change them together, typing once
yw*  then labels, then <CR>     yank them, one per line
```

- Picking a label again removes it, `<BS>` removes the last one, `<Esc>` cancels
- Actions that can only have one target, like `jump`, use the picked target that comes first in the buffer

**Use a count.** This is off by default, because it replaces what a [count](#count-behavior) normally does:

```lua
multi_select = {
  enabled = true,             -- d3w: pick 3 labels, runs after the 3rd
  unlimited_on_zero = false,  -- true: every motion waits for labels until <CR>, without a count too
}
```

To set it for one motion, put `multi_select` in that motion's `options`.

---

## Expansion Keys

These keys change a target after you have picked it. See **[Advanced Features: Target Expansion](Advanced-Features.md#target-expansion)**:

```lua
expansion_keys = {
    ["+"] = "expand_forward",
    ["-"] = "expand_backward",
    v = "expand_to_label",
    [";"] = "expand_to_node",
    [","] = "shrink_to_node",
    ["<BS>"] = "shrink",
    ["*"] = "multi_select",
}
```

![A picked word grows to the syntax around it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/grow.svg)

**Default keys:**

| Key | Action | Description |
|-----|--------|-------------|
| `+` | `expand_forward` | Add the next target |
| `-` | `expand_backward` | Add the previous target |
| `v` | `expand_to_label` | Show the labels again, and grow to the one you pick |
| `;` | `expand_to_node` | Grow to the syntax around it (needs a treesitter parser) |
| `,` | `shrink_to_node` | Go back to the selection you had before `;` |
| `<BS>` | `shrink` | Undo the last step |
| `*` | `multi_select` | Pick more targets by label, `<CR>` confirms |

Any other key ends the growing and is passed on to the action. For `ys`, that key is the delimiter.

You can also press these keys instead of the first label, to start with the target at the cursor. If one of these keys is also in `keys`, these motions do not use it as a label.

**Disable growing** (`*` still picks several targets, because it is also set in `selection_keys`):

```lua
expansion_keys = false
```

**Remap to different keys** (added to the defaults; `["+"] = ""` turns one off):

```lua
expansion_keys = {
    ["<Tab>"] = "expand_forward",
    ["<S-Tab>"] = "expand_backward",
    ["<BS>"] = "shrink",
}
```

Motions with `expansion_enabled = true` wait for these keys after you pick the first target. These are `ys`, `gza`, `gs` and `gS`. Other motions wait for these keys only after you press `*`. You can use `*` with `ds` and `cs`, but you can't grow their targets.

---

## Picker

Motions with `visualizer = "picker"`, like `gTf`, show their targets in a searchable list:

```lua
picker = "auto"  -- default
```

**Setting:** `picker`

**Type:** `"auto"` | `"snacks"` | `"telescope"` | `"fzf-lua"` | `"select"`

**Default:** `"auto"`: snacks if its picker is enabled, then Telescope, then fzf-lua, then `vim.ui.select`

`"select"` is Neovim's own list, which plugins such as mini.pick can replace. If the picker you name is not installed, SmartMotion uses `"auto"`. You can also set the picker for one motion: `options = { picker = "telescope" }`.

---

## Surround Padding

Control whether surrounding pairs add inner padding (spaces inside the delimiters):

```lua
surround_pad = "opening"  -- default
```

**Setting:** `surround_pad`

**Type:** `"opening"` | `"closing"` | `false`

**Default:** `"opening"`

**Behavior by value:**

- **`"opening"` (default):** Opening characters (`(`, `{`, `[`, `<`) add inner padding. Closing characters do not.
  - `ysaw(` → `( word )`
  - `ysaw)` → `(word)`

- **`"closing"`:** Closing characters add padding instead. Opening characters do not.
  - `ysaw)` → `( word )`
  - `ysaw(` → `(word)`

- **`false`:** No padding ever. Opening and closing characters both wrap without spaces.
  - `ysaw(` → `(word)`
  - `ysaw)` → `(word)`

Quotes (`"`, `'`, `` ` ``) never pad regardless of setting.

Tags (`t`) and function calls (`f`) never pad. They have their own format (`<tag>content</tag>`, `name(content)`).

```lua
{
  surround_pad = "opening",  -- default: ( pads, ) doesn't
  -- surround_pad = "closing", -- the other way around: ) pads, ( doesn't
  -- surround_pad = false,     -- no padding ever
}
```

The surround preset includes `q` (any kind of quote), `t` (HTML/XML tags) and `f` (function calls, for `dsf` and `csf`). The treesitter preset has `f` too, for `dif` and `daf`. Each can be turned off:

```lua
presets = {
  surround = { q = false, t = false },
  treesitter = { f = false },  -- no dif and daf, but dsf and csf stay
}
```

---

## Complete Example

```lua
{
  "FluxxField/smart-motion.nvim",
  opts = {
    -- Colemak-friendly keys
    keys = "arstneiodhqwfpgjluy",

    -- Slightly longer flow timeout
    flow_state_timeout_ms = 400,

    -- Auto-jump on single target
    auto_select_target = true,

    -- Count selects nth target for j/k
    count_behavior = "target",

    -- Custom highlights
    highlight = {
      hint = { fg = "#FF6B6B", bold = true },
      two_char_hint = { fg = "#4ECDC4" },
      dim = "Comment",
    },

    -- Enable most presets, customize some
    presets = {
      words = true,
      lines = true,
      search = {
        s = true,
        S = true,
        f = true,
        F = true,
        t = true,
        T = true,
        gs = false,  -- don't need visual select
      },
      delete = true,
      yank = true,
      change = true,
      paste = false,  -- use native paste
      treesitter = true,
      diagnostics = true,
      git = true,
      quickfix = true,
      marks = true,
      misc = true,
      surround = true,
    },

    -- Disable native search labels
    native_search = false,

    -- Keep folds closed when jumping
    open_folds_on_jump = false,

    -- Don't add SmartMotion jumps to the jumplist
    save_to_jumplist = false,

    -- More pin slots
    max_pins = 20,

    -- Move on to the labels sooner when searching
    search_timeout_ms = 300,

    -- Longer yank flash
    yank_highlight_duration = 300,

    -- Keep history for 90 days
    history_max_age_days = 90,

    -- Turn off all extra keys while labels show, such as <CR> and *
    -- selection_keys = false,
  },
}
```

---

## With a config Function

For more control, use a config function:

```lua
{
  "FluxxField/smart-motion.nvim",
  config = function()
    local sm = require("smart-motion")

    sm.setup({
      keys = "fjdksleirughtynm",
      presets = {
        words = true,
        search = true,
        treesitter = true,
      },
    })

    -- Register custom motions after setup
    sm.motions.register("<leader>j", {
      collector = "lines",
      extractor = "words",
      filter = "filter_words_after_cursor",
      visualizer = "hint_start",
      action = "jump_centered",
      map = true,
      modes = { "n", "x" },
    })

    -- Register custom modules
    local registries = require("smart-motion.core.registries"):get()
    registries.filters.register("my_filter", MyFilterModule)
  end,
}
```

---

## Next Steps

→ **[Presets Guide](Presets.md)**: All presets explained

→ **[Building Custom Motions](Building-Custom-Motions.md)**: Create your own

→ **[Advanced Features](Advanced-Features.md)**: Flow state, multi-window, more
