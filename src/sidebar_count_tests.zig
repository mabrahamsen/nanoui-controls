//! The sidebar's tests of counts that are loading (a spinner in the
//! count's place, at the icon's corner when narrowed, and what a screen
//! reader hears), of icons that say how a place stands, and of the
//! ink of a pill's figure.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const sidebar = @import("sidebar.zig").sidebar;
const elements = @import("sidebar_tests.zig").elements;

/// Rows whose counts are loading: plain, a pill, and a branch.
const Loading = struct {
    loading: bool = true,
    icons_only: bool = false,
    open: bool = true,

    fn view(x: *Loading, c: *ui.Context) void {
        const root = ui.div(c).column().w(if (x.icons_only) 48 else 220).h(300);
        defer root.end();
        var sb = sidebar(c, "loading", "inbox", .{ .icons_only = x.icons_only });
        sb.item("inbox", "Inbox", .{ .icon = "tray", .count = 4, .loading = x.loading });
        sb.item("unread", "Unread", .{ .icon = "envelope", .count = 7, .count_style = .pill, .loading = x.loading });
        if (sb.branch("folders", "Folders", .{ .icon = "folder", .count = 2, .loading = x.loading }, &x.open)) |g| {
            sb.item("archive", "Archive", .{});
            g.end();
        }
        _ = sb.end();
    }

    /// The spinners' dots in the row at `y`: their rightmost edge, and how
    /// many.
    fn dots(t: *ui.Tester, y: f32) struct { f32, usize } {
        var right: f32 = 0;
        var n: usize = 0;
        for (t.ctx.nodes.items) |node| {
            if (!node.style.absolute or node.style.background == null) continue;
            const r = t.ctx.rects.get(node.id) orelse continue;
            if (r.w > 4 or @abs(r.y + r.h / 2 - y) > 12) continue;
            right = @max(right, r.x + r.w);
            n += 1;
        }
        return .{ right, n };
    }

    fn value(t: *ui.Tester, arena: std.mem.Allocator, label: []const u8) ![]const u8 {
        for (try elements(t, arena)) |e| if (std.mem.eql(u8, e.label, label)) return e.value;
        return error.NotFound;
    }
};

test "a loading row shows a spinner where its count goes, not the count, and says it is loading" {
    var x: Loading = .{ .loading = false };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Loading.view), .{ .width = 300, .height = 320 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const label = t.findText("Inbox").?;
    const four = t.findText("4").?;
    try std.testing.expectEqualStrings("4", try Loading.value(&t, arena.allocator(), "Inbox"));
    try std.testing.expectEqualStrings("2, expanded", try Loading.value(&t, arena.allocator(), "Folders"));
    x.loading = true;
    t.settle(1);
    for ([_][]const u8{ "4", "7", "2" }) |n| try std.testing.expect(!t.hasText(n));
    // The label stays put, and the spinner ends where the count did.
    try std.testing.expectEqual(label.x, t.findText("Inbox").?.x);
    const right, const n = Loading.dots(&t, label.y + label.h / 2);
    try std.testing.expect(n > 0);
    try std.testing.expectApproxEqAbs(four.x + four.w, right, 2);
    // The pill's spinner is in its tint, with no pill behind it.
    const unread = t.findText("Unread").?;
    const tint = theme.tokens(&t.ctx).primary;
    for (t.ctx.nodes.items) |node| {
        const bg = node.style.background orelse continue;
        const r = t.ctx.rects.get(node.id) orelse continue;
        if (r.x < unread.x + unread.w or @abs(r.y + r.h / 2 - (unread.y + unread.h / 2)) > 12) continue;
        try std.testing.expect(r.w <= 4);
        try std.testing.expectEqual(tint.r, bg.r);
    }
    try std.testing.expectEqualStrings("loading", try Loading.value(&t, arena.allocator(), "Inbox"));
    try std.testing.expectEqualStrings("loading", try Loading.value(&t, arena.allocator(), "Unread"));
    try std.testing.expectEqualStrings("loading, expanded", try Loading.value(&t, arena.allocator(), "Folders"));
}

test "icons only, a loading row shows a small spinner at its icon's corner in place of the count's dot" {
    var x: Loading = .{ .icons_only = true, .loading = false };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Loading.view), .{ .width = 300, .height = 320 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    const row = list[0].rect;
    try std.testing.expectEqual(@as(usize, 0), Loading.dots(&t, row.y + row.h / 2)[1]);
    x.loading = true;
    t.settle(1);
    const right, const n = Loading.dots(&t, row.y + row.h / 2);
    try std.testing.expect(n > 0);
    // Over the icon's right, inside the row.
    try std.testing.expect(right > row.x + row.w / 2 and right <= row.x + row.w);
    try std.testing.expectEqualStrings("loading", try Loading.value(&t, arena.allocator(), "Inbox"));
}

