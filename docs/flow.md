[nanoui-controls](../README.md) › [Docs](README.md)

# flow

Cells of one width, as many to a row as fit its parent, wrapping onto more rows instead of running off, as nanoui's rows would. It takes its parent's width as the last frame laid it out, as the legend does, so it wraps anew when the window is resized.

```zig
var f = controls.flow(c, 180, .{ .gap = 16 });
for (readings) |r| {
    const cell = f.cell();
    controls.stat(c, r.label, r.value, .{});
    cell.end();
}
f.end();
```

- `breakRow` starts the next cell on a new row; `per_row` and `rows` say how it laid them out.
- A cell is the same box whatever row it falls in, so a button or field in it keeps the keyboard, and its animations, as the flow wraps it onto another row.
- `fill` stretches the cells to share each row's width, the cell width the narrowest they get, for cards that span their pane; a last row of fewer cells keeps their width.
- `f.stat(label, value, opts)` puts a stat in the next cell. With `.size = .xs, .card = null` it is a compact reading, so a row of them ("FILES 312 · SIZE 4.2 GB · TIME 0:42") wraps as the window narrows.
