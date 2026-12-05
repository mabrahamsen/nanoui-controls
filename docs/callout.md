[nanoui-controls](../README.md) › [Docs](README.md)

# callout

An icon and text that wraps, in a box tinted in the icon's color, in the flow of a page. The kit's `alert` with its title optional, the text in the theme's text color, and the icon, tint and padding the caller's to set.

```zig
controls.callout(c, "That folder doesn't exist.", .{ .status = .warning });
if (controls.callout(c, "The disk is full.", .{ .status = .danger, .closable = true })) dismissed = true;
```

- `status` sets the icon and tint (neutral: the accent and an info icon); `color` and `icon` go over them, and `icon_color` colors the icon alone, for one that says what the tint doesn't. `title` is above the text, wrapping as it does, at the text's size or `title_size` in points.
- `closable` adds a ✕ at its end, named `close_text` to a screen reader and reached by Tab; `callout` returns true when it is clicked.
- `calloutOpen` leaves it open after its text for a button ("Retry"); the caller ends it. `closable` is `callout`'s. `calloutOpen` draws no ✕, as what follows its text is the caller's: it draws its own if it wants one.
- A screen reader hears its title and text as one. `announce` says them when it appears or changes, once; by default a danger or a warning callout is said, and others aren't.
- `card` is its box's [`Surface`](surface.md), over its own look: tinted in the status's color, the theme's radius, 12 points of padding across and 8 down, 10 after the icon, and as wide as its parent (`.auto` for as wide as its text). Its `fill` and `border` go over the tint, which `tint_opacity` and `border_opacity` set.
- `plain` for the icon and text without the box, `icon_align`, `text_color`, `size` or `text_size`, `icon_size` and `scale`.
