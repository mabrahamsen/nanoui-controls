[nanoui-controls](../README.md) › [Docs](README.md)

# panel

A rounded box with a border that groups what is in it, headed by a caption if it has a `title`. It is open for its content, which the caller ends; it isn't an element to a screen reader, so what it holds is reached as it is.

```zig
const p = controls.panel(c, .{ .title = "RETENTION" });
defer p.end();

const adv = controls.panel(c, .{ .title = "ADVANCED", .open = &advanced });
defer adv.end();
if (advanced) drawAdvanced(c);
```

- Its title is heard as a heading at its caption's `heading_level` (`caption = .{ .heading_level = 3 }` for a panel inside a section), folding or not.
- `status`, other than neutral, tints its border and caption, as the form's danger heading does its card.
- With `open`, its head is one button, the caption and a chevron: a click, or Space or Enter once Tab reaches it, folds or opens it, and a screen reader hears its title and `expanded_text` or `collapsed_text`. The caller draws what it holds only while it is open.
- `card` is its `Surface`: the theme's surface, border and radius, 14 points of padding and 10 between, as wide as its parent, unless it says. A width of `.auto` takes its content's, for panels side by side.
