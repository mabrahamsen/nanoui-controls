//! The grid's tests of sorting from the keyboard: the header as a stop
//! for Tab of its own, before the rows', its keys, its ring, and what a
//! screen reader hears at them.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const g_mod = @import("grid.zig");
const grid = g_mod.grid;
const Column = g_mod.Column;
const focus = @import("focus.zig");

/// A grid of files: a sortable name, a size that doesn't sort, a sortable
/// date that sorts newest first, and a sortable kind that hides in a
/// narrow window.
const Files = struct {
    sort: g_mod.Sort = .{},
    keeps_sort: bool = true,
    sortable: bool = true,
    selected: ?usize = 0,
    sorted: usize = 0,

    fn view(x: *Files, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        const columns = [_]Column{
            .{ .title = "Name", .sortable = x.sortable },
            .{ .title = "Size", .width = 60 },
            .{ .title = "Date", .width = 90, .sortable = x.sortable, .descending_first = true },
            .{ .title = "Kind", .width = 60, .sortable = x.sortable, .min_window_width = 500 },
        };
        var g = grid(c, &columns, .{ .count = 5, .sort = if (x.keeps_sort) &x.sort else null, .selected = &x.selected, .label = "Files" });
        if (g.sorted) x.sorted += 1;
        while (g.next()) |row| {
            g.cell();
            ui.text(c, c.print("file {d}", .{row.index}), .{});
            g.cell();
            ui.text(c, "1 KB", .{});
            g.cell();
            ui.text(c, "today", .{});
            g.cell();
            ui.text(c, "text", .{});
        }
        g.end();
    }
};

fn start(x: *Files, t: *ui.Tester, width: f32) !void {
    try t.init(std.testing.allocator, .init(x, Files.view), .{ .width = width, .height = 300 });
    t.settle(1);
}

/// The element a screen reader finds where the keyboard is.
fn atFocus(t: *ui.Tester, arena: std.mem.Allocator) !?ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    for (list.items) |e| if (e.id == t.ctx.focusedId()) return e;
    return null;
}

/// How many boxes are edged in the ring's color.
fn ringed(t: *ui.Tester) usize {
    const ring = focus.ring(&t.ctx);
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, ring)) {
        n += 1;
    };
    return n;
}

test "a grid with sortable columns has its header as a stop for Tab before its rows, the sorted title at its keys and heard" {
    var x: Files = .{ .sort = .{ .column = 2, .descending = true } };
    var t: ui.Tester = undefined;
    try start(&x, &t, 600);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.settle(1);
    const title = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("Date", title.label);
    try std.testing.expectEqualStrings("sorted descending", title.value);
    try std.testing.expectEqualStrings("Sorts the rows by this column", title.hint);
    try std.testing.expect(title.header);
    try std.testing.expectEqual(@as(usize, 1), ringed(&t));
    // The ring is round the title.
    const date = t.findText("Date").?;
    try std.testing.expect(title.rect.contains(.{ .x = date.x + 1, .y = date.y + 1 }));
    // The next Tab goes to the rows, the one at the keys heard.
    t.key(.tab);
    t.settle(1);
    const row = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqual(ui.access.Role.option, row.role);
    try std.testing.expectEqual(@as(usize, 1), ringed(&t));
}

test "Left and Right move among the sortable titles shown, and Space or Enter sorts by the one at the keys" {
    var x: Files = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, 600);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("Name", (try atFocus(&t, arena.allocator())).?.label);
    // Past Size, which doesn't sort, to Date: heard as not sorted.
    t.key(.right);
    t.settle(1);
    const date = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("Date", date.label);
    try std.testing.expectEqualStrings("", date.value);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("Kind", (try atFocus(&t, arena.allocator())).?.label);
    // At the end it stays, and the rows' selection doesn't move.
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("Kind", (try atFocus(&t, arena.allocator())).?.label);
    try std.testing.expectEqual(@as(?usize, 0), x.selected);
    t.key(.left);
    t.settle(1);
    // Enter sorts by Date, its own way first, and it is heard so.
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(g_mod.Sort{ .column = 2, .descending = true }, x.sort);
    try std.testing.expectEqual(@as(usize, 1), x.sorted);
    try std.testing.expectEqualStrings("sorted descending", (try atFocus(&t, arena.allocator())).?.value);
    // Space again sorts it the other way, as a shortcut on the Mac or a
    // character elsewhere.
    _ = t.shortcut(.{ .key = ' ' });
    t.settle(1);
    try std.testing.expectEqual(g_mod.Sort{ .column = 2, .descending = false }, x.sort);
    t.typeText(" ");
    t.settle(1);
    try std.testing.expectEqual(g_mod.Sort{ .column = 2, .descending = true }, x.sort);
    try std.testing.expectEqual(@as(usize, 3), x.sorted);
    // A title hidden in a narrow window isn't among them.
    t.resize(400, 300);
    t.settle(1);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("Date", (try atFocus(&t, arena.allocator())).?.label);
}

