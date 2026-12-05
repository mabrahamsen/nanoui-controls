//! The grid's tests of the first column shown, whatever its number: a
//! group's rows step in by it and a heading's title goes in it, and of
//! `cell` on a hidden column.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const g_mod = @import("grid.zig");
const grid = g_mod.grid;
const Column = g_mod.Column;
const Groups = @import("grid_groups.zig").Groups;
const Group = @import("grid_groups.zig").Group;

/// A group of two runs under a heading whose title is in a cell, its
/// total in the column after; the columns in an order of the caller's,
/// some hidden, their cells opened with `cell`.
const Runs = struct {
    open: [1]bool = .{true},
    order: [3]usize = .{ 0, 1, 2 },
    hidden: [3]bool = .{ false, false, false },
    /// The heading's title in a cell, and its total in the column whose
    /// number is `total`.
    cells: bool = true,
    total: usize = 1,

    const columns = [_]Column{
        .{ .title = "Name", .width = 120 },
        .{ .title = "Took", .width = 80 },
        .{ .title = "Kind", .width = 80 },
    };
    const groups = [_]Group{.{ .size = 2 }};

    fn view(x: *Runs, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        const gs = Groups.init(c, &groups, &x.open, .{});
        var g = grid(c, &columns, .{ .count = gs.count(), .groups = gs, .order = &x.order, .hidden = &x.hidden, .fade_in = false });
        while (g.next()) |row| switch (gs.at(row.index)) {
            .heading => {
                g.heading(.{ .title = "builds", .cells = x.cells });
                if (x.cells and g.cellAt(x.total)) ui.text(c, "total", .{});
            },
            .row => |r| {
                g.cell();
                ui.text(c, c.print("name {d}", .{r.index}), .{});
                g.cell();
                ui.text(c, c.print("took {d}", .{r.index}), .{});
                g.cell();
                ui.text(c, c.print("kind {d}", .{r.index}), .{});
            },
        };
        g.end();
    }
};

fn start(x: *Runs, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Runs.view), .{ .width = 500, .height = 300 });
    t.settle(1);
}

/// Where the grid's padding puts the first column's cells.
const pad = 10;

test "a group's rows step in in the first column shown, whatever its number" {
    var x: Runs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    // In the columns' own order, Name steps in.
    try std.testing.expectApproxEqAbs(@as(f32, pad + 18), t.findText("name 0").?.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 120 + 10), t.findText("took 0").?.x, 0.5);
    // Took dragged to the front: it steps in, and Name doesn't.
    x.order = .{ 1, 0, 2 };
    t.settle(1);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 18), t.findText("took 0").?.x, 0.5);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 80 + 10), t.findText("name 0").?.x, 0.5);
    // Back in order, Name hidden: Took is the first shown, and steps in.
    x.order = .{ 0, 1, 2 };
    x.hidden = .{ true, false, false };
    t.settle(1);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 18), t.findText("took 0").?.x, 0.5);
}

test "a heading's title goes in the first column shown, and its totals in the others" {
    var x: Runs = .{ .order = .{ 1, 0, 2 }, .total = 0 };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    // The title in Took's cell, at the front; the total in Name's, after it.
    const title = t.findText("builds").?;
    try std.testing.expect(title.x > pad and title.x < pad + 80);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 80 + 10), t.findText("total").?.x, 0.5);
    // A heading across the row starts where the first column does.
    x.cells = false;
    t.settle(1);
    const across = t.findText("builds").?;
    try std.testing.expectApproxEqAbs(title.x, across.x, 0.5);
}

test "the title's column takes no total: cellAt skips it" {
    var x: Runs = .{ .total = 0 };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try std.testing.expect(t.hasText("builds"));
    try std.testing.expect(!t.hasText("total"));
}

test "cell on a hidden column draws nothing there, and a screen reader doesn't hear it" {
    var x: Runs = .{ .hidden = .{ false, true, false } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    // Kind goes where Took would have: the hidden column takes no room.
    try std.testing.expectApproxEqAbs(@as(f32, pad + 120 + 10), t.findText("kind 0").?.x, 0.5);
    // Took's text is laid out in a box of no size, unseen.
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |s| if (std.mem.eql(u8, s.str, "took 0")) {
            const box = t.ctx.nodes.items[n.parent];
            try std.testing.expect(box.style.clip and box.style.opacity == 0 and box.rect.w == 0);
        },
        else => {},
    };
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var heard_kind = false;
    for (list.items) |e| {
        try std.testing.expect(std.mem.indexOf(u8, e.label, "took") == null);
        if (std.mem.indexOf(u8, e.label, "kind 0") != null) heard_kind = true;
    }
    try std.testing.expect(heard_kind);
    // Columns hiding as the app runs: no panic.
    x.hidden = .{ true, false, true };
    t.settle(1);
    try std.testing.expectApproxEqAbs(@as(f32, pad + 18), t.findText("took 0").?.x, 0.5);
}
