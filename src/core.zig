//! What the controls take from nanoui beyond its public calls, each behind
//! a function of its own: the only file that reads or writes nanoui's
//! `Context` past what its calls offer. A nanoui release that changes one
//! of these shows here, and the list is what to ask nanoui for: a
//! description given again, moving the keyboard without spending the
//! frame's keys, whether the keyboard is in use, the stops for Tab, a box's
//! children, what is to be announced, a key and typing taken, a shortcut
//! taken without the typing beside it, an input method's text and a
//! command taken from the typing, the hand for one box, a press cancelled,
//! reduced motion read once.
//! Not a control of its own.
const std = @import("std");
const ui = @import("ui.zig");

/// The topmost box that handles the wheel's x at the pointer, as last
/// painted. The hit rectangles already take clipping into account.
pub fn horizontalWheel(c: *const ui.Context, id: u64) bool {
    var i = c.hits.items.len;
    while (i > 0) {
        i -= 1;
        const hit = c.hits.items[i];
        if (!hit.rect.contains(c.input.mouse)) continue;
        if (hit.occlude or hit.wheel or hit.scroll_x) return hit.id == id;
    }
    return false;
}

/// Where the last frame laid out a box, or null before its first layout.
pub fn lastRect(c: *const ui.Context, id: u64) ?ui.Rect {
    return c.rects.get(id);
}

/// Requests a new frame if this box changes size.
pub fn watchSize(c: *ui.Context, index: u32) ?ui.Rect {
    const n = c.node(index);
    n.layout_dependent = true;
    return lastRect(c, n.id);
}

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

/// The index the next box made will have.
pub fn nextIndex(c: *const ui.Context) u32 {
    return @intCast(c.nodes.items.len);
}

/// A box with `id` has been made this frame, at `from` or after it.
pub fn madeId(c: *const ui.Context, id: u64, from: u32) bool {
    for (c.nodes.items[from..]) |*n| if (n.id == id) return true;
    return false;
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

/// Holds a screen reader's press for the palette to match against its
/// enabled rows. There are no adjustable controls or documents in the
/// palette, so their actions belong to the previous tree and expire.
pub fn takePalettePress(c: *ui.Context) u64 {
    const press = c.input.a11y_press;
    c.input.a11y_press = 0;
    c.input.a11y_step = null;
    c.input.a11y_reveal = null;
    c.input.a11y_select = null;
    return press;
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

/// Moves the keyboard to box `id`, or to none with 0, and does nothing
/// else: to put it back where a press in this build moved it, or to follow
/// a control whose box took another id. nanoui's `c.focusId`, which gives
/// the keyboard as a click does, spends the frame's key and typing and
/// builds the view again, which these must not.
pub fn moveFocus(c: *ui.Context, id: u64) void {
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

/// How many stops for Tab have been made so far in this frame.
pub fn stopCount(c: *const ui.Context) usize {
    return c.focusable_ids.items.len;
}

/// Leaves the stops for Tab made before a hidden box and drops those
/// inside it. Its children have their own ids, apart from visible ones.
pub fn trimStops(c: *ui.Context, count: usize) void {
    c.focusable_ids.shrinkRetainingCapacity(count);
}

/// Whether the pointer is directly over this box, rather than over
/// another interactive box inside it.
pub fn underPointer(c: *const ui.Context, id: u64) bool {
    return c.hot == id;
}

/// Whether the box directly under the pointer is a stop for Tab.
pub fn stopUnderPointer(c: *const ui.Context) bool {
    return std.mem.indexOfScalar(u64, stops(c), c.hot) != null;
}

/// The box held down, if it was made at `from` or after it.
pub fn heldIn(c: *const ui.Context, from: u32) u64 {
    return if (c.active != 0 and madeId(c, c.active, from)) c.active else 0;
}

/// How many bytes nanoui says after a frame (`ui.access.announce`): a
/// longer announcement is cut.
pub const announcement_room = @typeInfo(@FieldType(@FieldType(ui.Context, "access"), "announcement")).array.len;

/// What is to be said after this frame so far (`c.access.announcement`),
/// a control's or the app's own. The last given replaces what was there,
/// and it stays until it is said, which can be after another build.
pub fn announced(c: *const ui.Context) []const u8 {
    return c.access.announcement[0..c.access.announcement_len];
}

// Input. Controls read it as it is (`c.input`), and change it only here
// (tests/source.zig holds them to it).

/// A key, as `c.input.key` has it.
pub const Key = @typeInfo(@FieldType(@FieldType(ui.Context, "input"), "key")).optional.child;

/// Takes this frame's key, so nothing built after sees it: a control has
/// answered it.
pub fn takeKey(c: *ui.Context) void {
    c.input.key = null;
}

/// Makes `key` this frame's key: a shortcut a control took, to be
/// answered as the key it is.
pub fn setKey(c: *ui.Context, key: Key) void {
    c.input.key = key;
}

/// Takes the shortcut `s`, when it is the one offered, as `c.shortcut`
/// does, but leaves what was typed in the same frame: nanoui spends that
/// with the shortcut, and letters that came with Return are still the
/// query's. The shortcut's own key goes, as nanoui takes it.
pub fn takeShortcut(c: *ui.Context, s: ui.Shortcut) bool {
    const chars = c.input.chars;
    if (!c.shortcut(s)) return false;
    c.input.chars = chars;
    return true;
}

/// Takes the characters typed this frame, so nothing built after sees
/// them: a Space that chose, a name typed to find a row.
pub fn takeChars(c: *ui.Context) void {
    c.input.chars = "";
}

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

/// Takes each `command` out of this frame's typing, when it is the text
/// field `field`'s or no field's (`Input.opsFor`), so no field sees it.
/// Should the frame's arena fail, they stay.
pub fn dropCommand(c: *ui.Context, field: u64, command: ui.Command) void {
    const ops = c.input.opsFor(field);
    var found: usize = 0;
    for (ops) |op| {
        if (op == .command and op.command == command) found += 1;
    }
    if (found == 0) return;
    const rest = c.alloc().alloc(ui.TextOp, ops.len - found) catch return;
    var n: usize = 0;
    for (ops) |op| if (!(op == .command and op.command == command)) {
        rest[n] = op;
        n += 1;
    };
    c.input.ops = rest;
}

/// Cancels the press on this box, if any. `interact` remembers it until
/// release, even for a box that only wanted to know it was hovered.
pub fn cancelPress(c: *ui.Context, id: u64) void {
    if (c.active == id) c.active = 0;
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

/// Whether a tooltip other than `mine` (what `tooltip` was given) has been
/// asked for this frame, a control's or the app's own.
pub fn otherTooltip(c: *const ui.Context, mine: ?*const anyopaque) bool {
    const asked = c.tooltip.request orelse return false;
    return if (asked.draw) |d| d.ptr != mine else true;
}

test {
    _ = @import("core_tests.zig");
}
