//! The tab strip's tests: choosing by click and key, badges, an open
//! strip's button, an enum's value, and what a screen reader hears.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const buttons = @import("buttons.zig");
const strip_mod = @import("tab_strip.zig");
const choices_mod = @import("choices.zig");
const Choice = choices_mod.Choice;
const parts = @import("parts.zig");

const Tabs = struct {
    index: usize = 0,
    changes: usize = 0,
    managed: usize = 0,
    open: bool = false,

    const tabs = [_]Choice{
        .{ .label = "Reviews", .count = 3 },
        .{ .label = "Failed", .count = 1, .alert = true },
        .{ .label = "Work", .loading = true },
        .{ .label = "Archive", .count = 1500 },
    };

    fn view(x: *Tabs, c: *ui.Context) void {
        const root = ui.div(c).column().w(560).p(8);
        defer root.end();
        if (x.open) {
            var s = strip_mod.tabStripOpen(c, &tabs, &x.index, .{});
            if (buttons.button(c, "Manage", .{ .size = .xs }).clicked) x.managed += 1;
            if (s.end()) x.changes += 1;
        } else if (strip_mod.tabStrip(c, &tabs, &x.index, .{ .label = "Views" })) x.changes += 1;
    }
};

fn start(x: *Tabs, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Tabs.view), .{ .width = 600, .height = 100 });
    t.settle(1);
}

test "a click or the keys choose a tab, which has an accent bar under it" {
    var x: Tabs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Failed");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.index);
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 2), x.index);
    t.key(.end);
    try std.testing.expectEqual(@as(usize, 3), x.index);
    try std.testing.expectEqual(@as(usize, 3), x.changes);
    const primary = theme.tokens(&t.ctx).primary;
    const archive = t.findText("Archive").?;
    var bar: ?ui.Rect = null;
    for (t.ctx.nodes.items) |n| if (n.style.background) |bg| if (std.meta.eql(bg, primary)) {
        const r = t.ctx.rects.get(n.id).?;
        if (r.h <= 2) bar = r;
    };
    try std.testing.expect(bar.?.y > archive.y and bar.?.x <= archive.x);
}

test "counts are badges, past the most as 999+, alerting in the danger color's tint, its figure reading at 4.5:1" {
    var x: Tabs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try std.testing.expect(t.hasText("3") and t.hasText("999+"));
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        t.theme = th;
        t.settle(1);
        const tk = theme.tokens(&t.ctx);
        const tint = tk.surface.mix(tk.danger, choices_mod.alert_tint);
        var alerted = false;
        for (t.ctx.nodes.items) |n| if (n.style.background) |bg| if (std.meta.eql(bg, tint)) {
            alerted = true;
            const figure = t.ctx.nodes.items[n.first_child].content.text;
            try std.testing.expectEqualStrings("1", figure.str);
            try std.testing.expect(parts.contrast(figure.style.color.?, tint) >= parts.text_contrast);
        };
        try std.testing.expect(alerted);
    }
}

test "an open strip keeps the caller's button on the tabs' line, at its end" {
    var x: Tabs = .{ .open = true };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const manage = t.findText("Manage").?;
    const archive = t.findText("Archive").?;
    try std.testing.expect(manage.x > archive.x);
    try std.testing.expect(manage.y < archive.y + archive.h);
    try t.clickText("Manage");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.managed);
    try t.clickText("Work");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.changes);
}

test "a screen reader hears each tab as a tab, with its count or that it is loading" {
    var x: Tabs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    // The tabs in a list, each an element of its own.
    try std.testing.expectEqual(@as(usize, 5), list.items.len);
    const strip = list.items[0];
    try std.testing.expectEqual(ui.access.Role.list, strip.role);
    try std.testing.expectEqualStrings("Views", strip.label);
    const tabs = list.items[1..];
    for (tabs) |e| try std.testing.expectEqual(strip.id, e.container);
    try std.testing.expectEqual(ui.access.Role.tab, tabs[0].role);
    try std.testing.expectEqualStrings("Reviews", tabs[0].label);
    try std.testing.expectEqualStrings("3", tabs[0].value);
    try std.testing.expect(tabs[0].selected);
    try std.testing.expectEqualStrings("1, alert", tabs[1].value);
    try std.testing.expectEqualStrings("loading", tabs[2].value);
}

