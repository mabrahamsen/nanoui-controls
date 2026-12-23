# AGENTS.md

nanoui-controls is a Zig library of controls for [nanoui](https://github.com/justrach/nanoui) apps, built on nanoui's core (`nanoui.ui`). [README.md](README.md) says what it offers and how apps use it, and [docs/](docs/README.md) has a page for each control; [CONTRIBUTING.md](CONTRIBUTING.md) has the workflow and the conventions for writing a control.

## Commands

Requires Zig 0.17.1 or later.

```sh
zig fmt build.zig build.zig.zon src examples tests   # format
zig build test                                       # run the tests; must pass before every commit
zig build test-snapshots                             # compare drawings with tests/snapshots
zig build test-snapshots -Dupdate-snapshots          # write them anew, when a look changes on purpose
zig build docs                                       # build the API reference into zig-out/docs
zig build gallery                                    # run the gallery of the controls
```

## Layout

- `src/controls.zig`: the module root, which re-exports each control.
- `src/<control>.zig`: one file per control (`grid.zig`, `pager.zig`, `sidebar.zig`, `splitter.zig`, `form.zig`, `swatches.zig`, `flow.zig`, `trend.zig`, `line.zig`, `bars.zig`, `bar_list.zig`, `breakdown.zig`, `donut.zig`, `meter.zig`, `gauge.zig`, `stat.zig`, `legend.zig`, `pill.zig`, `caption.zig`, `panel.zig`, `callout.zig`, `notice.zig`, `segmented.zig`, `card_choice.zig`, `tab_strip.zig`, `toasts.zig`, `chips.zig`, `checkbox.zig` (`checkbox` and `toggle`), `icon_tile.zig`, `header.zig`, `input_box.zig`, `editable_text.zig`, `command_palette.zig`), with its tests at the bottom or in `src/<control>_tests.zig` and `src/<control>_*_tests.zig`; the grid's parts are in `src/grid_*.zig` (its options in `grid_options.zig`, its columns sized by hand in `grid_widths.zig`), the sidebar's keys, counts and what it keeps between frames in `src/sidebar_keys.zig`, `src/sidebar_count.zig` and `src/sidebar_state.zig`, the form's sections and how a row names its control in `src/form_sections.zig` and `src/form_names.zig`, and what the command palette lists, matching a query loosely, and how its keys choose an item in `src/command_palette_match.zig` and `src/command_palette_keys.zig`, `focus.zig` takes the keyboard for the grid, the sidebar and the swatches and says when every control's ring shows, `custom.zig` exports it, `design.zig` names the design's values (the type scale, motion, elevation, layers, washes), `core.zig` holds every reach past nanoui's public calls, `theme.zig` holds the theme's colors as the controls name them (`tokens`, `statusColor`) and the controls' own `Size` and `Status`, `tooltip.zig` (the controls' tooltips, and `hint`), `loading.zig` (`spinner`, `progress`, `placeholder`) and `labels.zig` (a tag, key caps) are the controls' own, in their own look, all but the labels public, `measure.zig` and the surface's drawing for an app's own controls, `shape.zig` holds the app's shape that the controls' own corners and glows take, the boxed controls draw in a `Surface` (`surface.zig`) and with `parts.zig` (a status's color and icon, a shade of it that reads as text, a dot, saying once, text cut short or centered) and `buttons.zig` (`button` and `iconButton`, public, reached by Tab and named), `choices.zig` keeps one choice of a few for `segmented` and `tabStrip` (`Choice`, the keys, a click), `format.zig` writes figures as people read them, `letters.zig` compares letters with case and marks aside (the palette's query, a name typed in the sidebar), and the charts share `chart.zig` (`BarPart`, ramps, arcs, value lines, a box's last size, inspecting with the pointer and the keys) and `ticks.zig` (a scale's lines at round values, labelled).
- `docs/`: the guide, a page for each control or family (`choices.md`, `chips.md`, `charts.md`) and for what they share (`theme.md`, `keyboard.md`, `shape.md`, `surface.md`, `format.md`, `custom.md`), listed in `docs/README.md`.
- `tests/snapshots.zig`, `tests/snapshots/*.png`, `tests/fonts`: the snapshot tests, their drawings and the fonts they draw with.
- `tests/guide.zig`: the README's and the guide's examples, compiled and checked against their pages by `zig build test`.
- `tests/source.zig`: what the library's own source is held to, read from `src/` by `zig build test`: only `core.zig` writes to nanoui's input.
- `tests/consumer/`: an app of its own that uses only the published module and its own nanoui, made with an option of its own and handed to the library (`cd tests/consumer && zig build test`).
- `examples/gallery/`: the gallery, Gallery, an app with every control in views by family picked from a sidebar (`overview.zig`; `grid.zig`, `groups.zig`; `charts.zig`; `form.zig`, `choices.zig`, `text.zig`; `status.zig`, `feedback.zig`; `sidebar.zig`, `layout.zig`; `theme_view.zig`), each a page as `page.zig` lays it out, a command palette that goes to them (`palette.zig`), what a theme sets, from a look and by hand (`look.zig`), the menu a right-click opens (`menu.zig`), a stepper for a number (`stepper.zig`), and its icon (`icon.png`, `icon.ico`), which `tools/gallery-icon.swift` draws.
- `build.zig.zon`: the version and the pinned nanoui release.
- `.github/workflows/ci.yml`: formatting, tests, docs and the gallery on macOS, Linux and Windows.
- `.github/workflows/release.yml` and `tools/release-notes.sh`: a pushed `vX.Y.Z` tag creates the GitHub release (see CONTRIBUTING.md).

## Rules

- Follow the control conventions in CONTRIBUTING.md: a call in a frame, state kept by the caller, colors from `theme.tokens(c)` and the other design values from `design.zig`, `nanoui.ui` only (nothing from `nanoui.kit`), and what goes past it through `core.zig`, tests with `ui.Tester` in the same file.
- Match the surrounding code's style: doc comments say what a thing is or does, in plain sentences.
- A new or changed control updates its page in `docs/` and `CHANGELOG.md`; a new one also gets a row in the README's table and a line in `docs/README.md`.
- A change to how a control looks updates its snapshots (`-Dupdate-snapshots`); look at the new PNGs before committing them.
- Branches are named `dev/<issue-number>-<description>`, and commits reference the issue.
