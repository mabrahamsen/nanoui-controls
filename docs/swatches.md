[nanoui-controls](../README.md) › [Docs](README.md)

# swatches

A row of round colors (`Swatch`, a color and its name) to pick one from. The caller keeps the one chosen as an index, and it is ringed.

```zig
if (controls.swatches(c, &colors, &chosen, .{})) apply(colors[chosen.?].color);
```

- A click chooses one, and so do Left, Right (or Up and Down, as a radio group's keys), Home and End once the row has the keyboard, which it takes as the grid does: from a click, from Tab, or from `c.focusNext`. While it has the keyboard, the ring is the accent, or the app's `focus_ring` when it sets one.
- Each is named in a tooltip, under the pointer and at the keys, and to a screen reader, as a radio button, the chosen one selected, with the row's `label` ("Accent color") said after it. The swatch at the keys, the chosen one or with none the first, is heard as Tab arrives and as the keys move. Where boxes before the row come and go, give it a key with `ui.key` just before it, so it keeps the keyboard (see [the keyboard](keyboard.md)).
- `disabled` dims them: no clicks or keys, and said as disabled. Swatches with no colors don't take Tab. A press on a disabled swatch cannot choose a color on release, even if enabled by then.
- The row is as wide as its colors and runs past a narrower parent. `wrap` makes it as wide as its parent instead, the swatches wrapping onto as many rows as they need, `gap` apart across and down. Left and Right still go through them in order, and Up and Down move a row, staying where no swatch is above or below, as `cardChoice`'s do.
- `size` is a `Size`, in step with the controls' heights; `border` and `selected_border` color the edges.