/// Tabs that alert with no count, a count of 0, a count loading and a
/// count above 0, and one that doesn't, at `scale`.
const Alerts = struct {
    index: usize = 0,
    scale: f32 = 1,
    alert_text: []const u8 = "alert",

    const tabs = [_]Choice{
        .{ .label = "Inbox", .alert = true },
        .{ .label = "Zero", .count = 0, .alert = true },
        .{ .label = "Busy", .loading = true, .alert = true },
        .{ .label = "Failed", .count = 2, .alert = true },
        .{ .label = "Quiet" },
    };

    fn view(x: *Alerts, c: *ui.Context) void {
        const root = ui.div(c).column().w(760).p(8);
        defer root.end();
        _ = strip_mod.tabStrip(c, &tabs, &x.index, .{ .scale = x.scale, .alert_text = x.alert_text });
    }
};

/// The boxes filled in the danger color: the alerts' dots.
pub fn dots(t: *ui.Tester, buf: []ui.Rect) []ui.Rect {
    const danger = theme.tokens(&t.ctx).danger;
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (std.meta.eql(bg, danger)) {
        buf[n] = t.ctx.rects.get(node.id).?;
        n += 1;
    };
    return buf[0..n];
}

test "a tab that alerts with no count, or a count of 0, has a dot in the danger color after its label, 6 points across times scale" {
    var x: Alerts = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Alerts.view), .{ .width = 800, .height = 100 });
    defer t.deinit();
    for ([_]f32{ 1, 2 }) |k| {
        x.scale = k;
        t.settle(1);
        var buf: [8]ui.Rect = undefined;
        const found = dots(&t, &buf);
        // Inbox's and Zero's: not Busy's, loading, nor Failed's, whose
        // badge is tinted, nor Quiet's.
        try std.testing.expectEqual(@as(usize, 2), found.len);
        for (found, [_][]const u8{ "Inbox", "Zero" }) |dot, name| {
            try std.testing.expectEqual(6 * k, dot.w);
            try std.testing.expectEqual(6 * k, dot.h);
            const label = t.findText(name).?;
            try std.testing.expect(dot.x >= label.x + label.w);
            try std.testing.expect(@abs((dot.y + dot.h / 2) - (label.y + label.h / 2)) < 1);
        }
    }
}

test "a screen reader hears that a tab alerts, after its count or on its own, in the caller's words" {
    var x: Alerts = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Alerts.view), .{ .width = 800, .height = 100 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    const heard = [_][]const u8{ "alert", "0, alert", "loading, alert", "2, alert", "" };
    for (list.items[1..], heard) |e, value| try std.testing.expectEqualStrings(value, e.value);
    x.alert_text = "needs you";
    t.settle(1);
    list = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("needs you", list.items[1].value);
    try std.testing.expectEqualStrings("2, needs you", list.items[4].value);
}

test "tabStripOf keeps an enum's value" {
    const Pane = enum { general, advanced };
    const T = struct {
        pane: Pane = .general,
        fn view(x: *@This(), c: *ui.Context) void {
            _ = strip_mod.tabStripOf(c, Pane, &.{ .{ .label = "General" }, .{ .label = "Advanced" } }, &x.pane, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 60 });
    defer t.deinit();
    t.settle(1);
    try t.clickText("Advanced");
    t.settle(1);
    try std.testing.expectEqual(Pane.advanced, x.pane);
}

/// Chevrons drawn, by their icons.
fn chevrons(t: *ui.Tester) usize {
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .icon => |i| n += @intFromBool(std.mem.startsWith(u8, i.name, "chevron.")),
        else => {},
    };
    return n;
}

const Many = struct {
    index: usize = 0,
    const tabs = [_]Choice{
        .{ .label = "Overview" }, .{ .label = "Reviews" },  .{ .label = "Failed runs" }, .{ .label = "Work" },
        .{ .label = "Archive" },  .{ .label = "Settings" }, .{ .label = "Members" },     .{ .label = "Billing" },
    };
    fn view(x: *Many, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8);
        defer root.end();
        _ = strip_mod.tabStrip(c, &tabs, &x.index, .{});
    }
};

