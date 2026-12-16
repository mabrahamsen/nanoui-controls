const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const tips = @import("tooltip.zig");
const parts = @import("parts.zig");

/// A box `w` by 20 at `x`, `y` with a tooltip, and a button above it the
/// tooltip covers.
const Page = struct {
    x: f32 = 100,
    y: f32 = 60,
    w: f32 = 60,
    text: []const u8 = "Saved at 10:42",
    opts: tips.Options = .{},
    pressed: usize = 0,
    fn view(p: *Page, c: *ui.Context) void {
        const under = ui.div(c).fixed().offset(p.x - 40, p.y - 30).w(p.w + 80).h(26);
        const hit = c.interact(under.index, .{});
        under.end();
        if (hit.clicked) p.pressed += 1;
        const box = ui.div(c).fixed().offset(p.x, p.y).w(p.w).h(20);
        box.end();
        tips.show(c, parts.still(c, box), p.text, p.opts);
    }
};

fn open(t: *ui.Tester, p: *Page, size: [2]f32) !void {
    try t.init(std.testing.allocator, .init(p, Page.view), .{ .width = size[0], .height = size[1] });
    t.settle(1);
}

test "a tooltip shows once the pointer has rested, and goes when it leaves" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 400, 200 });
    defer t.deinit();
    t.moveTo(110, 70);
    t.frame();
    try std.testing.expect(!t.hasText(p.text));
    // It asks for the frame it shows in, not every frame until then.
    try std.testing.expect(t.ctx.frame_in != null and t.ctx.frame_in.? > 0.4);
    try std.testing.expect(!t.ctx.animating);
    t.advance(0.6);
    try std.testing.expect(t.hasText(p.text));
    t.moveTo(300, 150);
    t.settle(1);
    try std.testing.expect(!t.hasText(p.text));
}

test "a chart's tooltip shows at once" {
    var p: Page = .{ .opts = .{ .delay = 0 } };
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 400, 200 });
    defer t.deinit();
    t.moveTo(110, 70);
    t.frame();
    try std.testing.expect(t.hasText(p.text));
}

test "a press hides a tooltip, and it shows again once the pointer rests after" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 400, 200 });
    defer t.deinit();
    t.moveTo(110, 70);
    t.advance(0.6);
    try std.testing.expect(t.hasText(p.text));
    t.down(110, 70);
    try std.testing.expect(!t.hasText(p.text));
    t.up();
    t.frame();
    try std.testing.expect(!t.hasText(p.text));
    t.advance(0.6);
    try std.testing.expect(t.hasText(p.text));
}

test "a tooltip goes above, or right, beside what it explains, its words centered" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 400, 200 });
    defer t.deinit();
    t.moveTo(110, 70);
    t.advance(0.6);
    const r = t.findText(p.text).?;
    try std.testing.expect(r.y + r.h <= 60 - 6);
    try std.testing.expectApproxEqAbs(130, r.x + r.w / 2, 1);
    p.opts.placement = .right;
    t.advance(0.2);
    const s = t.findText(p.text).?;
    try std.testing.expect(s.x >= 160 + 6);
    try std.testing.expectApproxEqAbs(70, s.y + s.h / 2, 1);
}

test "a tooltip is kept in the window, turned to the other side where it has no room" {
    const window: ui.Size = .{ .w = 300, .h = 200 };
    const size: ui.Size = .{ .w = 80, .h = 24 };
    // At the top: below.
    try std.testing.expectEqual(@as(f32, 30 + 6), tips.place(.{ .x = 100, .y = 10, .w = 40, .h = 20 }, size, window, .top).y);
    // Above with too little room for its margin: below too.
    try std.testing.expectEqual(@as(f32, 54 + 6), tips.place(.{ .x = 100, .y = 34, .w = 40, .h = 20 }, size, window, .top).y);
    // At the right edge: to the left.
    try std.testing.expectEqual(@as(f32, 250 - 6 - 80), tips.place(.{ .x = 250, .y = 80, .w = 40, .h = 20 }, size, window, .right).x);
    // At the left edge, above: kept 6 points in.
    try std.testing.expectEqual(@as(f32, 6), tips.place(.{ .x = 0, .y = 80, .w = 20, .h = 20 }, size, window, .top).x);
    // Wider than the window: at its left.
    try std.testing.expectEqual(@as(f32, 6), tips.place(.{ .x = 100, .y = 80, .w = 20, .h = 20 }, .{ .w = 400, .h = 24 }, window, .top).x);
}

