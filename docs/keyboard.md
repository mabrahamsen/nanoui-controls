[nanoui-controls](../README.md) › [Docs](README.md)

# The keyboard's ring

A control that has the keyboard draws a ring, in the app's `c.focus_ring` if it sets one, else in the accent. By default the ring shows when the keyboard or a screen reader gave a control the keyboard, as nanoui rings a focusable box (`c.focus_indicated`): Tab, an arrow or a screen reader's press shows it, and a click takes the keyboard without one until the next key. Moving the pointer leaves it. An app can show it only while the keyboard is in use, as on a Mac, by calling this once, where it sets `focus_ring`:

```zig
controls.setFocusRingShows(.keyboard);
```

Then a key shows the ring and the pointer hides it, as nanoui's `c.keyboard_modality` says, and the ring nanoui draws round the controls' own boxes comes off with it. A click on a control that is a button (the stat button, a bar list's row, the form's link rows and folding headings) acts and leaves the keyboard where it was, such as in a text field being typed in; Tab still reaches it. A control with keys of its own (the grid, the sidebar, the swatches, the pager, the charts, the splitter) still takes the keyboard on a click, so its keys work at once, and rings once a key is used. A click on an `editableText` starts its edit, the keyboard in its field. The grid rings the row at its keys inside its edge, as the sidebar does: the selected row, or with none, the first row in view, which Down selects.

## Disabled controls

A press on a disabled button, option or row leaves the keyboard where it was. The pointer can still find a tooltip. A click needs the control enabled from press through release. Disabling the control while the pointer is down cancels that press, even if the control is enabled again before release.

## Tooltips at the keyboard

What the pointer finds by resting, the keyboard finds by staying: half a second after the ring comes to a button, its `tooltip` shows, or a `hint` on it, and so does the name of the swatch at the keys and of the row at the keys in a sidebar narrowed to its icons. It shows only while the ring does, so with `setFocusRingShows(.keyboard)` the pointer's next move puts it away. Escape puts it away too, and still reaches the dialog around it; a press from the keys does as well; and it comes again when the keyboard comes back. Only one tooltip shows at a time, and the pointer's comes first. The "Rename" of an `editableText` is the pointer's alone, as its text reads as it is.

## The entry at the keys, to a screen reader

The grid, the sidebar, the swatches, `segmented`, `tabStrip` and `cardChoice` are one stop for Tab, and move among their rows or options with the arrows. A grid with sortable columns has one more, its header, before its rows: Left and Right move among the sortable titles, and Space or Enter sorts by the one at the keys. Where the keyboard is, a screen reader finds the entry at the keys: as Tab arrives, it hears that row, title, swatch, segment, tab or card, its name, that it is selected or chosen, and in the grid and the sidebar its place among the rows ("3 of 1,204"); as the keys move, it hears the next. The order a screen reader walks doesn't change. A screen reader's press on the entry at the keys acts on it, as a click does.

## The keyboard kept as boxes come and go

nanoui knows a box by its place among the boxes beside it, unless it is keyed. A box that appears or goes before a control (a notice over a sidebar, a search field over a grid) would move it to another place, and the keyboard, the entry at its keys and what was typed would be lost. The sidebar is keyed by its `id`. Give the grid, the swatches, `segmented`, `tabStrip` and `cardChoice` a key of their own where the boxes before them change, with `ui.key` just before them, and before `c.focusNext` if it gives them the keyboard:

```zig
ui.key(c, "files");
var g = controls.grid(c, &columns, .{ .count = files.len, .selected = &selected });
```

`c.focusNext` just before a control gives it the keyboard, keyed or not.

nanoui drops the keyboard when the box that has it goes. A callout closed from the keys, with Enter or Space on its ✕, leaves the keyboard on the stop for Tab before it, so the next Tab goes on to what followed it; with none before it, Tab starts at the top, at what followed it. A toast closed from the keys, by its ✕ or its action, gives the keyboard to the next toast's button, or the one before it, and with none left, back to where it was before Tab reached the toasts, if that is still there. A command palette, however it closes, gives the keyboard back where it was before it opened, if that is still there. A close by the pointer leaves the keyboard as the click left it.

## What a screen reader is told

nanoui speaks one announcement after a frame. The controls' announcements in a frame (a danger callout's, a toast's, a form's error, the grid's loading) are joined in the order they were made ("Backup failed. The repository is locked. Disk almost full."), within nanoui's 256 bytes: the first is cut at a character's edge if it is longer, and one that doesn't fit after others asks for another frame, even in an idle window, and is said then. An app's message is joined with them when it says it with `custom.announce(c, text)`, called once, when the message comes: false when it didn't fit, to be called again in the next frame, which it asks for. `ui.access.announce` isn't joined: after the controls' in a frame it replaces them, as nanoui keeps the last, and before them it is replaced by theirs.
