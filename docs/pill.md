[nanoui-controls](../README.md) › [Docs](README.md)

# pill

A short label in a box tinted in its color: a status in a capsule, or a badge in a box at least as wide as it is tall. A lead, a tooltip, a height, and the tint's strength are the caller's to set.

```zig
controls.pill(c, "LIVE", .{ .status = .success, .lead = .{ .dot = .{} } });
controls.pill(c, "P", .{ .shape = .box, .tooltip = "Performance cores" });
```

- `status` takes the theme's status colors, neutral the accent; `color` goes over it. A status's color is the tint's, the border's and the lead's, and the label takes a shade of it that reads at 4.5:1 on the tint (lighter or darker as the theme is), where the light theme's green, say, reads faint as text; a `color` of the caller's is the label's as it is. Notices' titles, panels' captions, form headings and gauges' figures in a status's color take such a shade too.
- `max_width` cuts a long label short with "…", whole in a tooltip and to a screen reader.
- `lead` is a dot that glows (`dim` draws it faint, the off beat of a blink; `glow` sets its glow, 0 a plain dot, null 0.8 in the app's shape) or an icon. `shape` is `.capsule` or `.box`.
- `size` (`.xs`) sets the label a point under the type scale's text, and its padding, gap and corners follow it; `text_size`, `px`, `py`, `gap`, `radius` and `height` set them one by one. `pillLengths(opts)` gives them. `pillWidth(c, label, opts)` is how wide a pill lays out, in points, before it is drawn, measured as the drawing measures it: for a row of them that wraps, or shows as many as fit.
- `mono` writes the label in the monospaced font, so figures line up from pill to pill; `weight`, and `tint_opacity` and `border_opacity`, how opaque the tint and the border are.
- `pillOpen` leaves it open after its label, for a button in it; the caller ends it.
- A screen reader hears its label, or `value_text` in its place for a symbol or an abbreviation, and its `tooltip` after it. It takes no keyboard.
