//! The grid's tests of where the keyboard is: the row at the keys as a
//! screen reader hears it, its ring, the keyboard kept as boxes before
//! the grid come and go, and the color each row is drawn in.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const g_mod = @import("grid.zig");
const grid = g_mod.grid;
const Column = g_mod.Column;
const focus = @import("focus.zig");
const parts = @import("parts.zig");

/// A long list of cities under a notice that comes and goes, keyed
/// where the notice would move it.
const Cities = struct {
    selected: ?usize = 2,
    notice: bool = false,
    card: bool = false,
    /// `c.focusNext` before the grid in the first frame.
    start_focused: bool = false,
    started: bool = false,
    first: usize = 0,
    tints: [64]ui.Color = undefined,

    const columns = [_]Column{ .{ .title = "City" }, .{ .title = "Note" } };

    fn view(x: *Cities, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        if (x.notice) ui.text(c, "Offline", .{});
        ui.key(c, "cities");
        if (x.start_focused and !x.started) c.focusNext(false);
        x.started = true;
        var g = grid(c, &columns, .{ .count = 1204, .selected = &x.selected, .label = "Cities", .lines_per_row = 2, .card = if (x.card) .{} else null });
        x.first = g.first;
        while (g.next()) |row| {
            if (row.index < x.tints.len) x.tints[row.index] = row.tint;
            g.cell();
            g.twoLines(c.print("city {d}", .{row.index}), c.print("note {d}", .{row.index}), .{});
            g.cell();
            ui.text(c, "-", .{});
        }
        g.end();
    }
};

fn start(x: *Cities, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Cities.view), .{ .width = 400, .height = 300 });
    t.settle(1);
}

/// The element a screen reader finds where the keyboard is.
pub fn atFocus(t: *ui.Tester, arena: std.mem.Allocator) !?ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    for (list.items) |e| if (e.id == t.ctx.focusedId()) return e;
    return null;
}

/// What a screen reader walks, by role and name, in order.
fn walk(t: *ui.Tester, arena: std.mem.Allocator) ![]const u8 {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    var out: std.ArrayList(u8) = .empty;
    for (list.items) |e| try out.print(arena, "{t} {s} {}\n", .{ e.role, e.label, e.selected });
    return out.items;
}

test "a screen reader hears the row at the keys as Tab arrives and as the arrows move, with its place" {
    var x: Cities = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const before = try walk(&t, arena.allocator());
    t.key(.tab);
    t.settle(1);
    const row = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqual(ui.access.Role.option, row.role);
    try std.testing.expectEqualStrings("city 2, note 2, -", row.label);
    try std.testing.expect(row.selected);
    try std.testing.expectEqual(@as(u32, 3), row.position);
    try std.testing.expectEqual(@as(u32, 1204), row.set_size);
    // The order walked is the same.
    try std.testing.expectEqualStrings(before, try walk(&t, arena.allocator()));
    const was = t.ctx.focusedId();
    t.key(.down);
    t.settle(1);
    // Another id has the keyboard: the next row, heard.
    try std.testing.expect(t.ctx.focusedId() != was);
    const next = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("city 3, note 3, -", next.label);
    try std.testing.expectEqual(@as(u32, 4), next.position);
    try std.testing.expect(next.selected);
    // The keys still work, from there.
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 4), x.selected);
}

test "the grid rings the selected row while it has the keyboard, and with none the first in view, which Down selects" {
    var x: Cities = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const ring = focus.ring(&t.ctx);
    try std.testing.expectEqual(@as(usize, 0), ringed(&t, ring));
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), ringed(&t, ring));
    try std.testing.expect(ringedAt(&t, ring).? == (try atFocus(&t, arena.allocator())).?.rect.y);
    // None selected, scrolled down: the first row in view is ringed.
    x.selected = null;
    t.scroll(200, 200, -400);
    t.settle(1);
    try std.testing.expect(x.first > 0);
    try std.testing.expectEqual(@as(usize, 1), ringed(&t, ring));
    const first = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings(t.ctx.print("city {d}, note {d}, -", .{ x.first, x.first }), first.label);
    try std.testing.expect(!first.selected);
    const in_view = x.first;
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, in_view), x.selected);
}

/// How many boxes are edged in the ring's color.
fn ringed(t: *ui.Tester, ring: ui.Color) usize {
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, ring)) {
        n += 1;
    };
    return n;
}

/// The top of the box edged in the ring's color.
fn ringedAt(t: *ui.Tester, ring: ui.Color) ?f32 {
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, ring)) {
        return t.ctx.rects.get(node.id).?.y;
    };
    return null;
}

test "a grid keyed by the caller keeps the keyboard and its row as a box before it comes and goes" {
    var x: Cities = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.key(.tab);
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 3), x.selected);
    x.notice = true;
    t.settle(1);
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 4), x.selected);
    x.notice = false;
    t.settle(1);
    t.key(.up);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 3), x.selected);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("city 3, note 3, -", (try atFocus(&t, arena.allocator())).?.label);
}

test "c.focusNext just before a keyed grid in a card gives it the keyboard" {
    var x: Cities = .{ .card = true, .start_focused = true };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 3), x.selected);
}

test "each row says the color it is drawn in, and a selected or hovered row's details read on it at 4.5:1" {
    var x: Cities = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        t.theme = th;
        t.ctx.focusId(0);
        t.moveTo(390, 290);
        t.settle(1);
        const tk = theme.tokens(&t.ctx);
        // Plain, the theme's background; selected and grey without the
        // keyboard, the selection over it.
        try std.testing.expectEqual(tk.background, x.tints[0]);
        try std.testing.expectEqual(parts.over(tk.background, tk.muted.alpha(0.2)), x.tints[2]);
        try expectReads(&t, "note 2", x.tints[2]);
        // In the accent with the keyboard, and hovered.
        t.key(.tab);
        t.settle(1);
        try std.testing.expectEqual(parts.over(tk.background, tk.primary.alpha(0.18)), x.tints[2]);
        try expectReads(&t, "note 2", x.tints[2]);
        const r = t.findText("city 2").?;
        t.moveTo(r.x + 2, r.y + 2);
        t.settle(1);
        try std.testing.expectEqual(parts.over(tk.background, tk.primary.alpha(0.26)), x.tints[2]);
        try expectReads(&t, "note 2", x.tints[2]);
        const plain = t.findText("city 1").?;
        t.moveTo(plain.x + 2, plain.y + 2);
        t.settle(1);
        try expectReads(&t, "note 1", x.tints[1]);
    }
}

/// `text` is drawn in a color that reads on `under` at 4.5:1.
fn expectReads(t: *ui.Tester, text: []const u8, under: ui.Color) !void {
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .text => |tx| if (std.mem.eql(u8, tx.str, text)) {
            return std.testing.expect(parts.contrast(tx.style.color.?, under) >= parts.text_contrast);
        },
        else => {},
    };
    return error.NoText;
}
