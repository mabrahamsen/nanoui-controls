//! How the command palette's keys choose an item: Up, Down, Page Up and
//! Page Down move its highlight, which follows its item by id as the list
//! is filtered and ordered again, Return chooses and Escape closes. While
//! an input method composes in the query, those keys are its own.
const std = @import("std");
const ui = @import("ui.zig");
const editor = @import("editor.zig");
const core = @import("core.zig");
const focus = @import("focus.zig");

/// What a key asks of the palette.
pub const Intent = enum { next, previous, page_next, page_previous, choose, close };

/// This frame's key for the palette, taken, so the query field and what
/// comes after don't act on it too: unmodified, as a shortcut, a key or an
/// editing command for `query`, the query field's id (0 before it is
/// drawn). Not while an input method composes (`Composition`).
pub fn keys(c: *ui.Context, query: u64) ?Intent {
    if (c.input.shortcut) |s| {
        const plain: ui.Shortcut = .{ .key = s.key };
        if (std.meta.eql(s.native(), plain.native())) if (ofShortcut(s.key)) |intent| {
            _ = core.takeShortcut(c, plain);
            return intent;
        };
    }
    focus.keysOf(c, &.{ .page_up, .page_down });
    if (c.input.key) |k| {
        const intent: ?Intent = switch (k) {
            .down => .next,
            .up => .previous,
            .page_down => .page_next,
            .page_up => .page_previous,
            .enter => .choose,
            .escape => .close,
            else => null,
        };
        if (intent) |found| {
            core.takeKey(c);
            return found;
        }
    }
    for (c.input.opsFor(query), 0..) |op, i| {
        if (op != .command) continue;
        const intent = ofCommand(op.command) orelse continue;
        core.dropOp(c, i);
        return intent;
    }
    return null;
}

fn ofShortcut(key: u21) ?Intent {
    return switch (key) {
        ui.Shortcut.down => .next,
        ui.Shortcut.up => .previous,
        ui.Shortcut.enter => .choose,
        ui.Shortcut.escape => .close,
        else => null,
    };
}

fn ofCommand(command: ui.Command) ?Intent {
    return switch (command) {
        .move_down => .next,
        .move_up => .previous,
        .insert_newline => .choose,
        .cancel => .close,
        else => null,
    };
}

/// Moves the highlight among the items that can be chosen, by their ids:
/// a row, from either end round to the other, or `page` rows, stopping at
/// an end. No highlight counts as the first item.
pub fn move(active: *?u64, ids: []const u64, intent: Intent, page: usize) void {
    if (ids.len == 0) {
        active.* = null;
        return;
    }
    const at = placeOf(active.*, ids) orelse 0;
    const last = ids.len - 1;
    active.* = ids[
        switch (intent) {
            .next => if (at < last) at + 1 else 0,
            .previous => if (at > 0) at - 1 else last,
            .page_next => @min(at + page, last),
            .page_previous => at -| page,
            .choose, .close => at,
        }
    ];
}

/// Keeps the highlight on an item of `ids`: on its own while it is there,
/// else on the one at `place` (the last when there are fewer), and none
/// when there are none. Returns whether it changed.
pub fn keep(active: *?u64, ids: []const u64, place: usize) bool {
    const before = active.*;
    if (ids.len == 0) {
        active.* = null;
    } else if (placeOf(active.*, ids) == null) {
        active.* = ids[@min(place, ids.len - 1)];
    }
    return before != active.*;
}

/// The place of `active` among `ids`.
pub fn placeOf(active: ?u64, ids: []const u64) ?usize {
    return std.mem.indexOfScalar(u64, ids, active orelse return null);
}

/// Whether an input method is composing in the query, kept from frame to
/// frame.
pub const Composition = struct {
    active: bool = false,

    /// Before the query is drawn: whether this frame's keys are the input
    /// method's, as it composes in the field `query`, starts or ends.
    pub fn begin(s: *const Composition, c: *const ui.Context, query: u64) bool {
        if (s.active) return true;
        for (c.input.opsFor(query)) |op| switch (op) {
            .set_marked, .unmark => return true,
            else => {},
        };
        return false;
    }

    /// After the query is drawn: whether it holds text being composed.
    pub fn end(s: *Composition, c: *const ui.Context, query: *const ui.TextBuffer) void {
        s.active = core.composing(c, editor.id(query));
    }
};

