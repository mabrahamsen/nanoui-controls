[nanoui-controls](../README.md) › [Docs](README.md)

# inputBox

nanoui's text field in a frame of its own, as a search box or a password field has it. The caller keeps the text and does what the buttons ask.

```zig
const r = controls.inputBox(c, &search, .{ .icon = "magnifyingglass", .placeholder = "Search" });
if (r.cleared) search.set("");

_ = controls.inputBox(c, &password, .{ .icon = "lock", .label = "Password", .shown = &show, .paste = true });
```

- While the field has the keyboard, the frame and the icon take the accent (`color`) and it glows (`glow`: null is 0.22 in the app's shape, 0 none). Each box glows for its own field.
- `shown` makes it a secret, its text dots until the eye shows it; a screen reader isn't told a hidden secret's text.
- `clearable` (null: while there is text, unless it is a secret) adds a clear button, and `paste` a Paste button; `cleared` and `pasted` say they were pressed. A click on a button gives the field the keyboard back, so typing goes on; Tab reaches each.
- A screen reader hears the field by its `label`, or its placeholder; each button by its words (`show_text`, `hide_text`, `clear_text`, `paste_text`).
- `card` is the frame's `Surface` (the theme's surface, border and radius, as wide as its parent; in a row, the room the rest leaves); a width in points is multiplied by `scale`. `mono`, `size` or `text_size`, and `disabled`, which shows its text (a hidden secret's as dots) without the field or the buttons.
