//! The grid's tests of a selection kept by key: through a re-sort, a
//! filter that hides its row and brings it back, groups that move and
//! fold, and rows selected together.
const std = @import("std");
const builtin = @import("builtin");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const grid_mod = @import("grid.zig");
const grid = grid_mod.grid;
const groups_mod = @import("grid_groups.zig");

const columns = [_]grid_mod.Column{.{ .title = "Name" }};

/// Fruit in an order the test changes, each row keyed by its name.
const Basket = struct {
    names: [5][]const u8 = .{ "apple", "banana", "cherry", "damson", "elder" },
    /// How many of `names` show, from the first: fewer is a filter.
    shown: usize = 5,
    selected: ?usize = null,
    marked: [5]bool = @splat(false),
    multi: bool = false,

    fn view(b: *Basket, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        const names = b.names[0..b.shown];
        var g = grid(c, &columns, .{ .count = names.len, .keys = names, .selected = &b.selected, .selection = if (b.multi) b.marked[0..b.shown] else null });
        while (g.next()) |row| {
            g.cell();
            ui.text(c, names[row.index], .{});
        }
        g.end();
    }

    fn reverse(b: *Basket) void {
        std.mem.reverse([]const u8, b.names[0..b.shown]);
    }

    /// Where `name` is now.
    fn at(b: *const Basket, name: []const u8) ?usize {
        for (b.names[0..b.shown], 0..) |x, i| if (std.mem.eql(u8, x, name)) return i;
        return null;
    }

    fn selectedName(b: *const Basket) ?[]const u8 {
        return if (b.selected) |i| b.names[i] else null;
    }
};

fn start(t: *ui.Tester, b: *Basket) !void {
    try t.init(std.testing.allocator, .init(b, Basket.view), .{ .width = 300, .height = 300 });
    t.settle(1);
}

/// Clicks the row showing `name`, with Cmd (Ctrl off the Mac) or Shift.
fn clickName(t: *ui.Tester, name: []const u8, mods: struct { adds: bool = false, shift: bool = false }) void {
    const r = t.findText(name).?;
    const mac = builtin.os.tag.isDarwin();
    t.setMods(.{ .cmd = mac and mods.adds, .ctrl = !mac and mods.adds, .shift = mods.shift });
    t.click(r.x + 2, r.y + r.h / 2);
    t.setMods(.{});
    t.settle(1);
}

test "with keys, the selection stays on its row as the rows re-sort" {
    var b: Basket = .{};
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    try std.testing.expectEqual(@as(?usize, 1), b.selected);
    b.reverse();
    t.settle(1);
    try std.testing.expectEqual(b.at("banana"), b.selected);
    try std.testing.expectEqualStrings("banana", b.selectedName().?);
}

test "a key whose row is filtered out selects nothing, and its row again when it comes back" {
    var b: Basket = .{};
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "elder", .{});
    b.shown = 3;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, null), b.selected);
    // It stays remembered across frames while gone.
    t.settle(2);
    b.shown = 5;
    b.reverse();
    t.settle(1);
    try std.testing.expectEqualStrings("elder", b.selectedName().?);
}

test "the caller setting the selection replaces the key it follows" {
    var b: Basket = .{};
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    b.selected = 3;
    t.settle(1);
    b.reverse();
    t.settle(1);
    try std.testing.expectEqualStrings("damson", b.selectedName().?);
    // Its row gone, another row selected replaces it.
    b.shown = 1;
    t.settle(1);
    clickName(&t, "elder", .{});
    b.shown = 5;
    t.settle(1);
    try std.testing.expectEqualStrings("elder", b.selectedName().?);
}

test "rows selected together follow their keys as the rows re-sort, and the anchor with them" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "apple", .{});
    clickName(&t, "cherry", .{ .adds = true });
    b.reverse();
    t.settle(1);
    try std.testing.expect(b.marked[b.at("apple").?] and b.marked[b.at("cherry").?]);
    try std.testing.expect(!b.marked[b.at("banana").?]);
    try std.testing.expectEqualStrings("cherry", b.selectedName().?);
    // Shift-click runs from the anchor, cherry, where it is now.
    clickName(&t, "elder", .{ .shift = true });
    for (b.names, b.marked) |name, on| try std.testing.expectEqual(!std.mem.eql(u8, name, "apple") and !std.mem.eql(u8, name, "banana"), on);
}