test "a screen reader's press on the title at the keys sorts by it, and a click leaves the keys at the title clicked" {
    var x: Files = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, 600);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.settle(1);
    t.ctx.input.a11y_press = t.ctx.focusedId();
    t.frame();
    t.ctx.input.a11y_press = 0;
    t.settle(1);
    try std.testing.expectEqual(g_mod.Sort{ .column = 0, .descending = true }, x.sort);
    // A click sorts, and gives the rows the keyboard, as before; back in
    // the header, the keys are at the title clicked.
    try t.clickText("Date");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 2), x.sort.column);
    try std.testing.expectEqual(ui.access.Role.option, (try atFocus(&t, arena.allocator())).?.role);
    t.setMods(.{ .shift = true });
    t.key(.tab);
    t.setMods(.{});
    t.settle(1);
    try std.testing.expectEqualStrings("Date", (try atFocus(&t, arena.allocator())).?.label);
}

test "a grid without sortable columns, or without a sort, has no header stop" {
    for ([_]bool{ false, true }) |sortable| {
        // Columns that don't sort with a sort kept, or that do without.
        var x: Files = .{ .sortable = sortable, .keeps_sort = !sortable };
        var t: ui.Tester = undefined;
        try start(&x, &t, 600);
        defer t.deinit();
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        // Tab goes straight to the rows, and the arrows move them.
        t.key(.tab);
        t.settle(1);
        try std.testing.expectEqual(ui.access.Role.option, (try atFocus(&t, arena.allocator())).?.role);
        try std.testing.expectEqual(@as(usize, 1), t.ctx.last_focusable_ids.items.len);
        t.key(.right);
        t.key(.down);
        t.settle(1);
        try std.testing.expectEqual(@as(?usize, 1), x.selected);
    }
}

/// A grid of columns wider than it, which scroll sideways, the first in
/// place.
const Wide = struct {
    sort: g_mod.Sort = .{},
    selected: ?usize = 0,

    const columns = [_]Column{
        .{ .title = "A", .width = 120, .sortable = true },
        .{ .title = "B", .width = 120, .sortable = true },
        .{ .title = "C", .width = 120, .sortable = true },
        .{ .title = "D", .width = 120, .sortable = true },
        .{ .title = "E", .width = 120, .sortable = true },
    };

    fn view(x: *Wide, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        var g = grid(c, &columns, .{ .count = 3, .sort = &x.sort, .selected = &x.selected, .scroll_x = true, .freeze_first = true });
        while (g.next()) |_| for (columns) |_| {
            g.cell();
            ui.text(c, "-", .{});
        };
        g.end();
    }
};

test "the header's keys scroll the title they reach into view, and back past the frozen one" {
    var x: Wide = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Wide.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.settle(1);
    for (0..4) |_| {
        t.key(.right);
        t.settle(1);
    }
    const e = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("E", e.label);
    try std.testing.expect(e.rect.x >= 0 and e.rect.x + e.rect.w <= 300.5);
    for (0..3) |_| {
        t.key(.left);
        t.settle(1);
    }
    // B, the first past the frozen A, shows whole after it.
    const b = (try atFocus(&t, arena.allocator())).?;
    const a = t.findText("A").?;
    try std.testing.expectEqualStrings("B", b.label);
    try std.testing.expect(b.rect.x >= a.x + a.w and b.rect.x + b.rect.w <= 300.5);
}
