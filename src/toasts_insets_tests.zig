//! The toasts' tests of what they leave alone: the room kept clear at the
//! window's edges, and a toast that stays as more come.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const measure = @import("measure.zig");
const toast_mod = @import("toasts.zig");
const Toasts = toast_mod.Toasts;
const max = toast_mod.max;

/// A page over a footer whose buttons wrap, and the toasts over both,
/// kept clear of the footer by its own height.
const Page = struct {
    list: Toasts = .{},
    corner: toast_mod.Corner = .bottom_right,
    scale: f32 = 1,
    clear: bool = true,
    footer: f32 = 0,
    saved: usize = 0,
    reverted: usize = 0,

    fn view(x: *Page, c: *ui.Context) void {
        const page = ui.div(c).column().sizeFull();
        defer page.end();
        ui.div(c).grow().wFull().end();
        {
            const foot = ui.div(c).row().wrapRows(8).wFull().gap(8).p(8);
            defer foot.end();
            x.footer = if (measure.lastSize(c, foot.index)) |s| s.h else 0;
            if (buttons.button(c, "Save the policy", .{ .scale = x.scale }).clicked) x.saved += 1;
            if (buttons.button(c, "Revert the policy", .{ .scale = x.scale }).clicked) x.reverted += 1;
        }
        _ = toast_mod.toasts(c, &x.list, .{ .corner = x.corner, .scale = x.scale, .insets = if (x.clear) .{ .bottom = x.footer } else .{} });
    }
};

/// The toasts drawn and seen, top to bottom, as the last frame laid them
/// out.
fn boxes(t: *ui.Tester, out: *[max]ui.Rect) []const ui.Rect {
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.shadow != null and node.style.background != null and node.style.opacity > 0.9 and node.rect.w > 150 and n < max) {
        out[n] = node.rect;
        n += 1;
    };
    return out[0..n];
}

test "a footer given as an inset is read and clicked under a toast that stays, as its buttons wrap and at another scale" {
    var x: Page = .{};
    _ = x.list.show("The server didn't answer, so the policy wasn't saved.", .{ .status = .danger, .title = "Not saved", .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Page.view), .{ .width = 420, .height = 360 });
    defer t.deinit();
    var one_line: f32 = 0;
    for ([_]struct { w: f32, scale: f32 }{ .{ .w = 420, .scale = 1 }, .{ .w = 200, .scale = 1 }, .{ .w = 420, .scale = 1.5 } }, 1..) |size, n| {
        errdefer std.debug.print("{d} wide at {d}\n", .{ size.w, size.scale });
        x.scale = size.scale;
        t.resize(size.w, 360);
        t.settle(1);
        t.advance(1);
        t.settle(1);
        if (n == 1) one_line = x.footer else if (n == 2) try std.testing.expect(x.footer > one_line + 10);
        var buf: [max]ui.Rect = undefined;
        const drawn = boxes(&t, &buf);
        try std.testing.expectEqual(@as(usize, 1), drawn.len);
        // Its margin over the footer, whole in the window.
        try std.testing.expectApproxEqAbs(360 - x.footer - 16 * size.scale, drawn[0].y + drawn[0].h, 0.6);
        try std.testing.expect(drawn[0].y >= 0);
        try t.clickText("Save the policy");
        t.settle(1);
        try t.clickText("Revert the policy");
        t.settle(1);
        try std.testing.expectEqual(n, x.saved);
        try std.testing.expectEqual(n, x.reverted);
        try std.testing.expectEqual(@as(usize, 1), x.list.n);
    }
}

