//! What the controls take from nanoui beyond its public calls, each behind
//! a function of its own: the only file that reads or writes nanoui's
//! `Context` past what its calls offer. A nanoui release that changes one
//! of these shows here, and the list is what to ask nanoui for: a text
//! field's name, a description given again, giving a box the keyboard and
//! where it was, whether the keyboard is in use, an icon's width, measuring
//! text, a box's children, a field's typing taken, an input method's text and a command taken from the typing, the hand for one box,
//! reduced motion read once. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;

// The boxes being built (`c.nodes`).

/// The boxes in box `index`, in order: `next` gives each one's index.
pub const Children = struct {
    c: *ui.Context,
    at: u32,

    pub fn next(it: *Children) ?u32 {
        // nanoui's "no box" in its tree, which it doesn't export.
        if (it.at == std.math.maxInt(u32)) return null;
        const i = it.at;
        it.at = it.c.node(i).next;
        return i;
    }
};

/// The boxes made in box `index` so far.
pub fn children(c: *ui.Context, index: u32) Children {
    return .{ .c = c, .at = c.node(index).first_child };
}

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
/// The items are nanoui's own (`ui.A11yItem`).
pub fn described(c: *ui.Context) []ui.A11yItem {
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

// The keyboard (`c.focus`, `c.last_focusable_ids`).

/// The id of the box with the keyboard, or 0.
pub fn focused(c: *const ui.Context) u64 {
    return c.focus;
}

/// Gives box `id` the keyboard, or none with 0: as a click a control
/// takes for itself, or the keyboard given back where it was.
pub fn focusOn(c: *ui.Context, id: u64) void {
    c.focus = id;
}

/// Whether nanoui shows where the keyboard is: it came by a key or from a
/// screen reader, and no click since (`c.focus_indicated`).
pub fn focusShown(c: *const ui.Context) bool {
    return c.focus_indicated;
}

/// Whether the keyboard is in use: a key since the last click or move of
/// the pointer (`c.keyboard_modality`).
pub fn keyboardInUse(c: *const ui.Context) bool {
    return c.keyboard_modality;
}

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

/// Whether the text field `field` holds text an input method is
/// composing (nanoui's edit of it, `c.edits`).
pub fn composing(c: *const ui.Context, field: u64) bool {
    const edit = c.edits.get(field) orelse return false;
    return edit.marked != null;
}

/// Takes op `i` out of this frame's typing (`c.input.ops`), so no text
/// field sees it: a command a control answers. At either end it is sliced
/// off, from the middle the rest is copied to the frame's arena; should
/// that fail, it stays, and the field sees it too.
pub fn dropOp(c: *ui.Context, i: usize) void {
    const ops = c.input.ops;
    if (i == 0) {
        c.input.ops = ops[1..];
    } else if (i == ops.len - 1) {
        c.input.ops = ops[0..i];
    } else {
        const rest = c.alloc().alloc(ui.TextOp, ops.len - 1) catch return;
        @memcpy(rest[0..i], ops[0..i]);
        @memcpy(rest[i..], ops[i + 1 ..]);
        c.input.ops = rest;
    }
}

/// Shows the hand over what the pointer is on, or not.
pub fn hand(c: *ui.Context, on: bool) void {
    c.cursor_hand = on;
}

/// Sets whether what `interact` makes clickable shows the hand, and
/// returns what it was, to put back after one box: nanoui's setting is the
/// app's (`c.hand_cursor`).
pub fn handOnClick(c: *ui.Context, on: bool) bool {
    const was = c.hand_cursor;
    c.hand_cursor = on;
    return was;
}

/// Whether the system asks for less motion: nanoui keeps it twice
/// (`c.reduced_motion`, `c.reduce_motion`), read here as one.
pub fn reducedMotion(c: *const ui.Context) bool {
    return c.reduced_motion or c.reduce_motion;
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

/// State shared by the controls in this window, wherever their boxes
/// are. Look it up under a key at the root, leaving the next box's key
/// and parent as they were. As with stateIn, the pointer lasts only
/// until the next lookup.
pub fn windowState(c: *ui.Context, comptime T: type, key: []const u8) *T {
    const stack = c.stack.items;
    const next = c.next_key;
    defer {
        c.stack.items = stack;
        c.next_key = next;
    }
    c.stack.items = stack[0..1];
    ui.key(c, key);
    return c.state(T, key);
}

// Text and symbols.

/// How wide nanoui lays out `text` in `style`.
pub fn textWidth(c: *ui.Context, text: []const u8, style: ui.TextStyle) f32 {
    return c.text.width(text, style);
}

/// How wide nanoui lays out a line of `text` in `style` in a box of its
/// own: its width rounded up, to the pixel when nanoui snaps text to
/// pixels, to the point when not.
pub fn laidWidth(c: *ui.Context, text: []const u8, style: ui.TextStyle) f32 {
    const w = c.text.width(text, style);
    if (c.pixel_snap and c.pixel_snap_text) return @ceil(@max(w, 0) * c.scale - 0.001) / c.scale;
    return @ceil(w);
}

/// The height of a line of text in `style`.
pub fn lineHeight(c: *ui.Context, style: ui.TextStyle) f32 {
    return c.text.lineHeight(style);
}

/// How many lines `text` in `style` wraps to in `room` points.
pub fn lineCount(c: *ui.Context, text: []const u8, style: ui.TextStyle, room: f32) usize {
    return c.text.wrapAttributed(text, style, &.{}, room).len;
}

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
