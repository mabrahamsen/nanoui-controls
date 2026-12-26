[nanoui-controls](../README.md) › [Docs](README.md)

# editableText

Text edited where it stands: a name or a title that turns into a field when clicked, or when Space or Enter is pressed once Tab reaches it, and back into text when the edit ends. The caller keeps the text and a `ui.TextBuffer` for the field. The control follows keyboard focus using the field ID that nanoui records on that buffer.

```zig
name_field: ui.TextBuffer = .{},

if (controls.editableText(c, device.name, &s.name_field, .{ .label = "Name", .size = .lg, .weight = .semibold })) |name| s.rename(name);
```

`editableText` returns the new text, trimmed, once: in the frame an edit ends with a change, in the frame's memory. The caller changes its own text; until it does, the old text shows, so a text it refuses or ignores shows again by itself.

- **At rest** it is the text, cut short with "…" where its room ends, in a box with a field's room around it. Under the pointer the box is lit and outlined, with a hand and `edit_text` ("Rename") in a tooltip. Tab reaches it, and its ring shows as [the keyboard's ring](keyboard.md) says; with `setFocusRingShows(.keyboard)` a click doesn't move the keyboard to it first.
- **Editing:** a click, Space or Enter puts a field in its place, in a frame outlined in the accent: the field's text exactly where the text was, so nothing moves, all of it selected and the keyboard in it.
- **Ending an edit:** Return keeps the new text, and the keyboard goes back to the text, where Enter edits it again. Escape puts the text back and returns nothing, and the keyboard goes back to the text. Leaving the field keeps the new text as Return does: Tab, which takes the keyboard on, or a click elsewhere, on any box, a button that leaves the keyboard where it was among them (the keyboard then stays on the text). The same text, or only spaces around it, returns nothing.
- **An empty text** goes back, and a line under it says so (`empty_text`, "Can't be empty: kept “{}”.", `{}` the text kept) until the next edit. With `allow_empty` the caller gets "", and once it takes it the `placeholder` shows, muted.
- **`error_text`** is why the caller refused the last text: under it in the theme's danger color, in a shade that reads on the background, while it isn't being edited, and said once to a screen reader as it appears. The caller clears it. A new edit can start in the frame the error appears, even with the pointer over the text.
- **`pending`:** while the caller's change is out, the text sent shows in the old one's place with `pending_text` ("Saving…") beside it, muted, and it can't be edited, until the caller answers by changing its text, or refusing with `error_text`, and clears `pending`. The keyboard stays on it meanwhile. A `pending` this control didn't send shows the caller's text.
- **`disabled`:** drawn as its text, dimmed as the controls dim, not reached by Tab. An edit underway when it is disabled, or when `pending` comes, puts the text back. Enabling the text while the pointer is down does not start an edit on release.
- `spelling` underlines misspelled words while the text is edited and tells a screen reader of them, as [`inputBox`](input_box.md)'s does (checked on macOS): for prose, not for paths or code.
- `size` or `text_size`, `weight` and `mono` style the text, at rest and in the field alike. `width` is a `ui.Length`: `.fill`, the default, takes the parent's width, or in a row the room the rest leaves; `.auto` is as wide as its text, and grows with it while it is edited; a width in points is multiplied by `scale`.

## What a screen reader hears

At rest, a button named `label` with the text as its value, or without a label, named by the text; `edit_text` is its hint. While pending, text named the same way, with `pending_text` as its hint; disabled, text that is unavailable. While editing, a text field named `label`.

## State

What it keeps between frames (whether an edit is underway, whether the field had the keyboard, an empty text that went back, the change it sent) is kept under its box's place among the boxes beside it, so two side by side keep their own. Where the boxes before it come and go, give it a key of its own with `ui.key` just before it, as [the keyboard's page](keyboard.md#the-keyboard-kept-as-boxes-come-and-go) says.
