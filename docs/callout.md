[nanoui-controls](../README.md) › [Docs](README.md)

# callout

An icon and text that wraps, in a box tinted in the icon's color, in the flow of a page. The kit's `alert` with its title optional, the text in the theme's text color, and the icon, tint and padding the caller's to set.

```zig
_ = controls.callout(c, "That folder doesn't exist.", .{ .status = .warning });
if (controls.callout(c, "The disk is full.", .{ .status = .danger, .closable = true })) dismissed = true;
```

- `status` sets the icon and tint (neutral: the accent and an info icon); `color` and `icon` go over them, and `icon_color` colors the icon alone, for one that says what the tint doesn't. `title` is above the text, wrapping as it does, at the text's size or `title_size` in points.
- `closable` adds a ✕ at its end, named `close_text` to a screen reader and reached by Tab; `callout` returns true when it is clicked. Closed from the keys, it leaves the keyboard on the stop for Tab before it, so the next Tab goes on to what followed it.
- `calloutOpen` leaves it open after its text for a button ("Retry"), and returns a `CalloutOpen`: its `end()` draws the close button after what the caller drew, with `closable`, and returns true when it was clicked, as `callout` does, the keyboard going back the same way. The kit's buttons aren't reached by Tab in nanoui yet, so a kit button there is for the pointer.
- A screen reader hears its title and text as one. `announce` says them when it appears or changes, once; by default a danger or a warning callout is said, and others aren't. What the controls say in one frame is joined, so two callouts, or a callout and a toast, raised by one event are both heard (see [the keyboard](keyboard.md)).
- `card` is its box's [`Surface`](surface.md), over its own look: tinted in the status's color, the theme's radius, 12 points of padding across and 8 down, 10 after the icon, and as wide as its parent (`.auto` for as wide as its text). Its `fill` and `border` go over the tint, which `tint_opacity` and `border_opacity` set.
- `plain` for the icon and text without the box, `icon_align`, `text_color`, `size` or `text_size`, `icon_size` and `scale`, which its ✕ follows too.