/// Places whose icons say how they stand: one failing, chosen or not.
const Health = struct {
    selected: []const u8 = "home",
    icons_only: bool = false,

    fn view(x: *Health, c: *ui.Context) void {
        const root = ui.div(c).column().w(if (x.icons_only) 48 else 220).h(300);
        defer root.end();
        var sb = sidebar(c, "health", x.selected, .{ .icons_only = x.icons_only });
        sb.item("home", "Home", .{ .icon = "house" });
        sb.item("nas", "NAS", .{ .icon = "exclamationmark.triangle", .icon_color = red, .value_text = "failing", .count = 3 });
        _ = sb.end();
    }

    /// The color of the icon named `name`.
    fn iconColor(t: *ui.Tester, name: []const u8) ui.Color {
        for (t.ctx.nodes.items) |node| switch (node.content) {
            .icon => |ic| if (std.mem.eql(u8, ic.name, name)) return ic.color,
            else => {},
        };
        unreachable;
    }

    /// Where the icon named `name` is.
    fn iconAt(t: *ui.Tester, name: []const u8) ui.Rect {
        for (t.ctx.nodes.items) |node| switch (node.content) {
            .icon => |ic| if (std.mem.eql(u8, ic.name, name)) return node.rect,
            else => {},
        };
        unreachable;
    }
};

const red: ui.Color = .hex(0xef4444);

test "a row's icon takes its color, chosen or not and narrowed, and a screen reader hears how it stands" {
    var x: Health = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Health.view), .{ .width = 300, .height = 320 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(red, Health.iconColor(&t, "exclamationmark.triangle"));
    // The other row's icon keeps the row's color.
    try std.testing.expect(!std.meta.eql(red, Health.iconColor(&t, "house")));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("failing, 3", try Loading.value(&t, arena.allocator(), "NAS"));
    x.selected = "nas";
    t.settle(2);
    try std.testing.expectEqual(red, Health.iconColor(&t, "exclamationmark.triangle"));
    // Narrowed, the icon is the row, and its tooltip says how it stands.
    x.icons_only = true;
    t.settle(2);
    try std.testing.expectEqual(red, Health.iconColor(&t, "exclamationmark.triangle"));
    const icon = Health.iconAt(&t, "exclamationmark.triangle");
    t.moveTo(icon.x + icon.w / 2, icon.y + icon.h / 2);
    t.advance(2);
    try std.testing.expect(t.hasText("NAS — failing"));
}

/// Pill counts in the selection's tint, an amber and a navy.
const Pills = struct {
    const amber: ui.Color = .hex(0xf59e0b);
    const navy: ui.Color = .hex(0x1e3a8a);

    fn view(_: *Pills, c: *ui.Context) void {
        const root = ui.div(c).column().w(220).h(200);
        defer root.end();
        var sb = sidebar(c, "pills", "none", .{});
        sb.item("unread", "Unread", .{ .count = 3, .count_style = .pill });
        sb.item("flagged", "Flagged", .{ .count = 5, .count_style = .pill, .count_color = amber });
        sb.item("sent", "Sent", .{ .count = 8, .count_style = .pill, .count_color = navy });
        _ = sb.end();
    }

    /// The color of the text `str`.
    fn ink(t: *ui.Tester, str: []const u8) ui.Color {
        for (t.ctx.nodes.items) |node| switch (node.content) {
            .text => |tx| if (std.mem.eql(u8, tx.str, str)) return tx.color,
            else => {},
        };
        unreachable;
    }
};

test "a pill count's figure reads on the caller's color, and takes the theme's on the selection's tint" {
    const parts = @import("parts.zig");
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        var x: Pills = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Pills.view), .{ .width = 300, .height = 220, .theme = th });
        defer t.deinit();
        t.settle(1);
        const tk = theme.tokens(&t.ctx);
        try std.testing.expectEqual(tk.primary_foreground, Pills.ink(&t, "3"));
        for ([_]struct { []const u8, ui.Color }{ .{ "5", Pills.amber }, .{ "8", Pills.navy } }) |pill| {
            const got = Pills.ink(&t, pill[0]);
            try std.testing.expect(std.meta.eql(got, tk.primary_foreground) or std.meta.eql(got, tk.foreground));
            // At 4.5:1 where either ink reaches it, else the better.
            const best = @max(parts.contrast(tk.primary_foreground, pill[1]), parts.contrast(tk.foreground, pill[1]));
            const has = parts.contrast(got, pill[1]);
            if (best >= parts.text_contrast) try std.testing.expect(has >= parts.text_contrast) else try std.testing.expectEqual(best, has);
        }
        // White on amber is about 2:1: the theme's dark text instead.
        if (!th.dark) try std.testing.expectEqual(tk.foreground, Pills.ink(&t, "5"));
    }
}
