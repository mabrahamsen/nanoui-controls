[nanoui-controls](../README.md) › [Docs](README.md)

# flow

Cells of one width, as many to a row as fit its parent, wrapping onto more rows instead of running off, as nanoui's rows would. nanoui breaks the rows as it lays out the frame, at the width the flow has in it, so the cells wrap right in the first frame and in the frame a window is resized, a splitter dragged or a pane folded.

```zig
var f = controls.flow(c, 180, .{ .gap = 16 });
for (readings) |r| {
    const cell = f.cell();
    controls.stat(c, r.label, r.value, .{});
    cell.end();
}
f.end();
```

- `breakRow` starts the next cell on a new row; `per_row` and `rows` say how the last frame laid them out, as they are on screen.
- A cell is the same box whatever row it falls in, so a button or field in it keeps the keyboard, and its animations, as the flow wraps it onto another row.
- `fill` stretches the cells to share each row's width, the cell width the narrowest they get, for cards that span their pane; a last row of fewer cells keeps their width. They stretch from the width the last frame laid out, so in the flow's first frame they keep the cell width.
- `f.stat(label, value, opts)` puts a stat in the next cell. With `.size = .xs, .card = null` it is a compact reading, so a row of them ("FILES 312 · SIZE 4.2 GB · TIME 0:42") wraps as the window narrows.
