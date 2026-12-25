[nanoui-controls](../README.md) › [Docs](README.md)

# form

Rows with a label beside a control or a value, the labels in one column, so what follows them lines up row under row. A form suits a settings pane or an inspector of many rows.

```zig
var f = controls.form(c, .{ .row_lines = true });
f.heading("Snapshots", .{ .description = "How often, and how many to keep." });
{
    const r = f.row("Keep latest", .{ .hint = "Snapshots to keep, newest first." });
    _ = ui.slider(c, &keep, .{ .max = 30 });
    r.end();
}
f.property("Hostname", host, .{ .mono = true });
f.end();
```

- `row` puts its label in the column and leaves the row open for a control. A `hint` sits under the control, muted, or an `err` in its place in the theme's danger color, and `required` marks the label with "*". `info` adds an ⓘ after the label that says more in a tooltip; `disabled` dims the label and hint beside a control the caller disables (a [`toggle`](checkbox.md) with `disabled` too); `label_top` puts the label at the top, beside a control taller than a line. An empty label leaves just the control column, for a checkbox with its own title or buttons under the controls. A hint or error appearing or going away leaves the keyboard where it was in the rows below.
- A row's label names its control to a screen reader, whole even when it is cut short, beside it or stacked above it, with the ⓘ's text as its hint. A required row's name says so ("Name, required"; `required_text`), as the "*" isn't said. A control with a name of its own keeps it, the label read before it; but a text field, which nanoui names by its placeholder, takes the row's label whatever its name, and its own name (the placeholder, or an `inputBox`'s `label`) goes first in its hint, unless it is the label's: under "Name", a field whose placeholder is "Office" is heard as "Name", then "Office" and the ⓘ's text. The label isn't heard twice. In a [`chipInput`](chips.md), the field takes the label and error even when the chips' × buttons come first.
- A row's `err` is heard with its control, first in its hint, before the ⓘ's text, whether the label names the control or the control names itself. When an error appears or changes on the control that has the keyboard, it is said once.
- A required mark and an error use a shade of the danger color that reads on the form.
- `property` shows a label and a value that wraps within the room left, the label beside its first line; a screen reader hears them as one ("Hostname, studio.local"). With `selectable`, the value can be selected and copied; with `wrap = false`, it keeps to a line, ends in "…" and shows whole in a tooltip. `propertyOpt` takes a `?[]const u8` and draws nothing for null or an empty value: no row, no line above it, and no room for its label in the column. `propertyOpen` leaves the row open after the value for the caller's pills or words ("TUNNELED"), which follow it; the value takes the room they leave, wrapping in it or cut short before them, and `end` closes the row. What is drawn there isn't read, as it could be a button's: `after_text` gives its words, which a screen reader hears after the value ("~/Library/LaunchAgents, 3 property lists").
- `heading` titles the rows after it, with a muted `description` under the title if wanted, and a `status` (danger for what can't be undone) that colors its title and its card. With `grouped`, each heading's rows are in a card of their own under it, in the theme's surface, as a settings window groups them; `card`, a `Surface`, gives the cards the app's look, its `border` over a danger heading's tint, and the headings and notes keep in line with the labels by its `px`. `row_lines` draws a line between rows.
- `foldingHeading` folds the rows after it and opens them again, eased, on a click or Enter or Space; the caller keeps whether it is open and draws its rows while it returns true. A screen reader hears it as a button that says whether it is expanded (`expanded_text`, `collapsed_text`). Two with the same title fold apart.
- `link` is a row that leads somewhere, such as another pane: its label, its value and a chevron at its end, clicked as a whole or with Enter or Space; it returns true when it is. A value cut short shows whole in a tooltip, and a row appearing above it doesn't take its keyboard. It is known by its label: links that share one, such as two "Manage…" rows, each take a `key`. Disabling a link cancels a press on it, even if enabled again before release.
- `note` puts muted text under the rows before it, under their card when grouped.
- `control_align = .end` puts controls, values and hints at the rows' ends, as a settings window's cards have them.
- The column is as wide as the widest label, up to `max_label_width`, and labels longer than that are cut short; `label_width` sets it instead, so forms side by side line up. `label_align = .end` puts the labels by their controls (both alignments are a `FormAlign`). `label_style = .caption` draws the labels as captions, small, semibold and muted, for a pane of facts labeled in capitals. `label_mono` draws the labels in the monospaced font, plain or as captions, as `caption`'s `mono`.
- Every row is at least a control's height at its `size` on the type scale, so selects, inputs and toggles keep one rhythm; `min_row_height` sets that height in points instead, and 0 lets each row be as tall as what it holds, for a pane of facts with no controls to keep in rhythm. A label sits on the middle of its value's line, and of its row beside a control. `gap` is the room after the labels and `row_gap` between rows.
- `scale` multiplies the form's lengths for apps that zoom their layout with `c.setZoom`: its rows, column, gaps and cards, and its icons, which nanoui draws at the size they are given while it zooms text: a link's chevron, a label's ⓘ and the room kept for it, and a folding heading's chevron.
- With `stack_below`, a form narrower than that puts its labels above what they name, for a narrow pane; `stacked` says it did.
