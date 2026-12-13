//! What the controls take from nanoui beyond its public calls, each behind
//! a function of its own: the only file that reads or writes nanoui's
//! `Context` past what its calls offer. A nanoui release that changes one
//! of these shows here, and the list is what to ask nanoui for: a text
//! field's name, a description given again, where the keyboard was, an
//! icon's width, a field's typing taken. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;

// The boxes being built (`c.nodes`).

/// The index the next box made will have: before a call that makes one
/// (`ui.textField`, `ui.text`), to find it after.
pub fn nextIndex(c: *const ui.Context) u32 {
    return @intCast(c.nodes.items.len);
}

/// Whether a box was made at `at` (from `nextIndex`) since.
pub fn made(c: *const ui.Context, at: u32) bool {
    return at < c.nodes.items.len;
}

/// The index of the last box made: the text just drawn.
pub fn lastIndex(c: *const ui.Context) u32 {
    return @intCast(c.nodes.items.len - 1);
}

// What a screen reader is told (`c.a11y_items`).

/// What has been described for a screen reader so far this frame, in
/// order: for a form's row to find the control after its label.
pub fn described(c: *ui.Context) @TypeOf(c.a11y_items.items) {
    return c.a11y_items.items;
}

/// Gives box `index`, which nanoui described already, `label` as its name
/// instead: nanoui keeps a box's first description, and names a text field
/// by its placeholder.
pub fn rename(c: *ui.Context, index: u32, label: []const u8) void {
    var i = c.a11y_items.items.len;
    while (i > 0) {
        i -= 1;
        const item = &c.a11y_items.items[i];
        if (item.node_index != index) continue;
        item.label = c.alloc().dupe(u8, label) catch label;
        return;
    }
}

/// Gives the element described for box `index` the id `id`: a screen
/// reader then finds it where the keyboard is, on the box with that id.
pub fn describeAs(c: *ui.Context, index: u32, id: u64) void {
    for (c.a11y_items.items) |*item| if (item.node_index == index and !item.hidden) {
        item.id = id;
        return;
    };
}

// Where the keyboard was (`c.last_focusable_ids`).

/// The ids of the boxes Tab could stop at in the last frame, in order.
pub fn stops(c: *const ui.Context) []const u64 {
    return c.last_focusable_ids.items;
}

/// Whether box `id` could take the keyboard in the last frame: to give
/// the keyboard back to it, if it is still there.
pub fn wasStop(c: *const ui.Context, id: u64) bool {
    return id != 0 and std.mem.indexOfScalar(u64, c.last_focusable_ids.items, id) != null;
}

// Input.

/// Takes what an input method gives the text field `field` this frame,
/// so it doesn't reach the field: as an edit is put down. Its text goes to
/// `field` when it names it, or names none (`Input.opsFor`).
pub fn takeTyping(c: *ui.Context, field: u64) void {
    if (c.input.opsFor(field).len > 0) c.input.ops = &.{};
}

/// Shows the hand over what the pointer is on, or not.
pub fn hand(c: *ui.Context, on: bool) void {
    c.cursor_hand = on;
}

// Keys and ids.

/// Ends a key set for the next box (`ui.key`) that no box took: after
/// keeping state under it.
pub fn endKey(c: *ui.Context) void {
    c.next_key = null;
}

/// The state `T` a control keeps under `key` in the box open now, found
/// by a key of its own: the same however many boxes were made in that box
/// since, so the control can look it up again before the box ends. Any
/// `c.state`, even of state that is there already, can move nanoui's store
/// of state and the pointer it gave, so a control doesn't hold one across
/// another lookup (a tooltip, an announcement, another control's state).
pub fn stateIn(c: *ui.Context, comptime T: type, key: []const u8) *T {
    ui.key(c, key);
    defer endKey(c);
    return c.state(T, key);
}

// Text and symbols.

/// How wide nanoui lays out the symbol `name` at `size` and `weight`, or
/// null where it has none.
pub fn iconWidth(c: *ui.Context, name: []const u8, size: f32, weight: ui.Weight) ?f32 {
    const sp = c.text.atlas.symbol(name, size, @backingInt(weight)) orelse return null;
    return sp.w + 2 * sp.x;
}

// Overlays.

/// Asks nanoui's tooltip for this frame (one a frame, drawn once the view
/// is built, over everything) to draw what `call(ptr, c)` draws, in a bare
/// box at the pointer that it places itself.
pub fn tooltip(c: *ui.Context, ptr: *const anyopaque, call: *const fn (ptr: *const anyopaque, c: *ui.Context) void) void {
    c.tooltip.request = .{
        .at = c.input.mouse,
        .draw = .{ .ptr = ptr, .call = call },
        .opts = .{ .themed = false, .padding = .{}, .border_width = 0, .radius = 0, .shadows = &.{} },
    };
}

test {
    _ = @import("core_tests.zig");
}
