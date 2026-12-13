//! What a sidebar keeps between frames, and how its rows, branches and
//! headings are keyed: the states found by keys of their own, and the
//! hashes the keys and a branch know a row by. Part of `sidebar.zig`, not
//! a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");

/// What a sidebar keeps between frames: where its selected row was, for
/// the marker, and the row or heading the keys are on.
pub const Kept = struct {
    y: f32 = 0,
    h: f32 = 0,
    known: bool = false,
    /// What the keys are on (`entryHash`); 0 while they follow the
    /// selection.
    cursor: u64 = 0,
    /// The keys have nothing to start from (nothing selected, or it is
    /// folded away): the first row shows the ring, and the first key goes
    /// to it.
    start: bool = false,
    /// It was narrowed to its icons (`icons_only`) the last frame; `y` and
    /// `h` were laid out narrowed; and the marker goes to its row at once
    /// when next drawn, as the shape changed under it.
    narrow: bool = false,
    measured_narrow: bool = false,
    snap: bool = false,
};

/// What a branch keeps between frames: the selected row it last showed
/// among its rows, by `entryHash`, or 0. Folded, it shows the selection
/// is in it.
pub const Held = struct {
    of: u64 = 0,
};

/// A row, a branch or a group's heading, as the keys move between them.
pub fn EntryOf(comptime Key: type) type {
    return struct {
        hash: u64,
        /// Null for a group's heading, which is keyed by a string.
        key: ?Key,
        /// What it reads, for typing to move to it.
        label: []const u8,
        /// A branch or a group's heading, open or not; null for a row or a
        /// fixed branch.
        open: ?*bool = null,
        /// A row or a branch, which the keys choose; not a group's heading,
        /// nor a disabled branch, which they only fold.
        choosable: bool = true,
        /// The branch or group heading it is in.
        parent: ?usize = null,
        /// The box, to keep it in view.
        index: u32,
    };
}

/// The sidebar's `Kept`, found by a key of its own in its outer box: the
/// same at its start and in `end`, whatever rows are drawn between. The
/// pointer lasts only until the next state is made, which a row's tooltip
/// may do, so it isn't kept: use it at once.
pub fn state(c: *ui.Context) *Kept {
    ui.key(c, "sidebar-state");
    // Looking a state up doesn't take the key, as a new box would.
    defer core.endKey(c);
    return c.state(Kept, "sidebar");
}

/// A branch's `Held`, found by a key of its own in the branch's box. Use
/// it at once, as `state`'s.
pub fn held(c: *ui.Context) *Held {
    ui.key(c, "sidebar-held");
    defer core.endKey(c);
    return c.state(Held, "held");
}

/// Whether the sidebar had rows the last frame, found by a key of its own
/// in its outer box. Use it at once, as `state`'s.
pub fn hadRows(c: *ui.Context) *HadRows {
    ui.key(c, "sidebar-rows");
    defer core.endKey(c);
    return c.state(HadRows, "sidebar-rows");
}

/// Whether the sidebar had rows the last frame.
pub const HadRows = struct { rows: bool = true };

/// A row's or a group heading's key as the keys know it, a heading's apart
/// from a row's of the same key.
pub fn entryHash(heading: bool, key: []const u8) u64 {
    return std.hash.Wyhash.hash(@intFromBool(heading), key);
}

/// Checks that rows can be keyed by `Key`: a string, or a value without
/// pointers, compared and hashed as it is (an enum, or a tagged union of
/// enums and numbers).
pub fn checkKey(comptime Key: type) void {
    if (Key == []const u8) return;
    switch (@typeInfo(Key)) {
        .@"enum", .int, .bool, .void => {},
        .@"union" => |u| {
            if (u.tag_type == null) @compileError("sidebar: a union key needs a tag, as `union(enum)`");
            for (u.field_types) |f| checkKey(f);
        },
        .@"struct" => |st| for (st.field_types) |f| checkKey(f),
        .optional => |o| checkKey(o.child),
        else => @compileError("sidebar: a key is a string, or an enum or tagged union without pointers, not " ++ @typeName(Key)),
    }
}

/// `a` and `b` are the same row's key.
pub fn sameKey(comptime Key: type, a: Key, b: Key) bool {
    if (Key == []const u8) return std.mem.eql(u8, a, b);
    return std.meta.eql(a, b);
}

/// A row's key, as the keys and a branch's `Held` know it.
pub fn keyHash(comptime Key: type, key: Key) u64 {
    if (Key == []const u8) return entryHash(false, key);
    var h = std.hash.Wyhash.init(0);
    std.hash.autoHash(&h, key);
    return h.final();
}

/// Keys the row's box about to be made by its key's hash: apart from the
/// sidebar's own boxes, keyed by strings, and from its groups.
pub fn keyRow(comptime Key: type, c: *ui.Context, key: Key) void {
    ui.keyInt(c, keyHash(Key, key));
}