test "an inset moves the toasts from its own edge alone, without narrowing them, and none leaves them where they were" {
    var x: Page = .{ .clear = false };
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Page.view), .{ .width = 360, .height = 360 });
    defer t.deinit();
    t.settle(1);
    t.advance(1);
    var buf: [max]ui.Rect = undefined;
    const bare = boxes(&t, &buf)[0];
    try std.testing.expectApproxEqAbs(360 - 16, bare.y + bare.h, 0.6);
    x.clear = true;
    t.settle(1);
    t.advance(1);
    const clear = boxes(&t, &buf)[0];
    try std.testing.expectApproxEqAbs(bare.y - x.footer, clear.y, 0.6);
    try std.testing.expectApproxEqAbs(bare.x, clear.x, 0.6);
    try std.testing.expectApproxEqAbs(bare.w, clear.w, 0.6);
    // At the top, the footer is far: nothing moves.
    x.corner = .top_right;
    t.settle(1);
    t.advance(1);
    try std.testing.expectApproxEqAbs(16, boxes(&t, &buf)[0].y, 0.6);
}

test "insets at the sides center and narrow the toasts between them" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toast_mod.toasts(c, &x.list, .{ .corner = .top_center, .insets = .{ .left = 200, .top = 40 } });
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 800, .height = 300 });
    defer t.deinit();
    t.settle(1);
    t.advance(1);
    var buf: [max]ui.Rect = undefined;
    const wide = boxes(&t, &buf)[0];
    try std.testing.expectApproxEqAbs(500, wide.x + wide.w / 2, 0.6);
    try std.testing.expectApproxEqAbs(56, wide.y, 0.6);
    t.resize(480, 300);
    t.settle(1);
    t.advance(1);
    const narrow = boxes(&t, &buf)[0];
    try std.testing.expectApproxEqAbs(216, narrow.x, 0.6);
    try std.testing.expectApproxEqAbs(480 - 16, narrow.x + narrow.w, 0.6);
}

test "a toast without room over an inset waits, unsaid and its time not running, and is said after the one before it" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toast_mod.toasts(c, &x.list, .{ .insets = .{ .bottom = 200 } });
        }
    };
    var x: T = .{};
    const first = x.list.show("The first message", .{ .seconds = 0 });
    _ = x.list.show("The second message", .{ .seconds = 2 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 500, .height = 280 });
    defer t.deinit();
    t.settle(1);
    t.advance(3);
    t.settle(1);
    var buf: [max]ui.Rect = undefined;
    try std.testing.expectEqual(@as(usize, 1), boxes(&t, &buf).len);
    try std.testing.expectEqual(@as(usize, 2), x.list.n);
    try std.testing.expect(x.list.items()[0].announced and !x.list.items()[1].announced);
    try std.testing.expectEqual(@as(f32, 2), x.list.items()[1].left);
    x.list.close(first);
    t.settle(1);
    t.advance(1);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.list.n);
    try std.testing.expect(x.list.items()[0].announced);
}

test "one more than max pushes out one leaving, else the oldest whose time runs out, else the oldest" {
    var list: Toasts = .{};
    var buf: [16]u8 = undefined;
    const failed = list.show("Backup failed", .{ .status = .danger, .seconds = 0 });
    var ids: [max - 1]u32 = undefined;
    for (&ids, 0..) |*id, i| id.* = list.show(try std.fmt.bufPrint(&buf, "Saved {d}", .{i}), .{});
    // The oldest that goes by itself, not the failure before it.
    _ = list.show("Saved again", .{});
    try std.testing.expectEqual(failed, list.items()[0].id);
    try std.testing.expectEqual(ids[1], list.items()[1].id);
    // One leaving already, though older ones run out.
    list.close(ids[3]);
    _ = list.show("Saved once more", .{});
    try std.testing.expectEqual(@as(usize, max), list.n);
    try std.testing.expectEqual(ids[1], list.items()[1].id);
    for (list.items()) |x| try std.testing.expect(x.id != ids[3]);
    // All of them staying: the oldest.
    var stay: Toasts = .{};
    const oldest = stay.show("Failed", .{ .seconds = 0 });
    for (0..max) |i| _ = stay.show(try std.fmt.bufPrint(&buf, "Failed {d}", .{i}), .{ .seconds = 0 });
    try std.testing.expectEqual(@as(usize, max), stay.n);
    for (stay.items()) |x| try std.testing.expect(x.id != oldest);
}
