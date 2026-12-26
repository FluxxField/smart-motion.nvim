# Quick Start

Get SmartMotion running in 60 seconds.

---

## Installation

SmartMotion needs Neovim 0.13 or newer.

### lazy.nvim

```lua
{
  "FluxxField/smart-motion.nvim",
  ---@module "smart-motion"
  ---@type SmartMotionConfig
  opts = {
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
      misc = true,
      surround = true,   -- ds, cs, ys, gza, gzp, S + pair text objects + q/t/f
    },
  },
}
```

This turns on everything. To start small, turn on only `words`, `delete`, `change` and `yank`, and add the others later.

With [lazydev.nvim](https://github.com/folke/lazydev.nvim), the two `---@` lines let Neovim complete the settings and point out mistakes.

### packer.nvim

```lua
use {
  "FluxxField/smart-motion.nvim",
  config = function()
    require("smart-motion").setup({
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
        misc = true,
        surround = true,   -- ds, cs, ys, gza, gzp, S + pair text objects + q/t/f
      },
    })
  end,
}
```

---

## Try It Now

Restart Neovim (or source your config), then:

### 1. Jump to a Word
Press `w` → labels appear on words ahead → press a label → cursor jumps there

![w labels every word, and a label takes you there](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/jump-word.svg)

### 2. Delete a Word
Press `d` → press `w` → labels appear → press a label → that word is deleted. To delete the word you are on, press `dww`

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

### 3. Search and Jump
Press `s` → type characters → labels appear on matches as you type → press a label

![Labels while you type a search](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/search.svg)

### 4. Jump to a Function
Press `]]` → labels appear on all function definitions → press a label

### 5. Delete Around Function
Press `daf` → labels appear on all functions → select one → entire function deleted

![daf labels every function](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-function.svg)

### 6. Delete an Argument
With cursor in a function call, press `daa` → labels appear on arguments → select one → argument deleted (including comma)

### 7. Surround a Word
Press `ys` → press `iw` → labels appear on words → select one → type `(` → word is wrapped in parentheses. To wrap the word under the cursor, skip the label: `ysiw(`

### 8. Delete Surrounding Delimiters
Press `ds` → type `(` → labels appear on all `()` pairs → pick one → parentheses removed, contents kept. To remove the pair around the cursor, press `ds((`

### 9. Delete Surrounding Tags
In an HTML file: `<div>hello</div>` → press `ds` → type `t` → labels on tags → pick one → tags removed → `hello`

### 10. Unwrap a Function Call
On `print(foo, bar)` → press `ds` → type `f` → labels on function calls → pick one → `foo, bar`

### 11. Delete Quotes (Any Type)
Press `ds` → type `q` → labels appear on all `"`, `'`, `` ` `` pairs → pick one → quotes removed

### 12. Expand a Target Before Surrounding
Press `gza` → labels on words → pick a word → press `+` to expand forward → press `+` again → type `(` → multiple words wrapped in parentheses

### 13. See Which Keys Can Come Next
Press `di` and wait half a second → a list shows the keys you can press next

![di shows the text objects](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/next-keys.svg)

---

## What You Just Got

With all presets enabled, you have **175+ keybindings**:

| Preset | Keys |
|--------|------|
| **words** | `w` `b` `e` `ge` |
| **lines** | `j` `k` |
| **search** | `s` `S` `f` `F` `t` `T` `;` `,` `gs` |
| **delete** | `d` `rdw` `rdl` |
| **yank** | `y` `ryw` `ryl` |
| **change** | `c` |
| **paste** | `p` `P` |
| **objects** | `ii` `ai` `id` `ad` `iu` `au` `ik` `ak` `iv` `av` `ig` `ag` |
| **subwords** | `]w` `[w` `iS` `aS` |
| **treesitter** | `]]` `[[` `]c` `[c` `]b` `[b` `af` `if` `ac` `ic` `aa` `ia` `fn` `saa` `gS` `R` |
| **diagnostics** | `]d` `[d` `]e` `[e` |
| **git** | `]g` `[g` |
| **quickfix** | `]q` `[q` `]l` `[l` |
| **marks** | `g'` `gm` |
| **surround** | `ds` `cs` `ys` `gza` `gzp` `S` + pair text objects `()` `[]` `{}` `<>` `""` `''` `` `` `` + `q` `t` `f` |
| **misc** | `g/` `g.` `g0` `g1`-`g9` `gp` `gp1`-`gp9` `gP` `gA`-`gZ` `gmd` `gmy` `gQ` `gT` |

→ See **[Presets Guide](Presets.md)** for detailed explanations of each.

---

## Enable Only What You Want

Don't want to override native keys? Enable selectively:

```lua
presets = {
  -- Only enable these presets
  search = true,
  treesitter = true,
  diagnostics = true,
}
```

Or enable a preset but exclude specific keys:

```lua
presets = {
  words = {
    e = false,   -- don't override 'e'
    ge = false,  -- don't override 'ge'
  },
  search = true,
}
```

---

## Customize Labels

Change the hint characters (home row recommended):

```lua
opts = {
  keys = "fjdksleirughtynm",  -- default
  -- or for Colemak:
  -- keys = "arstneio",
}
```

Change colors:

```lua
opts = {
  highlight = {
    hint = { fg = "#FF2FD0" },
    two_char_hint = { fg = "#2FD0FF" },
    dim = "Comment",
  },
}
```

---

## Essential Settings

```lua
opts = {
  -- Hint characters (first char = most common)
  keys = "fjdksleirughtynm",

  -- Flow state timeout (ms) - how long between motions to stay in "flow"
  flow_state_timeout_ms = 300,

  -- Auto-jump when only one target exists
  auto_select_target = false,

  -- Show labels during native / search (toggle with <C-s>)
  native_search = true,

  -- Dim non-target text
  dim_background = true,

  -- Open folds at target position after jumping
  open_folds_on_jump = true,

  -- Save position to jumplist before jumping (j/k excluded to match native vim)
  save_to_jumplist = true,

  -- Search auto-proceed timeout (ms)
  search_timeout_ms = 500,

  -- Yank highlight flash duration (ms)
  yank_highlight_duration = 150,
}
```

---

## What's Next?

You're ready to use SmartMotion. Here's where to go next:

### Learn the Keybindings
→ **[Presets Guide](Presets.md)**: Every preset explained with examples

### Learn What Else It Can Do
→ **[Advanced Features](Advanced-Features.md)**: Flow state, multi-window, operator-pending mode

### Build Your Own
→ **[Build Your Own Motions](Building-Custom-Motions.md)**: Create custom motions in minutes

### Configure Everything
→ **[Configuration](Configuration.md)**: All options explained
