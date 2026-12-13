const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const loading = @import("loading.zig");

const Page = struct {
    fn view(_: *Page, c: *ui.Context) void {
        const root = ui.div(c).column().p(8).gap(8);
        defer root.end();
        loading.spinner(c, .{ .size = 14 });
        loading.placeholder(c, .{ .height = 12 });
    }
};

/// The spinner's dots' opacities and which is brightest, and the
/// placeholder's opacity, in the frame `t` drew last.
const Drawn = struct { head: f32, dots: [8]f32, placeholder: f32 };

fn drawn(t: *ui.Tester) Drawn {
    var d: Drawn = .{ .head = 0, .dots = undefined, .placeholder = 1 };
    var i: usize = 0;
    for (t.ctx.nodes.items) |n| {
        if (n.style.absolute and n.style.background != null and i < 8) {
            d.dots[i] = n.style.background.?.a;
            i += 1;
        } else if (n.style.height == .px and n.style.height.px == 12) d.placeholder = n.style.opacity;
    }
    var best: usize = 0;
    for (d.dots, 0..) |a, k| if (a > d.dots[best]) {
        best = k;
    };
    d.head = @floatFromInt(best);
    return d;
}

/// Lets the window draw as a window does when nothing moves the pointer:
/// a frame at each time a frame is asked for, `seconds` long. Returns how
/// many frames were drawn.
fn idle(t: *ui.Tester, seconds: f64) usize {
    const end = t.time + seconds;
    var frames: usize = 0;
    while (t.time < end) {
        const later = t.ctx.frame_in orelse break;
        t.time += @max(later, 1e-3);
        t.frame();
        frames += 1;
    }
    return frames;
}

test "a spinner runs round and a placeholder breathes in an idle window, on frames they ask for" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.settle(1);
    // Nothing draws a frame at every refresh: they ask for the next.
    try std.testing.expect(!t.ctx.animating);
    try std.testing.expect(t.ctx.frame_in != null);
    var heads: [8]bool = @splat(false);
    var lowest: f32 = 1;
    const frames = idle(&t, 1.6);
    for (0..40) |_| {
        _ = idle(&t, 0.05);
        const d = drawn(&t);
        heads[@intFromFloat(d.head)] = true;
        lowest = @min(lowest, d.placeholder);
    }
    // The bright dot goes all the way round, the placeholder fades.
    for (heads) |h| try std.testing.expect(h);
    try std.testing.expect(lowest < 0.5);
    // At most 24 frames a second, the placeholder's.
    try std.testing.expect(frames <= 40);
}

/// A page that asks for a frame in 5 s, before or after a spinner.
const Timed = struct {
    first: bool,
    fn view(x: *Timed, c: *ui.Context) void {
        if (x.first) c.frameIn(5);
        loading.spinner(c, .{ .size = 14 });
        if (!x.first) c.frameIn(5);
    }
};

test "a frame the app asks for later doesn't hold the spinner, whether asked before it or after" {
    for ([_]bool{ true, false }) |first| {
        var x: Timed = .{ .first = first };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Timed.view), .{ .width = 100, .height = 40 });
        defer t.deinit();
        t.settle(1);
        try std.testing.expect(t.ctx.frame_in.? <= loading.dot_seconds + 1e-3);
    }
}

test "under Reduce Motion a spinner and a placeholder hold still, and leave the app's frames as asked" {
    var x: Timed = .{ .first = false };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Timed.view), .{ .width = 100, .height = 40 });
    defer t.deinit();
    t.ctx.reduce_motion = true;
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 5), t.ctx.frame_in.?);
    var p: Page = .{};
    var u: ui.Tester = undefined;
    try u.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer u.deinit();
    u.ctx.reduce_motion = true;
    u.settle(1);
    try std.testing.expect(u.ctx.frame_in == null and !u.ctx.animating);
    const d = drawn(&u);
    try std.testing.expectEqual(@as(f32, 0), d.head);
    try std.testing.expectEqual(@as(f32, 1), d.placeholder);
}
test "a bar not knowing how far along it is moves 30 steps a second alone in an idle window, and stands lit in its middle under Reduce Motion" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            loading.progress(c, null, .{ .width = .{ .px = 100 } });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 40 });
    defer t.deinit();
    t.settle(1);
    // Not every refresh: the frame its next step is drawn in.
    try std.testing.expect(!t.ctx.animating);
    try std.testing.expect(t.ctx.frame_in != null and t.ctx.frame_in.? <= loading.sweep_step + 0.001);
    t.ctx.reduce_motion = true;
    t.ctx.reduced_motion = true;
    t.settle(1);
    try std.testing.expect(!t.ctx.animating and t.ctx.frame_in == null);
}

test "a spinner and a bar with a label are heard as progress indicators, the bar with how far along" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().gap(4);
            defer col.end();
            loading.spinner(c, .{ .label = "Loading runs" });
            loading.progress(c, 0.4, .{ .width = .{ .px = 100 }, .label = "Downloading" });
            loading.spinner(c, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 2), list.items.len);
    try std.testing.expectEqual(ui.access.Role.progress_indicator, list.items[0].role);
    try std.testing.expectEqualStrings("Loading runs", list.items[0].label);
    try std.testing.expectEqualStrings("Downloading", list.items[1].label);
    try std.testing.expectEqualStrings("40%", list.items[1].value);
}