test "rows selected together drop a row filtered out, and keep the caller's changes while the rows stay" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    clickName(&t, "elder", .{ .adds = true });
    b.shown = 4;
    t.settle(1);
    try std.testing.expect(b.marked[1]);
    for (b.marked[0..4], 0..) |on, i| try std.testing.expectEqual(i == 1, on);
    // The caller clears the selection: the same rows, so it stays clear.
    @memset(&b.marked, false);
    b.selected = null;
    t.settle(2);
    for (b.marked) |on| try std.testing.expect(!on);
}

test "rows selected together follow their keys as the rows are filtered, when the caller left them" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    clickName(&t, "elder", .{ .adds = true });
    // Re-sorted and filtered in one frame: elder was past the rows shown now.
    b.reverse();
    b.shown = 4;
    t.settle(1);
    try std.testing.expectEqualStrings("elder", b.names[0]);
    for (b.marked[0..4], 0..) |on, i| try std.testing.expectEqual(i == 0 or i == 3, on);
}

test "rows selected together that the caller sets as the rows change stand as it set them" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    b.reverse();
    @memset(&b.marked, false);
    b.marked[0] = true;
    b.selected = 0;
    t.settle(1);
    for (b.marked, 0..) |on, i| try std.testing.expectEqual(i == 0, on);
    try std.testing.expectEqualStrings("elder", b.selectedName().?);
}

/// Two groups of fruit whose order the test swaps, each heading and row
/// keyed.
const Orchard = struct {
    open: [2]bool = .{ true, true },
    swapped: bool = false,
    selected: ?usize = null,
    keys: [6][]const u8 = undefined,

    const names = [2][]const u8{ "pome", "stone" };
    const fruit = [2][2][]const u8{ .{ "apple", "pear" }, .{ "cherry", "plum" } };

    fn group(o: *const Orchard, g: usize) usize {
        return if (o.swapped) 1 - g else g;
    }

    fn view(o: *Orchard, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        const gs = groups_mod.Groups.init(c, &.{ .{ .size = 2 }, .{ .size = 2 } }, &o.open, .{});
        for (0..gs.count()) |i| o.keys[i] = switch (gs.at(i)) {
            .heading => |h| names[o.group(h.group)],
            .row => |r| fruit[o.group(r.group)][r.index],
        };
        var g = grid(c, &columns, .{ .count = gs.count(), .groups = gs, .keys = o.keys[0..gs.count()], .selected = &o.selected });
        while (g.next()) |row| switch (gs.at(row.index)) {
            .heading => |h| g.heading(.{ .title = names[o.group(h.group)] }),
            .row => |r| {
                g.cell();
                ui.text(c, fruit[o.group(r.group)][r.index], .{});
            },
        };
        g.end();
    }
};

test "a selected heading is kept by its key as the groups move" {
    var o: Orchard = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&o, Orchard.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    // The heading of "stone", third in view.
    o.selected = 3;
    t.settle(1);
    o.swapped = true;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), o.selected);
    try std.testing.expectEqualStrings("stone", o.keys[o.selected.?]);
}

test "with keys, a row in a group that folds selects its heading" {
    var o: Orchard = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&o, Orchard.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    o.selected = 5;
    t.settle(1);
    try std.testing.expectEqualStrings("plum", o.keys[5]);
    o.open[1] = false;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 3), o.selected);
    try std.testing.expectEqualStrings("stone", o.keys[o.selected.?]);
}

