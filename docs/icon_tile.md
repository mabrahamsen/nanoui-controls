[nanoui-controls](../README.md) › [Docs](README.md)

# iconTile

An SF Symbol in a rounded square tinted in its color, for a device, an app or a kind of thing, and the lead of a `header`.

```zig
controls.iconTile(c, "sun.max", .{ .status = .warning, .lit = on, .label = "Light, on" });
```

- `status` or `color` tints it; `lit = false` draws it in the surface's colors with a muted icon, or `icon_color`, for something off.
- `size` (its side, 32), `radius` (28% of the side), `icon_size` (45%), `tint_opacity` and `border_opacity` (how opaque the tint and the border are), `glow` and `glow_blur`, and `scale`.
- A screen reader hears an image named `label`; without one it is a decoration and left out.
- `iconTileOpen` leaves it open for an icon the app draws, at the `icon_size` and in the `icon_color` it gives; `end` it.
