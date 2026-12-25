//! The panel's tests: its look, a status's tint, its card, its title to a
//! screen reader, and folding by click and key.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const buttons = @import("buttons.zig");
const panel = @import("panel.zig").panel;
const parts = @import("parts.zig");
const Options = @import("panel.zig").Options;

const Pane = struct {
    opts: Options = .{ .title = "RETENTION" },
    open: bool = true,
    folds: bool = false,
    box: u32 = 0,
    clicks: usize = 0,

    fn view(x: *Pane, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8).gap(8);
        defer root.end();
        var o = x.opts;
        if (x.folds) o.open = &x.open;
        const p = panel(c, o);
        x.box = p.index;
        if (!x.folds or x.open) {
            ui.text(c, "Keep 10 snapshots", .{});
            if (buttons.button(c, "Prune", .{ .size = .sm }).clicked) x.clicks += 1;
        }
        p.end();
    }
};

fn start(x: *Pane, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Pane.view), .{ .width = 320, .height = 240 });
    t.settle(1);
}

fn elements(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    return list.items;
}

test "a panel is the theme's surface, border and radius, as wide as its parent, its title a heading over what it holds" {
    var x: Pane = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    const n = t.ctx.nodes.items[x.box];
    try std.testing.expectEqual(tk.surface, n.style.background.?);
    try std.testing.expectEqual(tk.border, n.style.border.?);
    try std.testing.expectEqual(@as(f32, 14), n.style.padding.left);
    try std.testing.expectEqual(@as(f32, 284), t.ctx.rects.get(n.id).?.w);
    try std.testing.expect(t.findText("RETENTION").?.y < t.findText("Keep 10 snapshots").?.y);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, &arena);
    try std.testing.expectEqualStrings("RETENTION", list[0].label);
    try std.testing.expect(list[0].header);
    try std.testing.expectEqual(@as(u8, 2), list[0].level);
    // What it holds is reached as it is.
    var prune = false;
    for (list) |e| prune = prune or (e.role == .button and std.mem.eql(u8, e.label, "Prune"));
    try std.testing.expect(prune);
}

test "a panel's title, folding or not, says the level its caption is given" {
    for ([_]bool{ false, true }) |folds| {
        var x: Pane = .{ .folds = folds, .opts = .{ .title = "RETENTION", .caption = .{ .heading_level = 3 } } };
        var t: ui.Tester = undefined;
        try start(&x, &t);
        defer t.deinit();
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const list = try elements(&t, &arena);
        try std.testing.expectEqualStrings("RETENTION", list[0].label);
        try std.testing.expect(list[0].header);
        try std.testing.expectEqual(@as(u8, 3), list[0].level);
    }
}

test "a status tints the border and the caption, and the card goes over the panel's own" {
    var x: Pane = .{ .opts = .{ .title = "DANGER ZONE", .status = .danger, .card = .{ .px = 4, .radius = 0, .width = .{ .px = 100 } } } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    const n = t.ctx.nodes.items[x.box];
    try std.testing.expectEqual(tk.danger.alpha(0.5), n.style.border.?);
    try std.testing.expectEqual(@as(f32, 4), n.style.padding.left);
    try std.testing.expectEqual(@as(f32, 14), n.style.padding.top);
    try std.testing.expectEqual(@as(f32, 0), n.style.radius);
    try std.testing.expectEqual(ui.Length{ .px = 100 }, n.style.width);
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .text => |s| if (std.mem.eql(u8, s.str, "DANGER ZONE")) try std.testing.expectEqual(parts.readable(tk, tk.danger, 0), s.style.color.?),
        else => {},
    };
}

test "a folding panel folds by a click and by the keys, and says whether it is open" {
    var x: Pane = .{ .folds = true };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list = try elements(&t, &arena);
    try std.testing.expectEqual(ui.access.Role.button, list[0].role);
    try std.testing.expectEqualStrings("RETENTION", list[0].label);
    try std.testing.expectEqualStrings("expanded", list[0].value);
    try std.testing.expect(list[0].header);
    try std.testing.expectEqual(@as(u8, 2), list[0].level);
    try t.clickText("RETENTION");
    t.settle(1);
    try std.testing.expect(!x.open);
    try std.testing.expect(!t.hasText("Keep 10 snapshots"));
    list = try elements(&t, &arena);
    try std.testing.expectEqualStrings("collapsed", list[0].value);
    // Tab reaches the head, and Enter and Space flip it.
    t.ctx.focusId(0);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expect(x.open);
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(!x.open);
}

test "two folding panels with the same title in one box fold apart" {
    const T = struct {
        open: [2]bool = .{ true, true },
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(300).gap(8);
            defer root.end();
            for (&x.open) |*open| panel(c, .{ .title = "ADVANCED", .open = open }).end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 320, .height = 240 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual([2]bool{ true, false }, x.open);
}

test "a folding panel's aside cut short shows whole in a tooltip, and its head still folds under the pointer" {
    const aside = "kept for ninety days on every volume";
    var x: Pane = .{ .folds = true, .opts = .{ .title = "RETENTION", .caption = .{ .aside = aside } } };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Pane.view), .{ .width = 320, .height = 240 });
    defer t.deinit();
    x.opts.card.width = .{ .px = 180 };
    t.settle(1);
    try std.testing.expect(!t.hasText(aside));
    const title = t.findText("RETENTION").?;
    t.moveTo(title.x + 4, title.y + title.h / 2);
    t.advance(2);
    try std.testing.expect(t.hasText(aside));
    try t.clickText("RETENTION");
    try std.testing.expect(!x.open);
}