test "a long selection with keys is kept again only when it or the rows change" {
    const Long = struct {
        names: [600][]const u8 = undefined,
        selected: ?usize = 0,
        marked: [600]bool = @splat(false),

        fn view(l: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            var g = grid(c, &columns, .{ .count = l.names.len, .keys = &l.names, .selected = &l.selected, .selection = &l.marked });
            while (g.next()) |row| {
                g.cell();
                ui.text(c, l.names[row.index], .{});
            }
            g.end();
        }
    };
    var l: Long = .{};
    var bufs: [600][8]u8 = undefined;
    for (&l.names, &bufs, 0..) |*n, *b, i| n.* = std.fmt.bufPrint(b, "f{d}", .{i}) catch unreachable;
    @memset(&l.marked, true);
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&l, Long.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    // The states asked for in the last frame.
    const Touched = struct {
        fn count(tt: *ui.Tester) usize {
            var n: usize = 0;
            var it = tt.ctx.memory.iterator();
            while (it.next()) |e| if (e.value_ptr.frame + 1 == tt.ctx.frame) {
                n += 1;
            };
            return n;
        }
    };
    // Nothing changes: the hundred and fifty states that keep the keys
    // stand.
    t.frame();
    const idle = Touched.count(&t);
    try std.testing.expect(idle < 20);
    // A row taken out of the selection: they are kept again.
    l.marked[3] = false;
    t.frame();
    try std.testing.expect(Touched.count(&t) >= idle + 600 / 4 - 1);
    t.frame();
    try std.testing.expectEqual(idle, Touched.count(&t));
    // They stand through frames that change nothing, past when nanoui
    // forgets a state, and follow the rows when they re-sort.
    for (0..300) |_| t.frame();
    std.mem.reverse([]const u8, &l.names);
    t.frame();
    try std.testing.expect(!l.marked[600 - 1 - 3]);
    try std.testing.expect(l.marked[0] and l.marked[3] and l.marked[600 - 1]);
}

test "with keys, a fold after the groups move selects the heading the row was under" {
    var o: Orchard = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&o, Orchard.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    o.selected = 5;
    t.settle(1);
    // Stone first now, and folded; pome stays open.
    o.swapped = true;
    o.open[0] = false;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), o.selected);
    try std.testing.expectEqualStrings("stone", o.keys[o.selected.?]);
}

test "with keys, a row gone from an open group selects nothing, and one in a group that folds in another selects the heading that shows" {
    const Nest = struct {
        open: [2]bool = .{ true, true },
        /// The inner group's rows: fewer is a row gone.
        inner: usize = 2,
        selected: ?usize = null,
        keys: [5][]const u8 = undefined,

        fn view(n: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            const gs = groups_mod.Groups.init(c, &.{ .{ .size = 1 }, .{ .size = n.inner, .depth = 1 } }, &n.open, .{});
            for (0..gs.count()) |i| n.keys[i] = switch (gs.at(i)) {
                .heading => |h| if (h.group == 0) "outer" else "inner",
                .row => |r| if (r.group == 0) "o1" else if (r.index == 0) "i1" else "i2",
            };
            var g = grid(c, &columns, .{ .count = gs.count(), .groups = gs, .keys = n.keys[0..gs.count()], .selected = &n.selected });
            while (g.next()) |row| switch (gs.at(row.index)) {
                .heading => g.heading(.{ .title = n.keys[row.index] }),
                .row => {
                    g.cell();
                    ui.text(c, n.keys[row.index], .{});
                },
            };
            g.end();
        }
    };
    var n: Nest = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&n, Nest.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    n.selected = 4;
    t.settle(1);
    try std.testing.expectEqualStrings("i2", n.keys[4]);
    n.inner = 1;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, null), n.selected);
    n.inner = 2;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 4), n.selected);
    n.open[0] = false;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), n.selected);
    try std.testing.expectEqualStrings("outer", n.keys[0]);
}

test "a range starts at the row the caller selected, by a click and by the keys" {
    var b: Basket = .{ .multi = true, .selected = 1 };
    b.marked[1] = true;
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "damson", .{ .shift = true });
    try std.testing.expectEqualSlices(bool, &.{ false, true, true, true, false }, &b.marked);
    // It goes on from there, the other way too.
    clickName(&t, "apple", .{ .shift = true });
    try std.testing.expectEqualSlices(bool, &.{ true, true, false, false, false }, &b.marked);
    // The caller moves the selection: the next range starts there.
    b.selected = 2;
    b.marked = .{ false, false, true, false, false };
    t.settle(1);
    t.setMods(.{ .shift = true });
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualSlices(bool, &.{ false, false, true, true, false }, &b.marked);
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualSlices(bool, &.{ false, false, true, true, true }, &b.marked);
}

