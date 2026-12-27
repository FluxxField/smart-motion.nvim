# Why SmartMotion?

You have choices. Hop, leap, flash, mini.jump. They're all excellent plugins. So why SmartMotion?

---

## Standing on the Shoulders of Giants

SmartMotion wouldn't exist without the plugins that came before it.

[hop.nvim](https://github.com/smoka7/hop.nvim) pioneered hint-based jumping in Neovim. It proved that label-driven navigation could be fast, intuitive, and a genuine improvement over counting lines or searching. Every motion plugin since, including SmartMotion, owes something to hop.

[leap.nvim](https://codeberg.org/andyg/leap.nvim) (and [lightspeed.nvim](https://github.com/ggandor/lightspeed.nvim) before it) introduced the elegant 2-character search pattern. The "clairvoyant" highlighting, the minimal keystrokes, the focus on getting you there in two characters. It's a beautifully refined experience.

[flash.nvim](https://github.com/folke/flash.nvim) raised the bar for what a motion plugin could be. Treesitter integration, search-based jumping, remote operations, multi-window support. Flash showed that motion plugins could be feature-rich without being overwhelming.

[mini.jump](https://github.com/echasnovski/mini.nvim#mini.jump) showed that minimalism can be a feature. Part of the excellent mini.nvim ecosystem, it does character jumping cleanly and fast.

**These are all great plugins.** If you're happy with any of them, that's a perfectly good choice. They're well-maintained, well-documented, and solve real problems well.

SmartMotion's goal is different: take the best ideas from all of them, unify them under one architecture, and then go further, into territory no motion plugin has explored.

---

## What SmartMotion Does Differently

### 1. Zero-Config Composability

![dw labels every word, and the label of a word deletes it](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-word.svg)

This is SmartMotion's core insight. Operators and motions are separate concerns that compose automatically via the inference system.

Enable `words` and `delete` as presets. Now `dw`, `db`, `de`, `dge` all work, no mappings defined. Enable `yank` too. Now `yw`, `yb`, `ye`, `yge` also work. Enable `search`, and now `ds`, `dS`, `df`, `dt` all work too. Every motion preset **multiplies** with every operator preset.

```
Enable a motion → every operator can use it
Enable an operator → it works with every motion
The growth is multiplicative, not additive
```

16 composable motions × 5 operators = **80 combinations from 21 keys**, all inferred automatically. No explicit mapping for any of them.

- **Motions:** `w`, `b`, `e`, `]w`, `[w`, `j`, `k`, `s`, `S`, `f`, `F`, `t`, `T`, `;`, `,` and `fn`
- **Operators:** `d`, `y`, `c`, `p` and `P`

With the `surround` preset on, `ds`, `cs` and `ys` change surroundings instead of searching.

```lua
-- This is ALL you need.
presets = {
  words = true,    -- registers w, b, e, ge
  lines = true,    -- registers j, k
  search = true,   -- registers s, S, f, F, t, T
  delete = true,   -- d now works with ALL of the above
  yank = true,     -- y now works with ALL of the above
  change = true,   -- c now works with ALL of the above
}
-- Result: dw, db, de, dj, dk, ds, dS, df, dF, dt, dT,
--         yw, yb, ye, yj, yk, ys, yS, yf, yF, yt, yT,
--         cw, cb, ce, cj, ck, cs, cS, cf, cF, ct, cT, ...
```

And it extends automatically. If you build a custom composable motion, every operator can use it immediately. No additional config needed.

Hop, leap and flash also work after an operator, but through their own keys: you press `d`, then the plugin's jump key. SmartMotion puts labels on the motions you already use, so `dw` and `dj` show them without a mapping for each pair.

### 2. Flow State

Labels are the quickest way to a word across the screen, but they slow you down when you only want the next one. SmartMotion gives you both, without a setting or a second set of keys. While the labels are showing, it depends on what you press next:

- **A label** takes you to its target.
- **A motion key** moves on to the next target, without labels.
- **A key that isn't a label** works as in Vim: `ea` adds to the end of the word, and `wx` deletes the first letter of the next one.

After that, press any motion key within 300ms, and you move at once, without labels. Hold `w`, and it moves word by word like native Vim. You can also mix motions, such as `w`, `j` and `b`.

This solves a real problem: other motion plugins force a choice between precision (labels) and speed (native feel). You can't have both. SmartMotion gives you both: labels when you need to aim, instant movement when you're flowing through code.

The idea is simple: while you keep moving, SmartMotion skips the labels and takes the next target. [How that works in detail](Advanced-Features.md#flow-state).

The 300ms window resets on every motion, so you can chain indefinitely. And you can chain *different* motions: word jump into line jump and back, all without seeing hints. Searches still need their text first, and operators like `dw` always show labels, so you never delete something you did not pick.

![After a label, w and j just move](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/flow.svg)

We don't know of another motion plugin that does this.

### 3. Pipeline-Based Text Objects

`af`, `if`, `ac`, `ic`, `aa`, `ia` are real text objects in operator-pending and visual mode, and `fn` works after an operator.

![daf labels every function](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/delete-function.svg)

They work with *any* Vim operator. That is not just `d`, `y` and `c`, but also `gq`, `=`, `>`, `gU`, `!` and `zf`:

```
daf   → delete around function
=if   → auto-indent function body
>ac   → indent entire class
gqaf  → format a function
gUfn  → uppercase a function name
yaa   → yank argument with separator
vif   → visually select function body
```

No explicit mappings needed for any of these. The text objects are pipeline-based: they show labels on all matching treesitter nodes, you pick one, and the pending operator applies.

This goes beyond what nvim-treesitter-textobjects offers because SmartMotion's text objects let you pick *which* function to act on, not just the nearest one.

### 4. Multi-Char Motion Inference

Type `dfn` quickly and SmartMotion resolves `fn` as "function name." Type `df` and pause, and it falls through to find-char. The system uses `timeoutlen`-based resolution: after reading `f`, it checks if any longer composable motion starts with `f` (yes, `fn`). It waits for more input. If `n` arrives quickly, it resolves as `fn`. If nothing arrives, it resolves as `f`.

`dfn` typed quickly selects function names, and `df` + char still works as find-char. The one catch: to search for text that starts with `n`, pause briefly after `df`.

### 5. Label Conflict Avoidance

When searching for "fu", SmartMotion won't assign "n" as a label if the match is followed by "n", because pressing "n" would be ambiguous (select this target, or continue typing "fun"?).

This sounds small, but it eliminates an entire class of frustrating misselections. Labels are always unambiguous. You never accidentally select a target when you meant to keep typing.

Applies to live search (`s`), fuzzy search (`S`), `f`/`F`/`t`/`T`, native search (`/`/`?`), and treesitter search (`R`). Flash does the same for its searches.

### 6. A Full History System

`g.` opens a floating browser with frecency-ranked history, persistent pins (`gp`, like harpoon), `j`/`k` navigation with live preview, `/search` filtering, and remote action mode (`d`/`y`/`c` on any entry without navigating there). `g1`-`g9` jump instantly to pins. `g` plus a capital letter jumps to cross-project global pins (except `gP` and `gS`, which do other things). History persists across sessions.

This isn't a basic "recent locations" list. It's a full navigation system:
- **Frecency** ranks by visit count × time decay (not just recency)
- **Pins** are harpoon-style bookmarks (up to 9 per project, 26 global)
- **Preview** shows context around each entry as you navigate
- **Action mode** lets you delete, yank, or change targets remotely from the browser
- **Session merging** means multiple Neovim instances share history safely

Other motion plugins don't touch this space at all. SmartMotion lets you replace harpoon entirely.

### 7. It's a Framework

Every built-in motion uses the same public API you do. The pipeline is open:

![dw, one part at a time](https://raw.githubusercontent.com/FluxxField/smart-motion.nvim/master/assets/parts.svg)

Each stage is a swappable module with a global registry. Register custom collectors, extractors, filters, actions. Build motions that don't exist yet:

```lua
-- The built-in 'w' motion, slightly shortened
require("smart-motion").motions.register("w", {
  collector = "lines",
  extractor = "words",
  filter = "filter_words_after_cursor",
  visualizer = "hint_start",
  action = "jump_centered",
  composable = true,
  map = true,
  modes = { "n", "x", "o" },
})
```

There's no hidden internal API. What SmartMotion uses, you can use.

Flash and leap can be extended too: you can give them your own targets and your own action. SmartMotion splits the job into more parts and lets you name, register and reuse each one. The `treesitter` collector, the `live_search` extractor, the `textobject_select` action: they're all modules you could have written yourself and registered into the system.

---

## Detailed Comparison

### vs. hop.nvim

**Hop** pioneered the hint-based jumping pattern in Neovim. It's fast, reliable, and battle-tested. If you just need labels on words and lines, hop does that well with minimal complexity.

| Aspect | hop.nvim | SmartMotion |
|--------|----------|-------------|
| Word/line jumping | ✓ | ✓ |
| Pattern search | ✓ | ✓ |
| camelCase jumping | ✓ (`:HopCamelCase`) | ✓ |
| Treesitter integration | Node jumping (`:HopNodes`) | Full |
| Treesitter text objects | | ✓ |
| Composable operators | After an operator, with its own keys | ✓ |
| Multi-window | ✓ (`MW` commands) | ✓ |
| Remote operations | Yank and paste | ✓ |
| Flow state | | ✓ |
| Motion history + pins | | ✓ |
| Custom motion creation | Limited | Built-in |

**Where Hop wins**: Simplicity. Less surface area means less to learn and less to go wrong. If you only need word/line jumping, hop is a proven choice with years of stability behind it.

**Where SmartMotion wins**: Treesitter text objects, composable operators, flow state, history, extensibility.

---

### vs. leap.nvim

**Leap** introduced the elegant 2-character search pattern. Its search UX is laser-focused and beautifully refined. Type two characters and you're there.

| Aspect | leap.nvim | SmartMotion |
|--------|-----------|-------------|
| 2-char search | ✓ | ✓ |
| Multi-window | ✓ | ✓ |
| Treesitter node selection | ✓ | ✓ |
| Treesitter text objects | | ✓ |
| Composable d/y/c | After an operator, with its own keys | ✓ |
| Live incremental search | | ✓ |
| Fuzzy search | | ✓ |
| Remote operations | ✓ (any motion or text object) | Delete, yank and selected text objects |
| Flow state | | ✓ |
| Motion history + pins | | ✓ |
| Custom motion creation | Your own targets and action | Full pipeline |

**Where Leap wins**: The 2-character search experience. Leap is focused on one interaction pattern and does it exceptionally. The "clairvoyant" highlighting, the minimal keystrokes, the feel of typing two characters and landing exactly where you want. It's hard to beat in terms of pure search polish. If 2-char search is your primary motion pattern, leap's refinement is worth considering. Its remote mode is also more general: you can run any motion or text object at a distance and come back.

**Where SmartMotion wins**: Breadth. SmartMotion has 2-char search (`f`/`F`) plus live search, fuzzy search, composable operators, text objects, flow state, history, and full extensibility.

---

### vs. flash.nvim

**Flash** is the most feature-complete alternative. It has excellent treesitter integration, search-based jumping, remote operations, multi-window support, and a large, active community.

| Aspect | flash.nvim | SmartMotion |
|--------|------------|-------------|
| Search-based jumping | ✓ | ✓ |
| Treesitter integration | ✓ | ✓ |
| Treesitter text objects | | ✓ |
| Multi-window | ✓ | ✓ |
| Composable operators | Partial | Full |
| Remote operations | ✓ | ✓ |
| Fuzzy search | ✓ (`fuzzy` mode) | ✓ |
| Label conflict avoidance | ✓ | ✓ |
| Flow state | | ✓ |
| Multi-cursor selection | | ✓ |
| Argument swap | | ✓ |
| Treesitter incremental select | ✓ | ✓ |
| Motion history + pins | | ✓ |
| Custom motion creation | Your own matcher, labels and action | Full pipeline |

**Where Flash wins**: Maturity and community. Flash is well-maintained, widely used, and has extensive documentation. Flash's treesitter search labels all ancestor nodes of all matches at once, a single-step approach that can be faster than SmartMotion's two-phase flow for simple cases with few matches. Flash also has broader ecosystem integration (telescope, fzf-lua, etc.).

**Treesitter Search difference**: Flash labels all ancestor nodes of all matches simultaneously. SmartMotion uses a two-phase approach: first pick which match you care about, then pick the ancestor scope. With many matches, Flash's single-step can flood the screen with labels, while SmartMotion narrows down first. The end result is identical (the operator applies to the full node), but the path differs. Neither is strictly better; it depends on the situation.

**Where SmartMotion wins**: Full composability (the inference system gives you 80 combinations from 21 keys, where flash uses its own jump key after the operator), flow state, pipeline-based text objects that work with any vim operator, motion history with pins, and the ability to build entirely custom motions via the pipeline.

---

### vs. mini.jump

**mini.jump** is part of the excellent mini.nvim ecosystem. It's minimal, fast, and does character jumping cleanly.

| Aspect | mini.jump | SmartMotion |
|--------|-----------|-------------|
| Character jumping | ✓ | ✓ |
| Word jumping | Via mini.jump2d | ✓ |
| Treesitter integration | | ✓ |
| Composable operators | | ✓ |
| Multi-window | | ✓ |
| Flow state | | ✓ |
| Ecosystem integration | mini.nvim | Standalone |

**Where mini.jump wins**: If you're invested in the mini.nvim ecosystem, mini.jump fits naturally alongside mini.ai, mini.surround, mini.pairs, etc. It's lightweight and doesn't try to do too much. Sometimes that's exactly what you want.

**Where SmartMotion wins**: If you want a comprehensive standalone solution that covers jumping, searching, treesitter navigation, composable operators, text objects, history, pins, and extensibility in one plugin.

---

### vs. nvim-surround

**nvim-surround** is the standard surround plugin for Neovim. It provides `ds`, `cs`, `ys`, and visual `S` with good defaults and broad delimiter support.

| Aspect | nvim-surround | SmartMotion |
|--------|---------------|-------------|
| Delete surround (`ds`) | ✓ (acts on nearest) | ✓ (label for any pair, `ds((` for the nearest) |
| Change surround (`cs`) | ✓ (acts on nearest) | ✓ (label for any pair, `cs(]` for the nearest) |
| Add surround (`ys`, `yss`) | ✓ | ✓ |
| Visual surround (`S`) | ✓ | ✓ |
| Delimiters on new lines (`yS`, `cS`, `gS`) | ✓ | Only with `V` and `S` |
| Insert mode (`<C-g>s`) | ✓ | |
| Label-based target picking | | ✓ |
| Target expansion | | ✓ |
| Visual feedback during prompts | ✓ | ✓ |
| Pair detection fallback | | ✓ (pattern when treesitter fails) |
| Composes with motion labels | | ✓ (`ysaw` shows word labels) |
| Composes with textobjects | | ✓ (`ysaf` shows function labels) |
| Function call surround (`dsf`/`csf`) | ✓ | ✓ |
| HTML/tag support (`dst`/`cst`) | ✓ | ✓ |
| Quote alias (`dsq`/`csq`) | ✓ | ✓ |
| Part of a motion system | | ✓ (shared pipeline, history, flow state) |
| Custom surround definitions | ✓ (functions, callbacks) | Via custom textobjects |
| Maturity / edge cases | ✓ (years of fixes) | Newer |

**Where nvim-surround wins**: Extensive custom surround definitions (you can define surround functions that produce arbitrary output) and maturity. nvim-surround has years of edge-case fixes and a large user base. If you need surround functions that call Lua callbacks for arbitrary output, nvim-surround has deeper support for that use case.

**Where SmartMotion wins**:

- **Label-based target picking.** With nvim-surround, `ds(` deletes the nearest `()` pair to your cursor. With SmartMotion, `ds(` labels every `()` pair on screen and you pick which one, even if it's not the one surrounding your cursor. The same applies to `cs`. For the pair your cursor is in, `ds((` and `cs(]` work without a label.
- **Target expansion.** After picking a target you can grow it to the next one (`+`), to another label (`v`) or to the syntax around it (`;`), or pick more targets that each get their own pair (`*`). This lets you wrap phrases and expressions without selecting them in visual mode first.
- **Visual feedback.** SmartMotion highlights selected delimiters during `cs` and highlights the target region during `ys`, so you can see what you're about to change or wrap. nvim-surround highlights these too.
- **Pipeline composability.** `ys` composes with SmartMotion's full motion and textobject systems: `ysaw` shows labeled words, `ysaf` shows labeled functions. Custom collectors, filters, and visualizers work with surround operations too.
- **Pattern-based fallback.** SmartMotion's pair detection works even when treesitter can't parse the buffer (common while actively editing broken syntax).
- **Tag and function call support.** SmartMotion matches nvim-surround on `dst`/`cst` (HTML/XML tags), `dsf`/`csf` (function calls) and `dsq`/`csq` (any quote type).
- **Live multi-cursor tag rename.** nvim-surround's `cst` uses a command-line prompt to read the new tag name, then replaces both tags. SmartMotion's `cst` deletes the tag name from both opening and closing tags, enters insert mode in the opening tag, and mirrors your keystrokes to the closing tag in real-time. You see both tags update as you type. `csf` similarly uses in-place insert mode instead of a prompt.

---

### vs. mini.surround

**mini.surround** is part of the excellent mini.nvim ecosystem. It provides surround add/delete/change/find/highlight with a consistent interface and minimal configuration.

| Aspect | mini.surround | SmartMotion |
|--------|---------------|-------------|
| Delete surround | ✓ (acts on nearest) | ✓ (labels all pairs, you pick) |
| Change surround | ✓ (acts on nearest) | ✓ (labels all pairs, you pick) |
| Add surround | ✓ | ✓ |
| Visual surround | ✓ | ✓ |
| Find surround | ✓ | |
| Highlight surround | ✓ | |
| Label-based target picking | | ✓ |
| Target expansion | | ✓ |
| Visual feedback during prompts | | ✓ |
| Composes with motion labels | | ✓ |
| Part of a motion system | | ✓ |
| Function call surround | ✓ (`f`) | ✓ (`dsf`/`csf`) |
| HTML/tag support (`dst`/`cst`) | ✓ | ✓ |
| Quote alias | ✓ (`q`) | ✓ (`dsq`/`csq`) |
| Next/previous pair | ✓ (`n`/`l` suffix) | By label |
| Custom surround specs | ✓ (input/output patterns) | Via custom textobjects |
| mini.nvim ecosystem | ✓ | |

**Where mini.surround wins**: If you're invested in the mini.nvim ecosystem, mini.surround fits naturally alongside mini.ai, mini.pairs, mini.jump, etc. It has find-surround and highlight-surround features that SmartMotion doesn't replicate. Custom surround specifications via input/output patterns are flexible. It's lightweight and well-tested.

**Where SmartMotion wins**:

- **Label-based target picking.** mini.surround acts on the pair around the cursor, or on the next or previous one with a suffix. SmartMotion labels all matching pairs and lets you pick any one, regardless of cursor proximity.
- **Target expansion.** After picking a target you can grow it to the next one (`+`), to another label (`v`) or to the syntax around it (`;`), or pick more targets that each get their own pair (`*`). This lets you wrap phrases and expressions without selecting them in visual mode first.
- **Visual feedback.** SmartMotion highlights delimiters and target regions during surround prompts. mini.surround has a separate command for this (`sh`).
- **Pipeline composability.** Surround operations in SmartMotion use the same pipeline as all other motions. Custom collectors, filters, visualizers, and the full textobject system are available to surround operations.
- **Live multi-cursor tag rename.** `cst` deletes the tag name from both opening and closing tags, enters insert mode, and mirrors keystrokes to the closing tag in real-time. `csf` uses in-place insert mode for function name changes. No command-line prompts.

---

## What You Consolidate

With all presets enabled, SmartMotion can replace several plugins at once:

```
Before                                          After
──────                                          ─────
flash.nvim (motions + search)                   smart-motion.nvim
harpoon (file pins + quick navigation)            with one opts table
nvim-treesitter-textobjects (af/if/ac/ic)
mini.ai (around/inside text objects)
nvim-surround (ds/cs/ys + tags/functions/quotes)
```

One plugin, one config, and everything composes with everything else. Your pin system knows about your motion history. Your surround operations compose with your motions and textobjects. Your operators compose with motions you haven't even thought of yet.

This isn't about replacing good plugins for the sake of it. It's about the compound benefits you get when these features share an architecture. A motion recorded in history carries its full context: you can replay it, pin it, or act on it remotely. A text object uses the same labeling system as your search motions. An operator infers its pipeline from any composable motion, including ones you build yourself.

---

## The Philosophy

### 1. Everything is a Pipeline

A motion isn't a function. It's a data flow through composable stages. Each stage is independent. Swap the visualizer without touching the collector, add a modifier without changing the filter. **Separation of concerns, applied to motions.**

### 2. No Magic

The built-in `w` motion doesn't use special internal APIs. It's registered the same way you'd register a custom motion. **What SmartMotion uses internally, you can use too.**

### 3. Vim-Native Feel

SmartMotion doesn't fight Vim:

- Operator-pending mode works (`>w`, `gUj`, `=af`, `gqaf`)
- Text objects work in visual and operator-pending mode
- Repeat with `.` works
- Visual mode works
- Jumplist, marks, registers: all respected

If it feels like Vim, it's because SmartMotion respects Vim's model.

---

## When NOT to Choose SmartMotion

Be honest about what you need:

- **If you just need basic jumping:** hop or leap are simpler, proven, and have less surface area
- **If you never customize anything:** any motion plugin will work, and simpler ones have less to learn
- **If you want minimal footprint:** mini.jump is lighter and fits the mini.nvim ecosystem
- **If you're already happy:** flash is excellent and switching has a cost. Don't fix what isn't broken.

SmartMotion shines when you want **power and extensibility**: composable operators, treesitter text objects, flow state, motion history, and the ability to build custom motions. If you don't need that, simpler options exist, and that's fine.

---

## Ready to Try It?

→ **[Quick Start](Quick-Start.md)**: Get running in 60 seconds

→ **[Migration Guide](Migration.md)**: Switching from flash, leap, hop, or mini.jump

→ **[Presets Guide](Presets.md)**: See all 175+ built-in keybindings

→ **[Build Your Own](Building-Custom-Motions.md)**: Create your first custom motion