test "tabs too many for the strip scroll sideways, between chevrons, the chosen one into view" {
    var x: Many = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Many.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    for (0..3) |_| t.frame();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 2), chevrons(&t));
    // The strip's right edge: 8 + 300 - 8.
    const edge: f32 = 300;
    try std.testing.expect(t.findText("Billing").?.x > edge);
    // The keys choose the last, which is scrolled into view.
    try t.clickText("Overview");
    t.key(.end);
    for (0..3) |_| t.frame();
    try std.testing.expectEqual(@as(usize, 7), x.index);
    const billing = t.findText("Billing").?;
    try std.testing.expect(billing.x + billing.w <= edge);
    try std.testing.expect(t.findText("Overview").?.x < 8);
    // The wheel pans back toward the first.
    const y = billing.y + billing.h / 2;
    const before = billing.x;
    t.scroll(150, y, 60);
    t.frame();
    try std.testing.expect(t.findText("Billing").?.x > before);
    // The left chevron pages back to the start; the choice stays.
    for (0..5) |_| {
        t.click(20, y);
        t.frame();
    }
    try std.testing.expect(t.findText("Overview").?.x >= 8);
    try std.testing.expectEqual(@as(usize, 7), x.index);
}

/// A tab whose name is wider than the strip, between two that aren't.
const Wide = struct {
    index: usize = 1,
    /// The last pass of the last frame asked for another.
    asked: bool = false,
    const tabs = [_]Choice{
        .{ .label = "Overview" },
        .{ .label = "Every failed run of the nightly builds this month" },
        .{ .label = "Billing" },
    };
    fn view(x: *Wide, c: *ui.Context) void {
        const root = ui.div(c).column().w(160).p(8);
        defer root.end();
        _ = strip_mod.tabStrip(c, &tabs, &x.index, .{});
        x.asked = c.changed;
    }
};

test "a tab wider than the strip is scrolled to its start once, and asks for no more frames" {
    var x: Wide = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Wide.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    // It settles in a frame or two after the chevrons come.
    for (0..4) |_| t.frame();
    const label = Wide.tabs[1].label;
    const at = t.findText(label).?.x;
    for (0..5) |_| {
        t.frame();
        try std.testing.expect(!x.asked);
        try std.testing.expect(!t.ctx.animating);
        try std.testing.expectEqual(@as(u32, 1), t.ctx.stats.passes);
        try std.testing.expectEqual(at, t.findText(label).?.x);
    }
    // Its start is in view, after the left chevron.
    try std.testing.expect(at > 8 and at < 8 + 60);
    // The last chosen, it is scrolled into view, and that settles too.
    t.key(.tab);
    t.key(.end);
    for (0..4) |_| t.frame();
    try std.testing.expectEqual(@as(usize, 2), x.index);
    const billing = t.findText("Billing").?;
    try std.testing.expect(billing.x + billing.w <= 160);
    t.frame();
    try std.testing.expect(!x.asked and !t.ctx.animating);
    // Back to the wide one, from the end: at its start again.
    t.key(.left);
    for (0..4) |_| t.frame();
    try std.testing.expectEqual(at, t.findText(label).?.x);
    t.frame();
    try std.testing.expect(!x.asked and !t.ctx.animating);
}

/// Tabs in an open strip with a spacer after them, before a button at the
/// line's end: two boxes that grow, sharing the room the chevrons leave.
const Spaced = struct {
    index: usize = 0,
    width: f32 = 0,
    /// The last pass of the last frame asked for another.
    asked: bool = false,
    fn view(x: *Spaced, c: *ui.Context) void {
        const root = ui.div(c).column().w(x.width).p(8);
        defer root.end();
        var s = strip_mod.tabStripOpen(c, &Many.tabs, &x.index, .{});
        ui.spacer(c);
        _ = buttons.button(c, "Manage", .{ .size = .xs });
        _ = s.end();
        x.asked = c.changed;
    }

    /// Whether the tabs of a strip `width` wide overflow their room
    /// without chevrons: the strip's first choice, from its first frame
    /// laid out, which has none.
    fn overflows(width: f32) !bool {
        var x: Spaced = .{ .width = width };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, view), .{ .width = 2400, .height = 100 });
        defer t.deinit();
        t.frame();
        return chevrons(&t) > 0;
    }
};

