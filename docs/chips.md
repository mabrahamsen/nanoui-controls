[nanoui-controls](../README.md) › [Docs](README.md)

# Chips

Values typed as chips, `chipInput`, and an option shown as a chip, `chip`.

## chipInput

The caller's values as chips, each with a × to remove it, then a field to type the next one into; the caller keeps the values and the field's `ui.TextBuffer`, and applies what the call returns.

```zig
const r = controls.chipInput(c, times, &field, .{ .label = "Times", .placeholder = "9:00", .invalid = bad });
for (r.added) |v| try addTime(v);
if (r.removed) |i| removeTime(i);
```

- A separator (`separators`, "," by default) or Enter ends a chip, and pasting text with separators makes several; one an input method is still composing waits until it is committed. Backspace in the empty field removes the last; a Backspace that comes with other typing in the same frame is the field's, and keeps the chips. `added` are the chips made this frame, trimmed and never empty; `removed` the index of one closed; `focused` whether the field has the keyboard.
- The chips wrap where the width ends, as nanoui lays out the frame, so a chip and its × are the same box on any line. The field takes what is left of the last line, and starts a new line when less than `field_width` is left. A chip is never wider than the field: a longer one ends in "…", keeping its ×, shows whole in a tooltip and is said whole.
- `invalid`, one flag a chip kept by the caller, draws a chip that doesn't read in the danger color, said with `invalid_text`. `inherited` values come first, muted and without a ×, `inherited_note` saying what they are. Their labels take a shade of the color that reads at 4.5:1 on its tint.
- Tab reaches each ×, named with `remove_text` ("Remove {}"), and Space or Enter removes its chip, the field taking the keyboard. The × takes a click anywhere from the gap before it to the chip's end, the chip's height, so it is as easy to hit as a button.
- `label` is what a screen reader calls the field, the same before the first chip and after; without it, nanoui names the field by the placeholder shown, which changes with the first chip. In a form's row with no chips yet, the row's label names the field and `label` goes in its hint, as an `inputBox`'s does; once a chip's × comes first in the row, the row's label is heard on its own before the chips, and the field keeps `label`.
- `placeholder` and `add_placeholder`, `width`, `size` or `text_size`, `mono`, `disabled` (the chips without a × or a field) and `scale`.

## chip

An option shown as a chip that is on or off: on, it is outlined and tinted in the accent with a ✓; off, it is plain. A row of them can be a `flow`'s cells.

```zig
if (controls.chip(c, "Mine only", &mine, .{})) refilter();
```

- A click, or Space or Enter once Tab reaches it, turns it; it returns true when it did.
- A screen reader hears a checkbox, with `on_text` or `off_text`.
- `swatch` puts a color dot before the label; `size` or `text_size`, `disabled` and `scale`. A chip enabled while the pointer is down needs a fresh click to switch.