test "a tooltip takes no clicks from what it covers, and a screen reader doesn't hear it" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 400, 200 });
    defer t.deinit();
    t.moveTo(110, 70);
    t.advance(0.6);
    const r = t.findText(p.text).?;
    for (t.ctx.nodes.items) |n| if (n.rect.contains(.{ .x = r.x + 2, .y = r.y + 2 }) and n.interactive) {
        // Only the button under it takes the pointer there.
        try std.testing.expect(n.rect.w == p.w + 80);
    };
    t.click(r.x + r.w / 2, r.y + r.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), p.pressed);
    t.moveTo(110, 70);
    t.advance(0.6);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    for (list.items) |e| try std.testing.expect(std.mem.indexOf(u8, e.label, p.text) == null);
}

test "a long tooltip wraps inside the window, its last words in it, and a short one is one line" {
    var p: Page = .{ .x = 150, .w = 60, .text = "Needs a cloud account, which you can add in Settings under Accounts, before backups can go to it" };
    var t: ui.Tester = undefined;
    try open(&t, &p, .{ 265, 200 });
    defer t.deinit();
    t.moveTo(160, 70);
    t.advance(0.6);
    const r = t.findText(p.text).?;
    const line = t.ctx.text.lineHeight(.{ .size = 11.5 });
    try std.testing.expect(r.x >= 6 + 8 - 0.5);
    try std.testing.expect(r.x + r.w <= 265 - 6 - 8 + 0.5);
    try std.testing.expect(r.h > 2 * line);
    // Its box holds every line, turned below what it explains, as above
    // it leaves too little room.
    for (t.ctx.nodes.items) |n| if (n.style.layer == 30) {
        try std.testing.expect(n.rect.y >= 80 + 6 - 0.5);
        try std.testing.expect(n.rect.y + n.rect.h <= 200 - 6 + 0.5);
        try std.testing.expect(n.rect.h >= r.h + 8 - 0.5);
    };
    p.text = "Saved";
    t.advance(0.2);
    try std.testing.expect(t.findText("Saved").?.h < 1.5 * line);
}

test "Escape dismisses a hint and still reaches the dialog around it" {
    const Dialog = struct {
        escaped: bool = false,
        fn view(d: *@This(), c: *ui.Context) void {
            const box = ui.div(c).w(200).h(100);
            defer box.end();
            const it = @import("buttons.zig").button(c, "Retry", .{});
            tips.hint(c, it, "Try again", .{});
            if (c.input.key == .escape) d.escaped = true;
        }
    };
    var d: Dialog = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&d, Dialog.view), .{ .width = 300, .height = 180 });
    defer t.deinit();
    t.settle(1);
    const r = t.findText("Retry").?;
    t.moveTo(r.x + 2, r.y + 2);
    t.advance(0.6);
    try std.testing.expect(t.hasText("Try again"));
    t.key(.escape);
    try std.testing.expect(d.escaped);
    try std.testing.expect(!t.hasText("Try again"));
    t.advance(0.6);
    try std.testing.expect(!t.hasText("Try again"));
    try std.testing.expect(t.ctx.wants_moves);
    t.moveTo(r.x + 3, r.y + 2);
    t.advance(0.6);
    try std.testing.expect(t.hasText("Try again"));
}
