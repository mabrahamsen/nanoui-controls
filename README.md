# nanoui-controls

[![CI](https://github.com/mabrahamsen/nanoui-controls/actions/workflows/ci.yml/badge.svg)](https://github.com/mabrahamsen/nanoui-controls/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Controls for [nanoui](https://github.com/justrach/nanoui) apps, built on nanoui's core (`nanoui.ui`). Each is a call in a frame, styled from the app's theme, with what the user changes kept by the caller.

| Control | What it does |
|---|---|
| [`grid`](docs/grid.md) | Rows of cells under a header of column titles, with the columns lined up, sorting by a clicked title and building only the rows in view; a selection that follows its rows by key; in groups that fold, as cards, in a card, and sketched while they load. |
| [`pager`](docs/pager.md) | "‹ 1 … 9 10 11 … 20 ›": numbered pages, for an app that shows a page at a time. |
| [`sidebar`](docs/sidebar.md) | Rows to pick what a window shows, under headings, in groups that fold and in branches nested to any depth, chosen by a key of the app's type, with the keyboard. |
| [`splitter`](docs/splitter.md) | A handle between two panes that resizes one of them, by dragging or with the keys. |
| [`form`](docs/form.md) | Rows with a label beside a control or a value, the labels in one column, for a settings pane or an inspector. |
| [`swatches`](docs/swatches.md) | A row of round colors to pick one from, with the mouse or the keys. |
| [`flow`](docs/flow.md) | Cells of one width, as many to a row as fit, wrapping onto more rows. |
| [`pill`](docs/pill.md) | A short label tinted in a status's color, led by a glowing dot or an icon: "● LIVE", "3 FAILED", a badge. |
| [`caption`](docs/caption.md) | A small heading in muted capitals, with an aside, or a count or a button at the end of its line. |
| [`panel`](docs/panel.md) | A bordered box that groups what is in it, under a caption, tinted by a status, folding if wanted. |
| [`callout`](docs/callout.md) | An icon and text in a box tinted in a status's color: a warning, a finding, a note. |
| [`notice`](docs/notice.md) | What a pane shows in place of its content when it is empty, stopped or waiting. |
| [`segmented`](docs/choices.md#segmented) | One choice out of a few, as one bordered group, chosen with the mouse or the keys. |
| [`cardChoice`](docs/choices.md#cardchoice) | One choice out of several, as cards whose content is the app's, running on to new rows, chosen with the mouse or the keys. |
| [`tabStrip`](docs/choices.md#tabstrip) | Tabs on a rule, each with a count in a badge, a spinner while it loads, or an alert. |
| [`checkbox` and `toggle`](docs/checkbox.md) | Something on or off, with a ✓ or as a switch: disabled with a reason, or partly on over others. |
| [`button`](docs/buttons.md#button), [`hint`](docs/buttons.md#hint), [`spinner`, `progress` and `placeholder`](docs/buttons.md#spinner-progress-and-placeholder) | The controls' own buttons, a hint that explains an action under the pointer, at the keyboard and to a screen reader, and what shows while something is awaited, for an action in an open control or beside the controls. |
| [`toasts`](docs/toasts.md) | Short messages that come and go in a corner, with an action such as "Undo". |
| [`chipInput`](docs/chips.md#chipinput) and [`chip`](docs/chips.md#chip) | A field of chips to type values into, and an option shown as a chip that is on or off. |
| [`iconTile`](docs/icon_tile.md) | A symbol in a rounded square tinted in a status's color, lit or off. |
| [`header`](docs/header.md) | What a window or a pane is: a tile, a title and a subtitle, with pills and buttons at its end; the tile alone, narrowed. |
| [`inputBox`](docs/input_box.md) | A text field in a frame of its own: an icon, a clear button, Paste, and an eye for a secret. |
| [`editableText`](docs/editable_text.md) | A name or a title edited where it stands: a click, Space or Enter turns it into a field, Return keeps the new text and Escape puts it back. |
| [`commandPalette`](docs/command_palette.md) | ⌘K, a few letters and Enter: go to anything or do anything an app offers by name, found loosely as it is typed. |
| [`trend`](docs/charts.md#trend) | A history drawn as bars, scaled to its peak, the older bars fainter: a CPU's load, a temperature. |
| [`line`](docs/charts.md#line) | Histories drawn as lines, filled under as areas if wanted, which the user can point at or step through. |
| [`bars`](docs/charts.md#bars) | A row of slots for any bar chart, each a bar of colored parts, up from zero or down below it, which the user can point at or step through. |
| [`breakdown`](docs/charts.md#breakdown) | A bar across, broken down into colored parts: a total by kind, a whole by source, or a level against a maximum. |
| [`donut`](docs/charts.md#donut) | A ring split into colored parts, with a figure in its middle. |
| [`barList`](docs/charts.md#barlist) | Rows of a label, a bar and a figure, scaled to the largest: the busiest processes, disk use by folder. |
| [`meter`](docs/charts.md#meter) | A row of segments, like LEDs, lit up to a value; without gaps, a strip of colors in steps. |
| [`gauge`](docs/charts.md#gauge) | A ring of ticks lit up to a value, with a figure in its middle: a score, a level. |
| [`stat`](docs/charts.md#stat) | A figure in a tile, with how it changed and a trend of its history. |
| [`legend`](docs/charts.md#legend) | What a chart's colors stand for, running on to new lines where its width ends. |

## Requirements

| | Version |
|---|---|
| Zig | 0.17.1 or later |
| nanoui | 0.16.0 |

The app must pin the same nanoui release as this library, and hand the library its own nanoui module (below), so both share one copy of nanoui. Otherwise nanoui's types don't match and the build fails: with another release, or with the same one made with options of the app's own (`portable`, `webview2`).

## Installation

Add the library to the app's `build.zig.zon`:

```sh
zig fetch --save "git+https://github.com/mabrahamsen/nanoui-controls?ref=v0.23.0"
```

Then import its module next to nanoui's in `build.zig`:

```zig
const nanoui = b.dependency("nanoui", .{ .target = target, .optimize = optimize }).module("nanoui");
const controls = b.dependency("nanoui_controls", .{ .target = target, .optimize = optimize }).module("nanoui_controls");
// The library uses the app's nanoui, whatever options it was made with.
controls.addImport("nanoui", nanoui);

const exe = b.addExecutable(.{
    .name = "app",
    .root_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "nanoui", .module = nanoui },
            .{ .name = "nanoui_controls", .module = controls },
        },
    }),
});
```

## Using a control

```zig
const controls = @import("nanoui_controls");

// Kept by the caller, across frames.
var page: usize = 0;

// In the frame: a header with a pill at its end, and a pager under it.
const h = controls.header(c, .{ .icon = "internaldrive", .title = "Backups", .subtitle = "~/Documents" });
controls.pill(c, "RUNNING", .{ .status = .success });
h.end();
if (controls.pager(c, &page, pages, .{})) loadPage(page);
```

Each control has a page in [docs](docs/README.md): how it is used, its options, its keys and what a screen reader hears.

## What the controls share

- **[The keyboard's ring](docs/keyboard.md):** a control that has the keyboard draws a ring. `controls.setFocusRingShows(.keyboard)` shows it only while the keyboard is in use, as on a Mac.
- **[The app's shape](docs/shape.md):** `controls.setShape(.{ .corner, .glow })` sets how round the corners the controls choose themselves are, and how strongly they glow, for a theme with square corners or no glows.
- **[Surface](docs/surface.md):** the look of a box a control draws itself in, which the boxed controls take as their `card`, kept by the app as a preset.
- **[format](docs/format.md):** figures as people read them: "145.7 MB", "12 min ago", "Mon 9 Nov 14:02".
- **[Controls of your own](docs/custom.md):** `controls.custom` has the parts the controls are built with, so a control of the app's own acts and looks as they do.

## Gallery

[`examples/gallery`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/main.zig) is a window, Gallery, with every control of the library's in an app, by family: data, charts, input, status, navigation and layout, and a Theme view that sets what a theme can, live. [docs/gallery.md](docs/gallery.md) says what each view shows.

```sh
zig build gallery
```

## Building

```sh
zig build                  # build the gallery into zig-out/bin
zig build test             # run the tests
zig build test-snapshots   # compare the controls' drawings with tests/snapshots
zig build docs             # build the API reference into zig-out/docs
zig build gallery          # run the gallery
```

The API reference is built from the doc comments; [docs](docs/README.md) is the guide to each control.

## Versioning

While the library is 0.x, a minor release may change the API and a patch release won't. Each release is tagged `vX.Y.Z`, and [CHANGELOG.md](CHANGELOG.md) says what it changed.

## Contributing

See [CONTRIBUTING.md](https://github.com/mabrahamsen/nanoui-controls/blob/main/CONTRIBUTING.md).

## License

[MIT](LICENSE). The DejaVu fonts in [`tests/fonts`](https://github.com/mabrahamsen/nanoui-controls/tree/main/tests/fonts), which only the snapshot tests use, have [their own license](https://github.com/mabrahamsen/nanoui-controls/blob/main/tests/fonts/LICENSE).