test "rows the caller adds, selects and flags in one frame keep their flags, beside those there were" {
    var b: Basket = .{ .multi = true, .shown = 3 };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    b.shown = 5;
    b.selected = 4;
    b.marked = .{ false, false, false, true, true };
    t.settle(2);
    try std.testing.expectEqual(@as(?usize, 4), b.selected);
    try std.testing.expectEqualSlices(bool, &.{ false, false, false, true, true }, &b.marked);
    // One added to a selection that stays, whose row moves.
    b = .{ .multi = true, .shown = 3 };
    t.settle(1);
    clickName(&t, "apple", .{});
    b.reverse();
    b.shown = 4;
    b.selected = 3;
    b.marked[3] = true;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ false, false, true, true }, b.marked[0..4]);
}

test "a flag left over past the rows there were is cleared as they come back, wherever the selection is" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    b.shown = 3;
    t.settle(1);
    clickName(&t, "banana", .{});
    b.marked[4] = true;
    b.shown = 5;
    t.settle(1);
    try std.testing.expectEqualSlices(bool, &.{ false, true, false, false, false }, &b.marked);
}

/// Banana and damson selected, then the rows reversed: they are at 3 and 1
/// now, where the other was.
fn twoReversed(b: *Basket, t: *ui.Tester) !void {
    b.* = .{ .multi = true };
    try start(t, b);
    clickName(t, "banana", .{});
    clickName(t, "damson", .{ .adds = true });
    b.reverse();
}

test "a flag the caller adds as the rows re-sort stands, and those there were follow their keys" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    b.reverse();
    b.marked[2] = true;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ false, false, true, true, false }, &b.marked);
    try std.testing.expectEqualStrings("banana", b.selectedName().?);
    // One gone from the rows is dropped, not left on the row in its place.
    b = .{ .multi = true };
    t.settle(1);
    clickName(&t, "apple", .{});
    clickName(&t, "banana", .{ .adds = true });
    b.names = .{ "apple", "cherry", "damson", "elder", "fig" };
    b.marked[3] = true;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ true, false, false, true, false }, &b.marked);
}

test "rows selected together that change places keep their flags, beside one the caller adds" {
    var b: Basket = undefined;
    var t: ui.Tester = undefined;
    try twoReversed(&b, &t);
    defer t.deinit();
    b.marked[0] = true;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ true, true, false, true, false }, &b.marked);
    // And with one selected between them gone.
    b = .{ .multi = true };
    t.settle(1);
    clickName(&t, "banana", .{});
    clickName(&t, "damson", .{ .shift = true });
    b.names = .{ "elder", "damson", "fig", "banana", "apple" };
    b.marked[0] = true;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ true, true, false, true, false }, &b.marked);
}

test "a caller that clears a flag as the rows change sets the selection itself" {
    var b: Basket = undefined;
    var t: ui.Tester = undefined;
    try twoReversed(&b, &t);
    defer t.deinit();
    // Two other rows, one of them where a row selected before was.
    b.marked = .{ true, true, false, false, false };
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ true, true, false, false, false }, &b.marked);
    // The rows selected are deleted, and the one in their place selected.
    b = .{ .multi = true };
    t.settle(1);
    clickName(&t, "banana", .{});
    clickName(&t, "cherry", .{ .shift = true });
    b.names = .{ "apple", "damson", "elder", "banana", "cherry" };
    b.shown = 3;
    b.marked = .{ false, true, false, false, false };
    b.selected = 1;
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ false, true, false }, b.marked[0..3]);
    try std.testing.expectEqualStrings("damson", b.selectedName().?);
}

test "a caller that moves the flags with its rows keeps them" {
    var b: Basket = .{ .multi = true };
    var t: ui.Tester = undefined;
    try start(&t, &b);
    defer t.deinit();
    clickName(&t, "banana", .{});
    clickName(&t, "cherry", .{ .adds = true });
    // A row comes first: banana and cherry are at 2 and 3.
    b.names = .{ "fig", "apple", "banana", "cherry", "damson" };
    b.marked = .{ false, false, true, true, false };
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ false, false, true, true, false }, &b.marked);
    // And with a row a search hid come back, selected where banana was.
    b = .{ .multi = true };
    t.settle(1);
    clickName(&t, "banana", .{});
    b.names = .{ "apple", "fig", "banana", "cherry", "damson" };
    b.marked = .{ false, true, true, false, false };
    t.settle(2);
    try std.testing.expectEqualSlices(bool, &.{ false, true, true, false, false }, &b.marked);
}
