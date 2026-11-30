[nanoui-controls](../README.md) › [Docs](README.md)

# Surface

The look of a box a control draws itself in, which `panel`, `notice` and `stat` take as their `card`: `fill`, `border`, `border_width`, `radius`, `px`, `py`, `gap`, `width`, `height` and a `glow`. A field left null takes the control's own, so an app keeps its look as a preset and passes it in; `a.over(b)` lays one look over another, field by field.

```zig
const card: controls.Surface = .{ .radius = 12, .px = 16 };
const p = controls.panel(c, .{ .title = "RETENTION", .card = (controls.Surface{ .glow = .{} }).over(card) });
```
