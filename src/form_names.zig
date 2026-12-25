//! How a form's row names its control to a screen reader: by the row's
//! label, with its ⓘ's text and its error in the control's hint, and the
//! error said once as it appears. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const parts = @import("parts.zig");

/// A control described from `from` on can have buttons before its field.
/// Put the field's description first for the row to name. Tab and the
/// screen reader still follow the boxes in the order they were drawn.
pub fn fieldFirst(c: *ui.Context, from: usize) void {
    const items = core.described(c)[from..];
    for (items, 0..) |it, i| {
        if (it.hidden or it.role != .text_field) continue;
        if (i > 0) std.mem.rotate(ui.A11yItem, items[0 .. i + 1], i);
        return;
    }
}

/// Gives the first control after the label in box `label_box`, whose text
/// is `text`, the label's description ("Notify, required", and the ⓘ's
/// text as its hint) when it has no name of its own, and leaves the label
/// out, so it isn't read twice. nanoui would name it from the label only
/// while the label is just before it on its line, and without the hint.
/// A text field takes the label whatever its name, as nanoui names one by
/// its placeholder: that name, or an `inputBox`'s `label`, goes first in
/// its hint, unless it is the label's ("Office", under "Name"). The row's
/// `err` goes first in the control's hint, whether it names itself or
/// not, and is said once as it appears or changes while the control has
/// the keyboard.
pub fn nameControl(c: *ui.Context, label_box: u32, text: []const u8, err: []const u8) void {
    const items = core.described(c);
    const from = for (items, 0..) |it, i| {
        if (it.node_index == label_box) break i;
    } else return;
    const label = &items[from];
    const names = !label.hidden and label.label.len > 0;
    for (items[from + 1 ..]) |*it| {
        if (it.hidden) continue;
        switch (it.role) {
            .static_text, .group, .list, .row, .image, .popover => continue,
            else => {},
        }
        const field = it.role == .text_field;
        // A ✓ is a checkbox's state, not its name.
        const turned = it.role == .checkbox or it.role == .switch_toggle;
        const own = if (it.label.len > 0 or field or turned) it.label else ui.access.textOf(c, c.alloc(), it.node_index) catch return;
        if (names and (own.len == 0 or field)) {
            const kept = if (std.ascii.eqlIgnoreCase(own, text)) "" else own;
            it.hint = parts.both(c, kept, if (it.hint.len > 0) it.hint else label.hint);
            it.label = label.label;
            label.hidden = true;
        }
        it.hint = parts.both(c, err, it.hint);
        sayError(c, err, c.focusedId() == it.id);
        return;
    }
}

/// Says a row's `err` once, as it appears or changes, if its control
/// `focused`: one not being typed in is told by its hint when it is
/// reached. Called each frame in the row, so an error gone and back is
/// said again.
fn sayError(c: *ui.Context, err: []const u8, focused: bool) void {
    const Said = struct { hash: u64 = 0 };
    const h = if (err.len > 0) std.hash.Wyhash.hash(0, err) else 0;
    if (c.state(Said, "form-error").hash == h) return;
    // Said in the next frame if it doesn't fit after what else is said.
    if (h != 0 and focused and !parts.say(c, err)) return;
    c.state(Said, "form-error").hash = h;
}

test {
    _ = @import("form_names_tests.zig");
}
