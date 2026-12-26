[nanoui-controls](../README.md) › [Docs](README.md)

# inputBox

An input box draws a frame around a single-line field for a search, a password or other text. The caller keeps a `ui.TextBuffer` and gets the field's `ui.TextFieldResult` in `r.field`. The clear button empties the buffer, and the caller reads the clipboard when Paste is pressed.

```zig
const r = controls.inputBox(c, &search, .{ .icon = "magnifyingglass", .placeholder = "Search" });
if (r.field.changed) filter(search.text());

_ = controls.inputBox(c, &password, .{ .icon = "lock", .label = "Password", .shown = &show, .paste = true });
```

- While the field has the keyboard, the frame and the icon take the accent (`color`) and it glows (`glow`: null is 0.22 in the app's shape, 0 none). Each box glows for its own field.
- `shown` makes it a secret, its text dots until the eye shows it; a screen reader isn't told a hidden secret's text. While it is hidden no input method composes in it, and one that was composing as it is hidden with a click leaves its draft out.
- `clearable` (null: while there is text, unless it is a secret) adds a clear button, and `paste` a Paste button; `cleared` and `pasted` say they were pressed. The clear button empties the buffer itself and reports `field.caret` at zero. When it removes text, `field.changed` is true in that frame, so a filter runs on a clear too. Use `cleared` for a caller that does more (wipes a secret, closes a search). A caller that empties the buffer on `cleared` too, as it had to before, empties an empty one. A click on a button gives the field the keyboard back, so typing goes on; Tab reaches each.
- A screen reader hears the field by its `label`, or its placeholder; each button by its words (`show_text`, `hide_text`, `clear_text`, `paste_text`).
- `card` is the frame's `Surface` (the theme's surface, border and radius, as wide as its parent; in a row, the room the rest leaves); a width in points is multiplied by `scale`, as its icon and its buttons are. `spelling` underlines misspelled words while the field has the keyboard and tells a screen reader of them, as nanoui's text field does (checked on macOS): for prose, not for names, paths or code; a secret is never checked, shown or not. `mono`, `size` or `text_size`, and `disabled`, which shows its text (a hidden secret's as dots) without the field or the buttons.
