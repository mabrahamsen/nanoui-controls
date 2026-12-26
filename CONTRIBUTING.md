# Contributing

## Workflow

1. Open an issue for the change.
2. Branch from `main` as `dev/<issue-number>-<description>`, e.g. `dev/1-initial-import`.
3. Run `zig fmt` and `zig build test` before committing.
4. Open a pull request that references the issue (`Closes #1`). CI must pass on macOS, Linux and Windows.
5. Pull requests are squash-merged: the pull request's title and description become the commit on `main`, and the branch is deleted.

## Writing a control

Controls are built on nanoui's core (`nanoui.ui`), and follow these conventions:

- **One file per control** in `src/`, re-exported from `src/controls.zig`: the function under the control's name (`grid`), and its types prefixed with it (`GridColumn`, `GridOptions`).
- **A call in a frame:** the control draws itself each frame and returns what happened, such as a click or a changed sort. It sets `c.changed` when the user changes something.
- **The caller keeps the state:** the control takes a pointer to it, such as a sort or a selection, and doesn't own data.
- **What a control keeps between frames** (where the keyboard was, a drag) is nanoui's `c.state`, and the pointer it gives lasts only until the next lookup: any `c.state`, a tooltip or an announcement can move nanoui's store. A control that builds between reading and writing its state copies it, and writes it back looked up again (`core.stateIn`, by a key in its own box) before it ends, as the open controls do in `end()`.
- **Styled from the theme** through `theme.tokens(c)` (`src/theme.zig`), the window's colors named for what they paint, never fixed colors, so it fits light, dark and each app's palette. Its other design values come from `src/design.zig`: its text and heights from the type scale (`design.text(size)`, `design.height(size)`), how long it moves (`design.motion`), how high it stands (`design.raised`, `design.toast`…), its layer (`design.layer`) and how strongly it lays a color on (`design.wash`). A value only it uses, and only once, stays in it.
- **The keyboard as nanoui has it:** a box that is a button lets `c.interact` click it with Enter and Space (`focusable`). A control that takes its own keys passes `.text = true`, or takes the keyboard with `focus.take`; it calls `focus.keysOf` with the keys it takes, so they are its own when nanoui offers them first as shortcuts, and leaves the rest for the app. A box that is a button interacts through `focus.button`, which leaves the keyboard where it was after a click when the app asks for it. Its ring is `focus.ring` at `focus.ringWidth`, which follow the app's `c.focus_ring`, drawn when `focus.showRing` says: when the keyboard or a screen reader gave it the keyboard, as nanoui rings a box, or only while the keyboard is in use (`setFocusRingShows`).
- **Imports.** Use `const ui = @import("ui.zig");` in a control. It exposes the layout, drawing, input and accessibility calls the controls share. Use `editor.zig` for a bare field, `design.motion` for animations and `grid_view.zig` for virtual rows. Only these four files (`ui.zig`, `editor.zig`, `motion.zig` and `grid_view.zig`) import nanoui directly. The source test checks this, leaving `*_tests.zig` free to put the controls beside nanoui's widgets.
- **nanoui's core only:** `nanoui.ui`, nothing from `nanoui.kit`, and nothing from the app. A size and a status are the controls' own (`theme.Size`, `theme.Status`). A control draws its own buttons, tooltips, spinners, progress bars, tags and key caps (`buttons.zig`, `tooltip.zig`, `loading.zig`, `labels.zig`), in their own look, from `design.zig` and the theme, which the snapshot tests hold. Whatever it needs from nanoui past its public calls (the boxes being built, their last rectangles and a box's children, what a screen reader is told and what is to be announced, where the keyboard is and was and whether it is in use, a key or typing taken, an input method's text and whether it is composing, the hand, Reduce Motion, a key ended, a command taken out of the typing, measuring text, an icon's width, nanoui's tooltip) goes through `src/core.zig`, the only file that reads or writes nanoui's `Context` past its calls, each reach tested in `core_tests.zig`. A control reads `c.input` as it is, and changes it only there (`core.takeKey`, `core.takeChars`), which `tests/source.zig` holds. Typing is read with `c.input.opsFor(field)`, by the field it is for. The fields nanoui documents for a view to set (`c.changed`, `c.cursor`, `c.wants_moves`, `c.wants_wheel`) it sets itself.
- **Tested next to its code** with `ui.Tester`, in `src/<control>_tests.zig` when the tests would make the file long. Files stay under 600 lines.
- **Drawn in a snapshot test** (`tests/snapshots.zig`), in light and dark, so a change to how it looks shows up in review.
- **Documented:** doc comments on every public declaration, a page in `docs/` (or a section in its family's page) saying how it is used, its options, its keys and what a screen reader hears, listed in `docs/README.md`, and a row in the README's table of controls.
- **Examples that compile:** each example in the README and in `docs/` is also in `tests/guide.zig`, between `// guide: <page> <n>` and `// end`, in a namespace that declares what it names; `zig build test` compiles them and fails when a page's example has a line that isn't in its region. A new or changed example changes there too.
- **Words that read:** a control's words read on what they are drawn on at 4.5 to 1, at rest, under the pointer and pressed, in light and dark (`src/contrast_tests.zig` holds the buttons, the pills and tags, and the chosen segments and counts to it); a color filled with words on it takes `parts.readableFill`. What shows a control where no words do, such as a checkbox's edge or a switch's knob, stands out at 3 to 1 (`parts.shadeOn`).

### Open controls and boxes

- **The `*Open` name:** a control is named `*Open` only where a call of the same name without it draws the whole control (`pill` and `pillOpen`, `tabStrip` and `tabStripOpen`). One that is always open (`grid`, `form`, `panel`, `header`, `cardChoice`) takes the plain name.
- **What it returns:** an open control returns its `ui.Div` when it has nothing to hand back, and a struct of its own when it does (`CaptionLine.trailing`, `IconTileOpen.icon_size`). Its `end` takes a pointer when it works on what was drawn in it or returns what happened (`TabStripOpen`, `CardChoice`).
- **`card`:** a control whose box is always drawn takes `card: Surface`. One drawn bare unless asked takes `?Surface = null` (the grid); one drawn in a box unless switched off takes `?Surface = .{}` (stat).

### Naming

- **nanoui's names where it has one:** `count`, `row_height`, `gap` and `scroll_to` as `ui.list` has them, a control's `scroll_to` counted in its own unit (`ui.list`'s in points, the grid's in rows), `scroll_x` as `ui.Style`, `secondary_clicked` as `ui.Interaction`, `size` as a `theme.Size` on the type scale, `min` and `max` as `ui.slider`, `label` for what a screen reader calls a control and `value_text` for what it says it shows (as the web's `aria-valuetext`), `width` and `height` as a `ui.Length` where a box takes one, and `start`, `center` and `end` for where things sit.
- **What happened this frame in the past tense:** `clicked`, `opened`, `sorted`, `drag_started`.
- **Null switches a feature off:** an option the caller keeps (`sort`, `selected`, `widths`) is a pointer or a slice that is null when the feature isn't wanted, so a plain control needs only what it can't do without.
- **Say what it is:** a look is `*_style` (`title_style`), a limit `max_*` (`max_rows`), a line `*_line` or `*_lines` (`header_line`, `row_lines`); a method that answers a question reads as one (`isShown`).
- **Fields callers read come first** in a control's struct; its own follow, under a comment saying so.

## Snapshot tests

`zig build test-snapshots` draws the controls with nanoui's own text and CPU renderer, in the DejaVu fonts in `tests/fonts`, and compares the drawings with the PNGs in `tests/snapshots`. A drawing that differs is written to `zig-out/snapshots`, and CI keeps those as an artifact of the run.

When a control is meant to look different, write the snapshots anew and commit them with the change, so the review shows the new drawings:

```sh
zig build test-snapshots -Dupdate-snapshots
```

## Releasing

1. In a pull request, set `.version` in `build.zig.zon`. While it is 0.x, bump the minor version for a change to the API and the patch version for a fix.
2. In the same pull request, rename the changelog's "Unreleased" section to the version, and update the version in the README's installation command.
3. After it is merged, tag `main` and push the tag:

   ```sh
   git tag -a vX.Y.Z -m "nanoui-controls X.Y.Z" && git push origin vX.Y.Z
   ```

The release workflow then checks that the tag is the version in `build.zig.zon` and is on `main`, runs the tests, and creates the GitHub release with the version's changelog section as its notes. A tag with a hyphen (`v0.2.0-rc.1`) makes a prerelease, with notes from its own section or else from `0.2.0`'s. Check the notes before tagging with `tools/release-notes.sh vX.Y.Z`.

## Upgrading nanoui

The library pins the latest nanoui release. Upgrade it with:

```sh
commit=$(git ls-remote https://github.com/justrach/nanoui "refs/tags/vX.Y.Z^{}" | cut -f1)
zig fetch --save=nanoui "git+https://github.com/justrach/nanoui?ref=vX.Y.Z#$commit"
(cd tests/consumer && zig fetch --save=nanoui "git+https://github.com/justrach/nanoui?ref=vX.Y.Z#$commit")
```

Name the tag's commit: given only `?ref=` of an annotated tag, `zig fetch` can pin nanoui's `main` instead. The commit after `#` in `build.zig.zon` must be the tag's.

`tests/consumer` is an app that uses the library as apps do, with only its published module and a nanoui of its own made with an option of its own; it pins the same release. Update the README's requirements and say so in the changelog: apps must move to the same nanoui release.
