//! The legend's tests of a fitted width, and a swatch on its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const design = @import("design.zig");
const chart = @import("chart.zig");
const shared = @import("chart_tests.zig");
const heights = shared.heights;
const red = shared.red;
const blue = shared.blue;
const legend_mod = @import("legend.zig");

/// A fitted legend beside a title, in a box `width` wide.
const Fitted = struct {
    width: f32 = 400,
    box: u32 = 0,

    fn view(x: *Fitted, c: *ui.Context) void {
        const root = ui.div(c).column().w(x.width);
        defer root.end();
        var l = legend_mod.legend(c, .{ .width = .fit });
        x.box = l.box.index;
        l.item(blue, "Read");
        l.item(red, "Write");
        l.item(blue, "Other things");
        l.end();
        legend_mod.swatch(c, red, .{ .shape = .dot });
        legend_mod.swatch(c, red, .{ .shape = .line });
    }
};

test "a fitted legend is as wide as its items, and still wraps where its parent ends" {
    var x: Fitted = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Fitted.view), .{ .width = 500, .height = 300 });
    defer t.deinit();
    t.settle(1);
    const r = t.ctx.rects.get(t.ctx.node(x.box).id).?;
    try std.testing.expect(r.w < 300);
    try std.testing.expectApproxEqAbs(t.findText("Read").?.y, t.findText("Other things").?.y, 0.5);
    // It wraps in the frame its parent narrows in.
    x.width = 120;
    t.frame();
    try std.testing.expect(t.findText("Other things").?.y > t.findText("Read").?.y);
}

test "in its first frame, a legend wraps at its parent's width, not the window's" {
    var x: Fitted = .{ .width = 120 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Fitted.view), .{ .width = 500, .height = 300 });
    defer t.deinit();
    try std.testing.expect(t.findText("Other things").?.y > t.findText("Read").?.y);
    const r = t.findText("Other things").?;
    try std.testing.expect(r.x + r.w <= 120.5);
}

test "a swatch on its own is a dot or a line, as a legend draws one" {
    var x: Fitted = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Fitted.view), .{ .width = 500, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var reds: [4]f32 = undefined;
    const h = heights(&t, red, &reds);
    // The legend's square, then the dot as tall, then the line thinner.
    try std.testing.expectEqual(@as(usize, 3), h.len);
    try std.testing.expectEqual(h[0], h[1]);
    try std.testing.expect(h[2] < h[1]);
}

test "a legend's items can be lines, for a line chart's series" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(300);
            defer root.end();
            var l = legend_mod.legend(c, .{ .shape = .line });
            l.item(red, "Read");
            l.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    t.settle(1);
    for (t.ctx.nodes.items) |node| if (node.style.background) |b| if (std.meta.eql(b, red)) {
        const r = t.ctx.rects.get(node.id).?;
        try std.testing.expect(r.w > r.h * 2);
    };
}

test "a label longer than the legend is cut short on a line of its own, keeps its detail, shows whole in a tooltip and is said whole" {
    const long = "Compressed memory held for apps that are asleep";
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(160);
            defer root.end();
            var l = legend_mod.legend(c, .{});
            l.item(blue, "App");
            l.itemDetail(red, long, "▲4.2");
            l.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(2);
    try std.testing.expect(!t.hasText(long));
    // On the line after "App", its detail kept, all within the legend.
    const app = t.findText("App").?;
    const detail = t.findText("▲4.2").?;
    try std.testing.expect(detail.y > app.y + app.h - 0.5);
    try std.testing.expect(detail.x + detail.w <= 160.5);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var said = false;
    for (list.items) |e| said = said or (std.mem.eql(u8, e.label, long) and std.mem.eql(u8, e.value, "▲4.2"));
    try std.testing.expect(said);
    t.moveTo(detail.x - 20, detail.y + detail.h / 2);
    t.advance(2);
    try std.testing.expect(t.hasText(long ++ " ▲4.2"));
}

