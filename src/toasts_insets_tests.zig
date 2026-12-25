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

const long = "Check the folder for enough free space before saving the results of this operation.";

/// Toasts alone in a window, with options that change.
const Alone = struct {
    list: Toasts = .{},
    opts: toast_mod.Options = .{ .insets = .{ .bottom = 130 } },
    still: bool = false,

    fn view(x: *Alone, c: *ui.Context) void {
        c.reduced_motion = x.still;
        ui.div(c).sizeFull().end();
        _ = toast_mod.toasts(c, &x.list, x.opts);
    }
};

test "a toast that waits shows, and is said, once a change of width, text or scale lets it fit" {
    const bottom: ui.Edges = .{ .bottom = 130 };
    for ([_]struct { name: []const u8, w: f32 = 500, opts: toast_mod.Options, then_w: f32 = 500, then: toast_mod.Options = .{ .insets = .{ .bottom = 130 } } }{
        .{ .name = "the window wider", .w = 220, .opts = .{ .insets = bottom } },
        .{ .name = "an inset at the side gone", .opts = .{ .insets = .{ .bottom = 130, .left = 280 } } },
        .{ .name = "smaller text", .opts = .{ .insets = bottom, .text_size = 22 } },
        .{ .name = "a smaller scale", .opts = .{ .insets = bottom, .scale = 1.8 } },
        .{ .name = "less kept clear", .opts = .{ .insets = .{ .bottom = 190 } } },
    }) |case| {
        errdefer std.debug.print("{s}\n", .{case.name});
        var x: Alone = .{ .opts = case.opts };
        _ = x.list.show("First", .{ .seconds = 0 });
        _ = x.list.show(long, .{ .seconds = 5 });
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = case.w, .height = 300 });
        defer t.deinit();
        t.settle(1);
        t.advance(1);
        var buf: [max]ui.Rect = undefined;
        try std.testing.expectEqual(1, boxes(&t, &buf).len);
        // Waiting, it has all its time.
        try std.testing.expect(!x.list.list[1].announced);
        try std.testing.expectEqual(5, x.list.list[1].left);
        x.opts = case.then;
        t.resize(case.then_w, 300);
        t.settle(1);
        try std.testing.expectEqual(2, boxes(&t, &buf).len);
        try std.testing.expect(x.list.list[1].announced);
        // And goes back to waiting as the room goes, at the height it has there.
        x.opts = case.opts;
        t.resize(case.w, 300);
        t.settle(1);
        try std.testing.expectEqual(1, boxes(&t, &buf).len);
        x.opts = case.then;
        t.resize(case.then_w, 300);
        t.settle(1);
        try std.testing.expectEqual(2, boxes(&t, &buf).len);
    }
}

test "a toast that waits shows as the one before it gets shorter, with reduced motion too" {
    for ([_]bool{ false, true }) |still| {
        errdefer std.debug.print("reduced motion {}\n", .{still});
        var x: Alone = .{ .still = still };
        _ = x.list.show(long, .{ .seconds = 0 });
        _ = x.list.show("Second", .{ .seconds = 0 });
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 220, .height = 300 });
        defer t.deinit();
        t.settle(1);
        var buf: [max]ui.Rect = undefined;
        try std.testing.expectEqual(1, boxes(&t, &buf).len);
        t.resize(500, 300);
        t.settle(1);
        try std.testing.expectEqual(2, boxes(&t, &buf).len);
    }
}

test "the toasts shown stay where they are, and take their clicks, while one that waits is measured" {
    for ([_]toast_mod.Corner{ .bottom_right, .top_left }) |corner| {
        var x: Alone = .{ .opts = .{ .insets = .{ .bottom = 130 }, .corner = corner } };
        _ = x.list.show("First", .{ .seconds = 0 });
        _ = x.list.show(long ++ " " ++ long, .{ .seconds = 0 });
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 420, .height = 230 });
        defer t.deinit();
        t.settle(1);
        t.advance(1);
        var buf: [max]ui.Rect = undefined;
        const was = boxes(&t, &buf)[0];
        // Narrower, so the second is measured again; the first still has
        // one line.
        const kept = x.list.list[1].height;
        x.opts.width = 260;
        for (0..6) |_| {
            t.frame();
            const now = boxes(&t, &buf);
            try std.testing.expectEqual(1, now.len);
            try std.testing.expectApproxEqAbs(was.y, now[0].y, 0.6);
        }
        try std.testing.expect(x.list.list[1].height > kept);
        try std.testing.expect(!x.list.list[1].announced);
        // Its ✕ is clicked in a frame that measures.
        x.opts.width = 280;
        t.frame();
        const first = boxes(&t, &buf)[0];
        t.click(first.x + first.w - 20, first.y + first.h / 2);
        t.settle(1);
        try std.testing.expectEqual(1, x.list.n);
        try std.testing.expectEqualStrings(long ++ " " ++ long, x.list.list[0].text());
    }
}

test "even the first toast waits for room, without taking Tab, time or an announcement" {
    for ([_]toast_mod.Corner{ .top_left, .bottom_right }) |corner| {
        for ([_]f32{ 0, 4 }) |seconds| {
            const top = corner == .top_left;
            var x: Alone = .{ .still = true, .opts = .{ .corner = corner, .insets = if (top) .{ .bottom = 265 } else .{ .top = 265 } } };
            _ = x.list.show("Failed", .{ .status = .danger, .action = "Undo", .seconds = seconds });
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 400, .height = 300 });
            defer t.deinit();
            t.settle(1);
            t.key(.tab);
            t.advance(8);
            try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
            try std.testing.expectEqual(@as(usize, 1), x.list.n);
            const item = &x.list.list[0];
            try std.testing.expect(!item.shown and !item.announced and item.ends == null);
            try std.testing.expectEqual(seconds, item.left);
            t.resize(400, 420);
            t.settle(1);
            try std.testing.expect(item.shown and item.announced);
            const undo = t.findText("Undo").?;
            try std.testing.expect(undo.y >= x.opts.insets.top and undo.y + undo.h <= 420 - x.opts.insets.bottom);
            t.key(.tab);
            try std.testing.expect(t.ctx.focusedId() != 0);
            t.key(.enter);
            t.settle(1);
            try std.testing.expectEqual(@as(usize, 0), x.list.n);
        }
    }
}

test "a horizontal scroll reaches the grid beside a toast but not through it" {
    const T = struct {
        list: Toasts = .{},
        offset: f32 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const grids = @import("grid.zig");
            var g = grids.grid(c, &.{ .{ .title = "A", .width = 300 }, .{ .title = "B", .width = 300 } }, .{ .count = 30, .scroll_x = true });
            x.offset = g.lay.sx;
            while (g.next()) |_| {
                g.cell();
                g.cell();
            }
            g.end();
            _ = toast_mod.toasts(c, &x.list, .{ .width = 240 });
        }
    };
    var x: T = .{};
    _ = x.list.show("Failed", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    const r = t.findText("Failed").?;
    t.hscroll(r.x + 4, r.y + r.h / 2, -100);
    try std.testing.expectEqual(@as(f32, 0), x.offset);
    t.hscroll(40, r.y + r.h / 2, -100);
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 100), x.offset);
}
