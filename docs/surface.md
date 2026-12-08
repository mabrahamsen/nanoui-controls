[nanoui-controls](../README.md) › [Docs](README.md)

# Surface

The look of a box a control draws itself in, which every control that draws one takes as its `card`: `fill`, `border`, `border_width`, `radius`, `px`, `py`, `gap`, `width`, `height` and a `glow`. A field left null takes the control's own, so an app keeps its look as a preset and passes it in; `a.over(b)` lays one look over another, field by field.

```zig
const card: controls.Surface = .{ .radius = 12, .px = 16 };
const p = controls.panel(c, .{ .title = "RETENTION", .card = (controls.Surface{ .glow = .{} }).over(card) });
```

The controls that take a `card`, each over its own look:

- [`panel`](panel.md) and [`notice`](notice.md), the box they are.
- [`callout`](callout.md), its tinted box; `fill` and `border` go over the status's tint.
- [`stat`](charts.md#stat), its tile; `null` leaves the tile out.
- [`inputBox`](input_box.md), its frame.
- [`commandPalette`](command_palette.md), its panel.
- [`cardChoice`](choices.md#cardchoice), each of its cards.
- [`form`](form.md), the card of each section when it is `grouped`.
- [`grid`](grid.md), a box around the whole grid; `null`, the default, draws none.
