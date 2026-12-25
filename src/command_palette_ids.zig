//! The ids of a command palette's rows. An item's own id takes
//! precedence. Items without one and alike are told apart in order.
const std = @import("std");
const ui = @import("nanoui").ui;
const Item = @import("command_palette.zig").Item;

/// The ids of the listed rows. Only a list with implicit ids needs
/// to remember which ids have been taken.
pub fn fill(c: *ui.Context, items: []const Item, rows: []const usize, ids: []u64) !void {
    if (std.debug.runtime_safety) checkIds(c, items);
    var implicit = false;
    for (rows, ids) |i, *id| {
        id.* = idOf(items[i]);
        if (items[i].id == null) implicit = true;
    }
    if (implicit) try distinguish(c.alloc(), items, rows, ids);
}

/// Each occupied id points to the next candidate to try from there.
/// Reserve the caller's ids first, even ones listed after a lookalike.
fn distinguish(a: std.mem.Allocator, items: []const Item, rows: []const usize, ids: []u64) !void {
    var next: std.AutoHashMapUnmanaged(u64, u64) = .empty;
    for (rows, ids) |i, id| if (items[i].id != null) {
        try next.put(a, id, id +% 1);
    };
    for (rows, ids) |i, *id| {
        if (items[i].id != null) continue;
        if (next.getPtr(id.*)) |candidate| {
            id.* = candidate.*;
            while (next.get(id.*)) |after| id.* = after;
            candidate.* = id.* +% 1;
        }
        try next.put(a, id.*, id.* +% 1);
    }
}

/// An item's id, from its `id` or else its texts: the same item has it
/// however the list is filtered or ordered.
fn idOf(item: Item) u64 {
    if (item.id) |id| return std.hash.Wyhash.hash(0x636d6469, std.mem.asBytes(&id));
    var h = std.hash.Wyhash.init(0x636d64);
    h.update(item.group);
    h.update("\x00");
    h.update(item.title);
    h.update("\x00");
    h.update(item.detail);
    return h.final();
}

/// Panics when two items have one `id`.
fn checkIds(c: *ui.Context, items: []const Item) void {
    var seen: std.AutoHashMapUnmanaged(u64, usize) = .empty;
    for (items, 0..) |item, i| if (item.id) |id| {
        const was = seen.fetchPut(c.alloc(), id, i) catch return;
        if (was) |w| std.debug.panic("commandPalette: items {d} and {d} have the id {d}", .{ w.value, i, id });
    };
}

test "repeated candidates skip occupied ids including later explicit ones, across the end of u64" {
    const items = [_]Item{ .{ .title = "A" }, .{ .title = "B", .id = 2 } };
    const rows = [_]usize{ 0, 0, 1, 0, 0, 0 };
    const last = std.math.maxInt(u64);
    var ids = [_]u64{ last, last, 0, 1, last, 1 };
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try distinguish(arena.allocator(), &items, &rows, &ids);
    try std.testing.expectEqualSlices(u64, &.{ last, 1, 0, 2, 3, 4 }, &ids);
}
