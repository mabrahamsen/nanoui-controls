[nanoui-controls](../README.md) › [Docs](README.md)

# commandPalette

⌘K, a few letters and Enter, to go to anything or do anything an app offers by name. It opens over the window, which dims behind it, with the keyboard in its query; what is typed finds the items loosely, the likeliest first.

The caller keeps the palette (`CommandPalette`) and builds its items only while it is shown. The palette returns the index in `items` of the item chosen, in the frame it is chosen, and closes; the caller pairs each item with what it does by that index, keeping its own array beside the items. There are no callbacks, and no type over the app's actions.

```zig
palette: controls.CommandPalette = .{},

const modal = s.palette.modal(c);
defer modal.end();
const items: []const controls.CommandPaletteItem = if (s.palette.isShown()) s.paletteItems(c) else &.{};
if (controls.commandPalette(c, &s.palette, items, .{ .placeholder = "Go to or do…" })) |i| s.run(i);
```

Start `modal(c)` at the beginning of the view, before any controls, and defer its `end()` until the whole view has been drawn. While the palette is open, this keeps a screen reader in the palette and lets it press enabled options. A press meant for the previous view cannot activate a control behind the palette. Without the scope, a control drawn first can already have acted on the press, and one drawn later can still appear in the screen reader's tree.

Call `commandPalette` once a frame, open or closed, in the same place in the layout. It reads its key (`shortcut`) while closed. It can come before or after other controls, and keeps one place among them so they keep their identities as it opens and closes. Call it before the app reads its own shortcuts so the palette gets its keys first.

## The palette

`CommandPalette` has `open` and `query`, the text typed (a `ui.TextBuffer`, freed with `deinit`), then fields of its own.

- `show()` opens it empty, with the keyboard in the query; `close()` closes it; `toggle()` does one or the other.
- `isShown()` is true while it is drawn, open or fading out: build the items only then.
- As it closes, the keyboard goes back where it was before it opened, if that is still there.

## Items

A `CommandPaletteItem` is:

- `title`, and `detail`, a muted line after it, cut short first when the row is narrow. The detail and group use a shade that reads both on the panel and on the highlighted row.
- `group`, the heading it is listed under while nothing is typed; with a query, its row names it at its end.
- `icon`, a nanoui icon name.
- `key`, a `ui.Shortcut` that does the same, shown as keycaps written as the platform writes keys: "⌘R" on a Mac, "Ctrl+R" elsewhere, ⌘ written as Ctrl as nanoui reads it there. The palette shows the key; the app still handles it.
- `keywords`, other words that find it, not shown ("sign in log on").
- `disabled`: listed and dimmed, but the keys pass it and a click doesn't choose it.
- `id`, what it does: its target and its operation, a number the same each frame it does the same. The highlight follows the item by it as the items are built again, so Enter runs the command that was lit, wherever it moved; a command that comes to mean something else ("Turn on" become "Turn off") takes another id, and the highlight leaves it. Two items with one id are a panic in a debug build. Without an id an item is known by its group, title and detail, and items alike by their order: enough for a menu that doesn't change, but a live list reordered under two items alike, or a detail that counts, moves the highlight to another command.

```zig
const id = (@as(u64, device.id) << 1) | @intFromBool(!device.on);
try list.append(c.alloc(), .{ .title = if (device.on) "Turn off" else "Turn on", .detail = device.name, .group = "Devices", .id = id });
```

## Finding

Each word typed must match somewhere in an item: loosely in its title ("lgn" finds "login": its letters in order, not necessarily together), or whole in its keywords, its group or its detail, ranked in that order. Case is set aside, in Latin, Greek and Cyrillic, and so are a Latin letter's marks ("kjokken" finds "Kjøkken"), written in one character with the letter (é) or after it (e and U+0301, as some keyboards and pasted text give it); a letter found is lit with its marks. A title's match scores higher where its letters run together and start words, and lower the later it starts; the best come first, items alike in the caller's order. The letters a title matched are drawn semibold in the accent, in a shade that reads on the panel.

Spaces alone are nothing typed. With nothing typed, the items are listed in the caller's order under their groups' headings, each group together where its first item is.

At most `max_results` (100) are listed, even if the last group only partly fits. The rest are counted under the list in `more_text` ("{} more"). With `max_results` set to zero only the count of matches is shown, and Enter chooses nothing. `empty_text` ("Nothing matches") shows when a query finds nothing.

## Keys

- **Up** and **Down** move the highlight, passing disabled items, round from one end to the other; **Page Up** and **Page Down** move it by `max_rows` less one. **⌃N** and **⌃P** move it as the Mac's text system sends them.
- **Enter** chooses the highlighted item. Return that opens the palette, for instance by submitting a field, leaves it open without choosing. With the palette already open, letters and Return in one frame choose from what those letters find. Where the highlighted item goes, is disabled or takes another `id` in the frame Enter comes, Enter chooses nothing, and the next Enter chooses the item the highlight moved to, once it shows.
- **Escape** closes it.
- **Tab** and **Shift-Tab** stay in the query, and the keyboard is kept in it while the palette is open, so nothing behind the dimming takes keys.
- While an input method composes, Return, Escape, Up and Down are its own.
- The highlight follows its item while the list changes under it, and goes to the next where its item goes; a new query starts at the top. The list scrolls it into view as the palette opens (on the first item that can be chosen, however far down), as the query changes, as the keys move it, and as its row moves in the list or the list's height changes, so Return chooses what is shown; the wheel can still scroll away from it.
- `shortcut` opens and closes it: ⌘K, which nanoui reads as Ctrl+K off the Mac. Null leaves the opening to the app, with `show`.

## The pointer

Moving over a row highlights it, and a click chooses it. A click outside, on the dimming, closes it. The wheel over the palette or the dimming doesn't scroll what is behind. A press on what can't be chosen (a heading, the panel, a disabled row) leaves the keyboard in the query.

## The look

- `card` is the panel's [`Surface`](surface.md): the theme's popover fill and border, corners a little rounder than the theme's, a shadow, 560 points wide, and narrower in a narrow window. A width in points is multiplied by `scale`.
- `size` sets the text: the title's, on the type scale at that size, the query's a point larger, the detail's and the groups' smaller; the rows' height follows it.
- `scale` multiplies its lengths (the panel, rows, padding, icons) for an app that zooms its layout along with `c.setZoom`, which zooms the text; the text isn't multiplied by it again.
- `max_rows` (8): the rows shown before the list scrolls; fewer when the window is short.
- The footer shows the keys as nanoui's keycaps, with `move_text`, `choose_text` and `close_text`; all three empty leave it out.
- It fades and scales in and out; with Reduce Motion it appears and goes at once. It is drawn over popovers, and under toasts and tooltips.

## A screen reader

hears the query as a field named by `label` (or the placeholder), which controls the list: the list is a list box named `results_text`, and the highlighted row its active option. Each row is an option, named by its title, its detail as its value, with its place and the count ("3 of 12"), selected while highlighted and unavailable while disabled. The groups' headings are headings. `empty_text` is said when a query finds nothing. The footer's keys are left out.
