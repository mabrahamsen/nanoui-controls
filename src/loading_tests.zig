const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const loading = @import("loading.zig");

test "a click over a progress bar belongs to its button, moving or still, known or unknown" {
    const T = struct {
        value: ?f32,
        clicks: usize = 0,
        id: u64 = 0,

        fn view(x: *@This(), c: *ui.Context) void {
            const d = ui.div(c).column().w(200).h(40);
            defer d.end();
            const it = c.interact(d.index, .{ .focusable = true });
            x.id = it.id;
            if (it.clicked) x.clicks += 1;
            loading.progress(c, x.value, .{ .height = 20, .width = .{ .px = 200 } });
        }
    };
    for ([_]?f32{ null, 0.4 }) |value| {
        for ([_]bool{ false, true }) |still| {
            var x: T = .{ .value = value };
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
            defer t.deinit();
            t.ctx.reduced_motion = still;
            t.ctx.hand_cursor = true;
            t.settle(1);
            t.moveTo(25, 10);
            t.settle(1);
            try std.testing.expect(t.ctx.cursor_hand);
            t.click(25, 10);
            try std.testing.expectEqual(@as(usize, 1), x.clicks);
            try std.testing.expectEqual(x.id, t.ctx.focusedId());
        }
    }
}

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

/// One of what moves, alone in its window, or nothing, with a frame the
/// app asks for in 5 s before or after it.
const Alone = struct {
    kind: Kind,
    gone: bool = false,
    app: enum { none, before, after } = .none,

    const Kind = enum { spinner, sweep, placeholder };
    /// How long each takes between steps.
    fn step(k: Kind) f64 {
        return switch (k) {
            .spinner => loading.dot_seconds,
            .sweep => loading.sweep_step,
            .placeholder => loading.breathe_step,
        };
    }

    fn view(x: *Alone, c: *ui.Context) void {
        if (x.app == .before) c.frameIn(5);
        if (!x.gone) switch (x.kind) {
            .spinner => loading.spinner(c, .{ .size = 14 }),
            .sweep => loading.progress(c, null, .{ .width = .{ .px = 100 } }),
            .placeholder => loading.placeholder(c, .{ .height = 12 }),
        };
        if (x.app == .after) c.frameIn(5);
    }

    /// What it drew last that moves: the bright dot's place, where the bar
    /// runs, how far the placeholder has faded.
    fn at(x: *const Alone, t: *ui.Tester) f32 {
        return switch (x.kind) {
            .spinner => drawn(t).head,
            .placeholder => for (t.ctx.nodes.items) |n| {
                if (n.style.height == .px and n.style.height.px == 12) break n.style.opacity;
            } else std.math.nan(f32),
            .sweep => for (t.ctx.nodes.items) |n| {
                if (n.style.absolute and n.style.background != null) break n.style.offset.x;
            } else std.math.nan(f32),
        };
    }
};

test "a spinner, a bar not knowing how far along it is and a placeholder each move alone in an idle window, only on the frames they ask for, and stop as they go" {
    for (std.enums.values(Alone.Kind)) |kind| {
        errdefer std.debug.print("{t}\n", .{kind});
        var x: Alone = .{ .kind = kind };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 200, .height = 60 });
        defer t.deinit();
        t.settle(1);
        var lowest: f32 = std.math.inf(f32);
        var highest: f32 = -std.math.inf(f32);
        var last = x.at(&t);
        var moved: usize = 0;
        const steps = 40;
        for (0..steps) |_| {
            // The next frame is one it asked for: nothing else moves here.
            try std.testing.expect(!t.ctx.animating);
            const wait = t.ctx.frame_in orelse return error.NoFrameAskedFor;
            try std.testing.expect(wait <= Alone.step(kind) + 1e-3);
            t.time += wait;
            t.frame();
            const now = x.at(&t);
            if (now != last) moved += 1;
            last = now;
            lowest = @min(lowest, now);
            highest = @max(highest, now);
        }
        // A step a frame, but for a frame woken a little early or where a
        // placeholder turns; and all the way.
        try std.testing.expect(moved >= steps - 4);
        const way: f32 = switch (kind) {
            .spinner => 7,
            .sweep => 100,
            .placeholder => 0.5,
        };
        try std.testing.expect(highest - lowest >= way);
        // Gone, it asks for no more frames.
        x.gone = true;
        t.frame();
        try std.testing.expect(!t.ctx.animating and t.ctx.frame_in == null);
    }
}

test "a frame the app asks for later doesn't hold any of them, asked before it or after, and under Reduce Motion is left as asked" {
    for (std.enums.values(Alone.Kind)) |kind| for ([_]@FieldType(Alone, "app"){ .before, .after }) |app| {
        errdefer std.debug.print("{t}, the app's {t}\n", .{ kind, app });
        var x: Alone = .{ .kind = kind, .app = app };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 200, .height = 60 });
        defer t.deinit();
        t.settle(1);
        const first = x.at(&t);
        for (0..3) |_| {
            const wait = t.ctx.frame_in.?;
            try std.testing.expect(wait <= Alone.step(kind) + 1e-3);
            t.time += wait;
            t.frame();
        }
        try std.testing.expect(x.at(&t) != first);
        t.ctx.reduce_motion = true;
        t.frame();
        try std.testing.expectEqual(@as(f32, 5), t.ctx.frame_in.?);
        try std.testing.expect(!t.ctx.animating);
    };
}

test "under Reduce Motion a spinner and a placeholder hold still, the bright dot at the top" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.ctx.reduce_motion = true;
    t.settle(1);
    try std.testing.expect(t.ctx.frame_in == null and !t.ctx.animating);
    const d = drawn(&t);
    try std.testing.expectEqual(@as(f32, 0), d.head);
    try std.testing.expectEqual(@as(f32, 1), d.placeholder);
}

test "a bar not knowing how far along it is stands lit in its middle under Reduce Motion" {
    var x: Alone = .{ .kind = .sweep };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Alone.view), .{ .width = 200, .height = 40 });
    defer t.deinit();
    t.ctx.reduced_motion = true;
    t.settle(1);
    try std.testing.expect(!t.ctx.animating and t.ctx.frame_in == null);
    const accent = @import("theme.zig").Tokens.fromTheme(t.ctx.theme).primary;
    const lit = for (t.ctx.nodes.items) |n| {
        if (n.style.background) |b| if (std.meta.eql(b, accent)) break n.rect;
    } else return error.NotLit;
    try std.testing.expectApproxEqAbs(50, lit.x + lit.w / 2, 0.6);
    try std.testing.expectApproxEqAbs(40, lit.w, 0.6);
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