const testing = std.testing;

test "a row goes round at either end, a page stops at one, and no highlight counts as the first" {
    const ids = [_]u64{ 30, 10, 20, 40 };
    var active: ?u64 = null;
    move(&active, &ids, .next, 3);
    try testing.expectEqual(@as(?u64, 10), active);
    move(&active, &ids, .page_next, 3);
    try testing.expectEqual(@as(?u64, 40), active);
    move(&active, &ids, .next, 3);
    try testing.expectEqual(@as(?u64, 30), active);
    move(&active, &ids, .previous, 3);
    try testing.expectEqual(@as(?u64, 40), active);
    move(&active, &ids, .page_previous, 2);
    try testing.expectEqual(@as(?u64, 10), active);
    move(&active, &ids, .page_previous, 2);
    try testing.expectEqual(@as(?u64, 30), active);
    active = 99;
    move(&active, &ids, .previous, 3);
    try testing.expectEqual(@as(?u64, 40), active);
    move(&active, &.{}, .next, 3);
    try testing.expectEqual(@as(?u64, null), active);
}

test "the highlight stays on its item while it is there, and takes its place when it goes" {
    var active: ?u64 = 20;
    try testing.expect(!keep(&active, &.{ 5, 20, 7 }, 0));
    try testing.expectEqual(@as(?u64, 20), active);
    try testing.expect(keep(&active, &.{ 5, 7 }, 0));
    try testing.expectEqual(@as(?u64, 5), active);
    active = 99;
    _ = keep(&active, &.{ 1, 2, 3 }, 1);
    try testing.expectEqual(@as(?u64, 2), active);
    active = 99;
    _ = keep(&active, &.{ 1, 2 }, 8);
    try testing.expectEqual(@as(?u64, 2), active);
    _ = keep(&active, &.{}, 0);
    try testing.expectEqual(@as(?u64, null), active);
    try testing.expectEqual(@as(?usize, 1), placeOf(2, &.{ 1, 2 }));
    try testing.expectEqual(@as(?usize, null), placeOf(null, &.{ 1, 2 }));
}

test "the keys are read as a shortcut, a key or a command, and taken" {
    // What the keys asked for in the frames since it was cleared: a key
    // taken builds the frame again, without it.
    const Probe = struct {
        seen: ?Intent = null,
        key_taken: bool = false,
        ops_after: usize = 0,
        fn view(p: *@This(), c: *ui.Context) void {
            const had_key = c.input.key != null;
            const ops = c.input.ops.len;
            const intent = keys(c, 0) orelse return;
            p.seen = intent;
            p.key_taken = had_key and c.input.key == null;
            p.ops_after = if (ops > 0) c.input.ops.len else p.ops_after;
        }
    };
    var p: Probe = .{};
    var t: ui.Tester = undefined;
    try t.init(testing.allocator, .init(&p, Probe.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.down }));
    try testing.expectEqual(@as(?Intent, .next), p.seen);
    p.seen = null;
    try testing.expect(!t.shortcut(.{ .key = ui.Shortcut.down, .cmd = true }));
    try testing.expectEqual(@as(?Intent, null), p.seen);
    t.key(.escape);
    try testing.expectEqual(@as(?Intent, .close), p.seen);
    try testing.expect(p.key_taken);
    t.key(.page_down);
    try testing.expectEqual(@as(?Intent, .page_next), p.seen);
    // Only the command goes, wherever it falls among the ops.
    t.textOps(&.{ .{ .insert = "a" }, .{ .command = .move_up }, .{ .insert = "b" } });
    try testing.expectEqual(@as(?Intent, .previous), p.seen);
    try testing.expectEqual(@as(usize, 2), p.ops_after);
    t.textOps(&.{ .{ .command = .cancel }, .{ .insert = "a" } });
    try testing.expectEqual(@as(?Intent, .close), p.seen);
    try testing.expectEqual(@as(usize, 1), p.ops_after);
    p.seen = null;
    t.textOps(&.{.{ .command = .select_all }});
    try testing.expectEqual(@as(?Intent, null), p.seen);
}