test "chevrons settle when the caller's own after the tabs grows too, and go once the strip widens" {
    // The narrowest strip whose tabs fit without chevrons, as its text
    // measures here.
    var lo: f32 = 300;
    var hi: f32 = 2300;
    try std.testing.expect(try Spaced.overflows(lo) and !try Spaced.overflows(hi));
    while (hi - lo > 1) {
        const mid = (lo + hi) / 2;
        if (try Spaced.overflows(mid)) lo = mid else hi = mid;
    }
    // A little narrower, the tabs overflow without chevrons, and get half
    // the chevrons' room once they are up: they would fit in the room
    // reckoned without them, but not in what they would get.
    var x: Spaced = .{ .width = hi - 20 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Spaced.view), .{ .width = 2400, .height = 100 });
    defer t.deinit();
    for (0..4) |_| t.frame();
    for (0..5) |_| {
        t.frame();
        try std.testing.expect(!x.asked);
        try std.testing.expectEqual(@as(u32, 1), t.ctx.stats.passes);
        try std.testing.expectEqual(@as(usize, 2), chevrons(&t));
    }
    // Wide enough for the tabs without them, they go, and that settles.
    x.width = hi + 100;
    for (0..4) |_| t.frame();
    try std.testing.expectEqual(@as(usize, 0), chevrons(&t));
    t.frame();
    try std.testing.expect(!x.asked);
    // Narrowed again, they come back and stay.
    x.width = hi - 20;
    for (0..4) |_| t.frame();
    for (0..3) |_| {
        t.frame();
        try std.testing.expect(!x.asked);
        try std.testing.expectEqual(@as(usize, 2), chevrons(&t));
    }
}

test "tabs that fit have no chevrons" {
    var x: Tabs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for (0..2) |_| t.frame();
    try std.testing.expectEqual(@as(usize, 0), chevrons(&t));
}

/// Tab strips that each live two frames: in its second, the strip's own
/// boxes are measured for the first time, adding state while it draws,
/// as tabs whose content keeps state do. The window keeps more state each
/// frame, so nanoui's store of it grows now and then, in whatever frame.
const Churning = struct {
    index: usize = 0,
    frames: usize = 0,

    fn view(x: *Churning, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8);
        defer root.end();
        x.frames += 1;
        ui.key(c, c.print("churn-{d}", .{x.frames}));
        _ = c.state(struct { n: u8 = 0 }, "churn");
        c.next_key = null;
        ui.keyInt(c, x.frames / 2);
        const strip = ui.div(c).column().wFull();
        defer strip.end();
        _ = strip_mod.tabStrip(c, &Tabs.tabs, &x.index, .{});
    }
};

test "a tab strip keeps no pointer into nanoui's state while what it draws adds to it" {
    var x: Churning = .{};
    var t: ui.Tester = undefined;
    // Under the testing allocator, a write into the store's freed table
    // fails the test when the window is freed.
    try t.init(std.testing.allocator, .init(&x, Churning.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    for (0..600) |_| t.frame();
}

test "the chosen tab is scrolled into view again as a strip that overflows narrows" {
    const T = struct {
        index: usize = 7,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().wFull().p(8);
            defer root.end();
            _ = strip_mod.tabStrip(c, &Many.tabs, &x.index, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    t.settle(1);
    for (0..5) |_| t.frame();
    try std.testing.expectEqual(@as(usize, 2), chevrons(&t));
    try std.testing.expect(t.findText("Billing").?.x < 400);
    t.resize(240, 100);
    t.settle(1);
    for (0..5) |_| t.frame();
    const b = t.findText("Billing").?;
    try std.testing.expect(b.x + b.w <= 240);
}
