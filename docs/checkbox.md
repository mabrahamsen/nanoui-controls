[nanoui-controls](../README.md) › [Docs](README.md)

# checkbox and toggle

Something on or off, its title after it: `checkbox`, a box with a ✓, and `toggle`, a switch, for what takes effect as it is turned. The caller keeps the value, and applies it when the call returns true.

```zig
if (controls.checkbox(c, "Back up hidden files", &s.hidden, .{})) s.save();
_ = controls.toggle(c, "Wi-Fi", &s.wifi, .{
    .disabled = !s.has_radio,
    .tooltip = if (s.has_radio) "" else "This computer has no radio",
});
```

- A click on the box or its title, or Space or Enter once Tab reaches it, turns it. Its ring goes round the box, and shows as [`setFocusRingShows`](keyboard.md) says.
- `disabled` dims it as it stands: it takes no activation of any kind, and Tab passes it by. Its `tooltip` still shows under the pointer, so it can say why. Enabling it while the pointer is down leaves its value alone on release.
- `tooltip` shows once the pointer rests on it, or the keyboard is on it, and a screen reader hears it as its hint.
- A screen reader hears a checkbox or a switch, on or off, by its `label`, or else its title. In a [form](form.md)'s row it needs neither: the row's label names it, and the row's error goes in its hint. Anywhere else, one without a title needs a `label`.
- `size` sets the title on the type scale, or `text_size` in points; the box follows the title, and the whole is as tall as a control of that size. `scale` multiplies its lengths.
- The box and the switch are in the theme's accent when on, shaded where its ✓ or knob wouldn't read on it. Their edge, on or off, and the knob stand out at 3:1 from what is behind them. Their corners follow the [shape](shape.md); the knob stays round.
- With Reduce Motion it turns at once.

## Some on, some off

A checkbox over others takes `mixed` while some of them are on: it shows a dash, whatever its value is, and is heard with `mixed_text` ("mixed"). Turned, it goes on, and the caller turns the others:

```zig
var all = on == folders.len;
if (controls.checkbox(c, "Every folder", &all, .{ .mixed = on > 0 and !all })) {
    for (folders) |*f| f.on = all;
}
```
