[nanoui-controls](../README.md) › [Docs](README.md)

# caption

A small heading in muted capitals, semibold, heard as a heading so a screen reader can move from section to section. A panel's title is one.

```zig
controls.caption(c, "MEMORY", .{ .aside = "16 GB" });

const h = controls.captionOpen(c, "LIGHTS", .{});
controls.pill(c, "3 ON", .{});
h.trailing();
ui.text(c, "80%", .{});
h.end();
```

- `aside` is a muted note after it, heard after it; cut short where the line is too narrow for both, whole in a tooltip. `icon` is an SF Symbol before it, in its color.
- `captionOpen` leaves its line open for what goes right after it, then, after `trailing()`, at the line's end.
- `cut` cuts it short with an ellipsis where the room its line leaves ends, so what follows keeps its room: a path before buttons.
- `size` (`.xs`) or `text_size`, `color` (the muted text by default), `mono`, and `heading = false` for one that only labels a value beside it.
- `heading_level` is its level as a heading, 1 to 6: 2 by default, a section's, the level a screen reader assumes; 3 for a caption over part of a section, as a panel's title inside one. With `header`'s title at 1, a pane's headings make an outline a screen reader can move through.
