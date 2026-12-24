[nanoui-controls](../README.md) › [Docs](README.md)

# Gallery

[`examples/gallery`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/main.zig) is a window, Gallery, that shows every control of the library's in an app, by family, as the docs have them. Its `sidebar` (itself the library's) picks a view: Overview, then a group for each family, then Theme. Each view starts the same way, a title and a line on what it shows, then its controls in sections ([`page.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/page.zig)).

- **Overview** ([`overview.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/overview.zig)) is a card for each family: what it is for, a small live preview, the controls it covers, and a button for each of its views.

**Data**

- **Grid** is a grid of ten thousand files ([`grid.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/grid.zig)). Sort by a column's title, move, resize and fit columns, fit them all or reset them, show two more columns and scroll them sideways past the names, draw lines between rows and columns, read cut-off names in tooltips, search, narrow the window to hide columns, switch on stripes, show only the five largest files, select one or several files and open them with the mouse or the keyboard, right-click them for a menu to open, select or delete them, drag them out of the window, type a name to jump to it, page through them with a pager, and have rows arrive a page at a time as they scroll into view.
- **Grouped** is pull requests in groups that fold ([`groups.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/groups.zig)), their headings tagged with how many fail or drawn the gallery's own way, as cards or rows of two lines, reloading with sketched rows and loading more.

**Charts**

- **Monitor** is a system monitor whose readings change four times a second ([`charts.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/charts.zig)): stats with their trends at the top, the CPU's load as a trend with a line at half, a meter, and bars up and down for how it changed; network traffic as a line chart, its scale in ticks that rise with it, to point at or step through with the keys; memory as a donut and a breakdown with a legend that runs on to new lines; disk use as a list of bars by folder to click; the fan as a glowing level; and the heat ramp as a strip. Pause it, switch the ramp, the glow and the fade, and set the meter's segments.
- **Every chart** is each chart once, with fixed figures, in a section of its own; **Histories** and **Parts**, under it, are the charts of histories and of parts of a whole ([`charts.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/charts.zig)).

**Input**

- **Form** is a settings pane ([`form.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/form.zig)) in cards, its controls at the rows' ends: a text field, swatches, steppers, segmented choices and toggles in rows under headings with descriptions, with hints, an ⓘ, an error when the name is empty, rows dimmed while backups are off, a note, an "Advanced" section that folds, properties to read, copy, or read whole in a tooltip, a row that leads somewhere, and a danger zone. Narrow the window and its labels go above their controls; switch off the cards, the lines between rows, and the controls at the ends, or put the labels by their controls.
- **Choices** is a backup's runs to filter ([`choices.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/choices.zig)): a search box, a segmented range whose counts follow it, chips on and off and a tab strip with counts that alerts and loads, over a list of runs they filter; a tab strip on its own, a segmented control with icons and a disabled option, checkboxes for the folders to back up under one that is partly on, switches, one of them disabled with its reason, card choices for how long to keep snapshots, and swatches that color a pill.
- **Text** is typing and renaming in place ([`text.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/text.zig)): a search box that narrows a list (its ✕ clears it), a password the eye shows, with Paste, and a disabled address; the server's name renamed in place (the server takes a moment, and refuses a name with a "/"), and a note that may be empty; and times of day typed as chips (type "9:00," or paste several; one that isn't a time shows in red).

**Status**

- **Status** is a backup service at a glance ([`status.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/status.zig)): a header, readings written by `format`, pills of each kind, callouts to close and bring back, panels side by side and one that folds, icon tiles for its machines, and a notice while its server is stopped or connecting.
- **Feedback** is what the controls say while something happens ([`feedback.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/feedback.zig)): buttons that raise toasts (one with Undo, which the Edit menu undoes and redoes too, one that fails and stays, one pressed twice that shows once), a footer they keep clear of, spinners at three sizes, an upload whose progress isn't known and then is, placeholder rows while snapshots load, and tooltips, with a `hint` on why a button can't be used now.

**Navigation and layout**

- **Sidebar** is the sidebar's own options in a form, which the gallery's sidebar takes as they change ([`sidebar.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/sidebar.zig)): size, tint, background, gap, scale, icons only, counts loading, choosing on Enter and fixed branches. A right-click on a row of it opens a menu; drag the splitter beside it and it narrows to its icons.
- **Layout** ([`layout.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/layout.zig)) is a splitter across and one up and down in a small editor's window, a flow of devices that wraps as the window narrows (its cells' width and whether they stretch to set), one `Surface` given to an app's own box, a panel and a stat so they change together, and a pager over pages of invoices.

**Theme**

- **Theme** ([`theme_view.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/theme_view.zig), [`look.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/look.zig)) is what a theme can set, set live: a look to start from (Standard, Square, Instrument, Paper, High contrast), then light or dark, the corners, the glows, the capsule ends, the shadows, the accent and the contrast, one at a time, over a preview of each family, with a count of an app's own drawn with `controls.custom` beside a built-in one. Every view takes it. The look at the sidebar's foot picks one from any view, and ⌘⇧L steps to the next. Each is set as an app sets its theme: `controls.setShape`, and the window theme's colors and shadow color.

⌘K (Ctrl+K off the Mac) opens a command palette ([`palette.zig`](https://github.com/mabrahamsen/nanoui-controls/blob/main/examples/gallery/palette.zig)) that goes to any view, folds Charts, narrows the sidebar (`⌘\`), loads the counts again or changes the look, by name. The controls ring only while the keyboard is in use. Its icon, four tiles of controls, is drawn by [`tools/gallery-icon.swift`](https://github.com/mabrahamsen/nanoui-controls/blob/main/tools/gallery-icon.swift).

```sh
zig build gallery
```
