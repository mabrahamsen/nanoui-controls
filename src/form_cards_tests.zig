//! Tests of a grouped form's cards and its headings: each section's rows
//! in a card, the caller's look on them, a danger heading's tint, and a
//! heading's description.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const form_mod = @import("form.zig");
const form = form_mod.form;

/// A view that draws a form with `opts`, by `draw`.
fn Fixture(comptime draw: fn (f: *form_mod.Form, c: *ui.Context) void) type {
    return struct {
        opts: form_mod.Options = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(400);
            defer root.end();
            var f = form(c, x.opts);
            draw(&f, c);
            f.end();
        }
    };
}

fn start(x: anytype, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, @TypeOf(x.*).view), .{ .width = 420, .height = 400 });
    t.settle(1);
}

/// The lines a form drew between its rows.
fn lines(t: *ui.Tester) usize {
    const border = theme.tokens(&t.ctx).border;
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| {
        const bg = node.style.background orelse continue;
        if (std.meta.eql(bg, border) and t.ctx.rects.get(node.id).?.h == 1) n += 1;
    }
    return n;
}

/// The elements a screen reader hears.
fn elements(t: *ui.Tester, arena: std.mem.Allocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    return list.items;
}

fn grouped(f: *form_mod.Form, _: *ui.Context) void {
    f.property("Before", "any heading", .{});
    f.heading("One", .{});
    f.property("A", "a", .{});
    f.property("B", "b", .{});
    f.heading("Two", .{});
    f.property("C", "c", .{});
}

/// The cards a grouped form drew: boxes in the theme's surface.
fn cards(t: *ui.Tester) [8]ui.Rect {
    const surface = theme.tokens(&t.ctx).surface;
    var out: [8]ui.Rect = @splat(.{});
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| {
        const bg = node.style.background orelse continue;
        if (std.meta.eql(bg, surface) and n < out.len) {
            out[n] = t.ctx.rects.get(node.id).?;
            n += 1;
        }
    }
    return out;
}

fn inside(r: ui.Rect, outer: ui.Rect) bool {
    return r.x >= outer.x and r.y >= outer.y and r.x + r.w <= outer.x + outer.w and r.y + r.h <= outer.y + outer.h;
}

test "grouped, each heading's rows are in a card under it, and rows before any heading in one too" {
    var x: Fixture(grouped) = .{ .opts = .{ .grouped = true, .row_lines = true } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for (0..2) |_| t.frame();
    const box = cards(&t);
    try std.testing.expect(box[2].w > 0 and box[3].w == 0);
    try std.testing.expect(inside(t.findText("any heading").?, box[0]));
    try std.testing.expect(inside(t.findText("a").?, box[1]) and inside(t.findText("b").?, box[1]));
    try std.testing.expect(inside(t.findText("c").?, box[2]));
    // The headings are above their cards, in line with the labels in them.
    const one = t.findText("One").?;
    try std.testing.expect(one.y + one.h <= box[1].y and one.y >= box[0].y + box[0].h);
    try std.testing.expectEqual(t.findText("A").?.x, one.x);
    // A line between A and B only: none under a heading, none across cards.
    try std.testing.expectEqual(@as(usize, 1), lines(&t));
    // The column is still measured, and kept, with its rows in cards.
    const label = t.findText("Before").?;
    try std.testing.expectApproxEqAbs(label.x + label.w + 12, t.findText("any heading").?.x, 1);
}

/// The boxes drawn in `fill`, in order.
fn filled(t: *ui.Tester, fill: ui.Color) [4]ui.Rect {
    var out: [4]ui.Rect = @splat(.{});
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| {
        const bg = node.style.background orelse continue;
        if (std.meta.eql(bg, fill) and n < out.len) {
            out[n] = t.ctx.rects.get(node.id).?;
            n += 1;
        }
    }
    return out;
}

test "grouped, the cards take the caller's look, and the headings keep in line with the labels in them" {
    const fill: ui.Color = .hex(0x203040);
    var x: Fixture(grouped) = .{ .opts = .{ .grouped = true, .card = .{ .px = 24, .fill = fill } } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for (0..2) |_| t.frame();
    const box = filled(&t, fill);
    try std.testing.expect(box[2].w > 0 and box[3].w == 0);
    try std.testing.expect(inside(t.findText("a").?, box[1]));
    const label = t.findText("A").?;
    try std.testing.expectApproxEqAbs(box[1].x + 24, label.x, 0.5);
    try std.testing.expectEqual(label.x, t.findText("One").?.x);
    // The card's corners, where it leaves them, are the theme's.
    for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (std.meta.eql(bg, fill)) {
        try std.testing.expectEqual(theme.tokens(&t.ctx).radius, node.style.radius);
    };
}

fn dangerous(f: *form_mod.Form, _: *ui.Context) void {
    f.heading("Danger zone", .{ .status = .danger });
    f.property("Erase", "everything", .{});
}

test "a danger heading tints its card's border, and the caller's border goes over the tint" {
    var x: Fixture(dangerous) = .{ .opts = .{ .grouped = true } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    const tint = theme.statusColor(tk, .danger).alpha(0.5);
    var found = false;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, tint)) {
        found = true;
    };
    try std.testing.expect(found);
    const mine: ui.Color = .hex(0x00ff00);
    x.opts.card = .{ .border = mine };
    t.settle(1);
    found = false;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| {
        try std.testing.expect(!std.meta.eql(b, tint));
        if (std.meta.eql(b, mine)) found = true;
    };
    try std.testing.expect(found);
}

fn described(f: *form_mod.Form, _: *ui.Context) void {
    f.heading("Backups", .{ .description = "How often, and how many to keep." });
    f.property("Every", "Day", .{});
}

test "a heading's description sits under its title, and a screen reader hears both" {
    var x: Fixture(described) = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const title = t.findText("Backups").?;
    const description = t.findText("How often, and how many to keep.").?;
    try std.testing.expect(description.y >= title.y + title.h);
    try std.testing.expect(t.findText("Every").?.y > description.y);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    try std.testing.expect(list[0].header and std.mem.eql(u8, list[0].label, "Backups"));
    try std.testing.expectEqualStrings("How often, and how many to keep.", list[1].label);
    try std.testing.expect(!list[1].header);
}