test "a legend's labels and swatches take text_size in points over size" {
    const Sized = struct {
        text_size: ?f32 = null,
        fn view(x: *@This(), c: *ui.Context) void {
            var l = legend_mod.legend(c, .{ .text_size = x.text_size });
            l.itemDetail(red, "Read", "▲4");
            l.end();
            legend_mod.swatch(c, blue, .{ .text_size = x.text_size });
        }
    };
    var squares: [2][2]f32 = undefined;
    var labels: [2]f32 = undefined;
    for ([_]?f32{ null, 15 }, 0..) |size, n| {
        var x: Sized = .{ .text_size = size };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Sized.view), .{ .width = 400, .height = 200 });
        defer t.deinit();
        t.settle(1);
        var reds: [2]f32 = undefined;
        var blues: [2]f32 = undefined;
        squares[n] = .{ heights(&t, red, &reds)[0], heights(&t, blue, &blues)[0] };
        for (t.ctx.nodes.items) |node| switch (node.content) {
            .text => |tx| if (std.mem.eql(u8, tx.str, "Read")) {
                labels[n] = tx.style.size;
            },
            else => {},
        };
    }
    // `.xs` by default, then 15 points, the swatches going with it, the
    // one on its own as the legend's.
    try std.testing.expectEqual(design.text(.xs), labels[0]);
    try std.testing.expectEqual(@as(f32, 15), labels[1]);
    try std.testing.expectEqual(@round(15 * 0.72), squares[1][0]);
    try std.testing.expect(squares[1][0] > squares[0][0]);
    try std.testing.expectEqual(squares[1][0], squares[1][1]);
}

test "a legend's detail is drawn in its labels' color, unfaded, a point smaller" {
    const T = struct {
        color: ?ui.Color = null,
        fn view(x: *@This(), c: *ui.Context) void {
            var l = legend_mod.legend(c, .{ .color = x.color });
            l.itemDetail(red, "Read", "▲4");
            l.end();
        }
    };
    for ([_]?ui.Color{ null, .hex(0x334155) }) |color| {
        var x: T = .{ .color = color };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 200 });
        defer t.deinit();
        t.settle(1);
        var label: ?ui.Color = null;
        var detail: ?ui.Color = null;
        var sizes: [2]f32 = undefined;
        for (t.ctx.nodes.items) |node| switch (node.content) {
            .text => |tx| if (std.mem.eql(u8, tx.str, "Read")) {
                label = tx.color;
                sizes[0] = tx.style.size;
            } else if (std.mem.eql(u8, tx.str, "▲4")) {
                detail = tx.color;
                sizes[1] = tx.style.size;
            },
            else => {},
        };
        // The theme's muted text, or the caller's color, for both.
        const want = color orelse theme.tokens(&t.ctx).muted;
        try std.testing.expectEqual(want, label.?);
        try std.testing.expectEqual(want, detail.?);
        try std.testing.expectEqual(sizes[0] - 1, sizes[1]);
    }
}

test "a screen reader hears a legend's items as a list by its label" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            var l = legend_mod.legend(c, .{ .label = "Memory" });
            l.item(red, "App 9.6 GB");
            l.itemDetail(blue, "Wired 2.7 GB", "▲4.2");
            l.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var out: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &out);
    // The list, and in it each label and the detail after its label.
    try std.testing.expectEqual(@as(usize, 4), out.items.len);
    const memory = out.items[0];
    try std.testing.expectEqual(ui.access.Role.list, memory.role);
    try std.testing.expectEqualStrings("Memory", memory.label);
    for (out.items[1..]) |e| try std.testing.expectEqual(memory.id, e.container);
    try std.testing.expectEqualStrings("App 9.6 GB", out.items[1].label);
    try std.testing.expectEqualStrings("Wired 2.7 GB", out.items[2].label);
    try std.testing.expectEqualStrings("▲4.2", out.items[3].label);
}
