[nanoui-controls](../README.md) › [Docs](README.md)

# header

What a window or a pane is, at its top: an icon tile, a title and a muted subtitle under it. It is left open after them, for pills and buttons at its end, and the caller ends it.

```zig
const h = controls.header(c, .{ .icon = "internaldrive", .title = "Backups", .subtitle = "~/Documents", .subtitle_mono = true });
controls.pill(c, "RUNNING", .{ .status = .success });
h.end();
```

- `icon` (empty leaves the tile out) and `tile`, the tile's options, which take the header's `status` or `color` unless they set their own.
- The title is the type scale's text at `size` (`.md`) and two points, or `text_size`, monospaced with `title_mono`, for an app's or a host's name; the subtitle three points under it, monospaced with `subtitle_mono`, for a path or a host.
- `narrow` draws the tile alone, centered, for a header over a sidebar narrowed to its icons: the title shows in a tooltip and is still heard as a heading.
- A screen reader hears the title as a heading of `heading_level` (1, for a window's or a pane's title), then the subtitle. In a narrow pane both are cut short with an ellipsis, whole in a tooltip, and what is at the end keeps its room.
