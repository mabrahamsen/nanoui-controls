[nanoui-controls](../README.md) › [Docs](README.md)

# splitter

A handle between two panes side by side that resizes one of them: the one before it (`pane = .start`, the default), or the one after it (`.end`). The caller keeps the width and draws the panes; the handle is as tall as its parent.

```zig
const row = ui.div(c).row().sizeFull();
const side = ui.div(c).w(width).hFull();
sidebar(c);
side.end();
_ = controls.splitter(c, &width, .{ .min = 160, .max = 400, .label = "Sidebar width" });
content(c);
row.end();
```

- Dragging it moves the width within `min` and `max`, with the resize cursor; it returns true when the width changed.
- It takes the keyboard on a click or Tab: Left and Right move it by `step`, or with Shift by `big_step`, and Home and End to the ends; the keys it moves by are its own. A double click puts it back at `default`, if given.
- `stacked` is for panes above and below each other: the handle runs across, the width is the pane's height, and Up and Down move it.
- `disabled` dims it: it doesn't move, take the keyboard, or say it can.
- A screen reader hears a splitter called `label`, with the width as its value, and steps it.
- `grab_width` is where the pointer can grab it, and `center_line` draws a line down its middle; `scale` is for apps that zoom their layout, its lines too. `pane` is a `SplitterPane`.
