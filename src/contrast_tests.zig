//! Tests that the controls' words read on what they are drawn on: a
//! button's label on its fill at rest, under the pointer and pressed, and
//! a pill's and a tag's words on their tint, and a count's figure on its
//! badge or pill, at 4.5 to 1 or more, in nanoui's light and
//! dark themes and in one with an accent of its own, nanoui's own blue
//! and white (3.65 to 1 as given) among them: a filled color is shaded
//! until its words read (`parts.readableFill`). Measured on what is drawn,
//! each fill laid over the window's background.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const pill_mod = @import("pill.zig");
const parts = @import("parts.zig");
const theme = @import("theme.zig");

/// A theme whose accent is the app's: a green with white words on it.
fn ownAccent() ui.Theme {
    var th = ui.Theme.light;
    th.accent = .hex(0x1f7a3d);
    th.accent_hover = .hex(0x23894a);
    th.accent_text = .white;
    return th;
}

const themes = [_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme, ownAccent() };

/// `top` laid over `under`, by its alpha.
fn over(top: ui.Color, under: ui.Color) ui.Color {
    return .{
        .r = top.r * top.a + under.r * (1 - top.a),
        .g = top.g * top.a + under.g * (1 - top.a),
        .b = top.b * top.a + under.b * (1 - top.a),
        .a = 1,
    };
}

/// The fill a box shows: its background, and its parents', over the
/// window's background, from the outermost in.
fn fillOf(t: *ui.Tester, index: u32, background: ui.Color) ui.Color {
    var chain: [32]u32 = undefined;
    var n: usize = 0;
    var i = index;
    while (i != std.math.maxInt(u32) and n < chain.len) : (i = t.ctx.nodes.items[i].parent) {
        chain[n] = i;
        n += 1;
    }
    var fill = background;
    while (n > 0) {
        n -= 1;
        if (t.ctx.nodes.items[chain[n]].style.background) |bg| fill = over(bg, fill);
    }
    return fill;
}

/// The lowest contrast of a text drawn on its fill in the frame.
fn lowest(t: *ui.Tester, background: ui.Color) f32 {
    return lowestOf(t, background, null);
}

/// As `lowest`, of the texts in color `only` where it is given.
fn lowestOf(t: *ui.Tester, background: ui.Color, only: ?ui.Color) f32 {
    var low: f32 = std.math.inf(f32);
    for (t.ctx.nodes.items, 0..) |node, i| switch (node.content) {
        .text => |tx| {
            const fg = tx.style.color orelse continue;
            if (only) |o| if (!std.meta.eql(o, fg)) continue;
            low = @min(low, parts.contrast(over(fg, fillOf(t, @intCast(i), background)), fillOf(t, @intCast(i), background)));
        },
        else => {},
    };
    return low;
}

const Pointer = enum { away, over, pressed };

const OneButton = struct {
    variant: buttons.Variant,
    fn view(x: *OneButton, c: *ui.Context) void {
        const root = ui.div(c).column().p(12).itemsStart();
        defer root.end();
        _ = buttons.button(c, "Retry", .{ .variant = x.variant });
    }
};

test "every button's label reads on its fill at 4.5 to 1, at rest, under the pointer and pressed, in light, dark and an accent of the app's" {
    for (themes) |th| for ([_]buttons.Variant{ .default, .primary, .ghost, .danger }) |variant| for ([_]Pointer{ .away, .over, .pressed }) |pointer| {
        var x: OneButton = .{ .variant = variant };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, OneButton.view), .{ .width = 200, .height = 80, .theme = th });
        defer t.deinit();
        t.settle(1);
        if (pointer != .away) {
            const r = t.findText("Retry").?;
            if (pointer == .pressed) t.down(r.x + 2, r.y + r.h / 2) else t.moveTo(r.x + 2, r.y + r.h / 2);
            t.settle(30);
        }
        const ratio = lowest(&t, th.background);
        errdefer std.debug.print("{s} {t} {t}: {d:.2} to 1\n", .{ if (th.dark) "dark" else "light", variant, pointer, ratio });
        try std.testing.expect(ratio >= 4.5);
    };
}

const Pills = struct {
    fn view(_: *Pills, c: *ui.Context) void {
        const root = ui.div(c).column().p(12).gap(6).itemsStart();
        defer root.end();
        for ([_]theme.Status{ .neutral, .info, .success, .warning, .danger }) |s| {
            pill_mod.pill(c, "RUNNING", .{ .status = s });
            @import("labels.zig").tag(c, "+8%", .{ .status = s });
        }
    }
};

test "a pill's and a tag's words read on their tint at 4.5 to 1, for every status, in light, dark and an accent of the app's" {
    for (themes) |th| {
        var x: Pills = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Pills.view), .{ .width = 300, .height = 300, .theme = th });
        defer t.deinit();
        t.settle(1);
        const ratio = lowest(&t, th.background);
        errdefer std.debug.print("{s}: {d:.2} to 1\n", .{ if (th.dark) "dark" else "light", ratio });
        try std.testing.expect(ratio >= 4.5);
    }
}

const Chosen = struct {
    range: usize = 1,
    tab: usize = 0,
    fn view(x: *Chosen, c: *ui.Context) void {
        const root = ui.div(c).column().p(12).gap(8).itemsStart();
        defer root.end();
        const seg = @import("segmented.zig");
        const strip = @import("tab_strip.zig");
        const Choice = @import("choices.zig").Choice;
        _ = seg.segmented(c, &[_]Choice{ .{ .label = "Day" }, .{ .label = "Week", .count = 12 } }, &x.range, .{});
        _ = strip.tabStrip(c, &[_]Choice{ .{ .label = "Reviews", .count = 3 }, .{ .label = "Work", .count = 9 } }, &x.tab, .{});
    }
};

test "a chosen segment's words and a chosen tab's count read on the accent at 4.5 to 1, in light, dark and an accent of the app's" {
    for (themes) |th| {
        var x: Chosen = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Chosen.view), .{ .width = 400, .height = 200, .theme = th });
        defer t.deinit();
        t.settle(1);
        // The words on the accent: the chosen segment's and count's.
        const ratio = lowestOf(&t, th.background, th.accent_text);
        errdefer std.debug.print("{s}: {d:.2} to 1\n", .{ if (th.dark) "dark" else "light", ratio });
        try std.testing.expect(ratio >= 4.5 and ratio < std.math.inf(f32));
    }
}

test "every count in a segmented control and a tab strip reads on its badge at 4.5 to 1, in light and dark" {
    for (themes[0..2]) |th| {
        var x: Chosen = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Chosen.view), .{ .width = 400, .height = 200, .theme = th });
        defer t.deinit();
        t.settle(1);
        try std.testing.expect(lowest(&t, th.background) >= parts.text_contrast);
    }
}

test "a sidebar's pill count reads on its fill at 4.5 to 1, in light and dark" {
    const Side = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            var sb = @import("sidebar.zig").sidebar(c, "mail", "inbox", .{});
            sb.item("inbox", "Inbox", .{ .count = 4, .count_style = .pill });
            _ = sb.end();
        }
    };
    for (themes[0..2]) |th| {
        var x: Side = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Side.view), .{ .width = 220, .height = 200, .theme = th });
        defer t.deinit();
        t.settle(1);
        try std.testing.expect(lowest(&t, th.background) >= parts.text_contrast);
    }
}

fn checkText(t: *ui.Tester, background: ui.Color, text: []const u8, wanted: ?ui.Color) !void {
    for (t.ctx.nodes.items, 0..) |node, i| switch (node.content) {
        .text => |tx| if (std.mem.eql(u8, tx.str, text)) {
            const fill = fillOf(t, @intCast(i), background);
            const ink = tx.style.color.?;
            if (wanted) |color| return std.testing.expectEqual(color, ink);
            const ratio = parts.contrast(over(ink, fill), fill);
            errdefer std.debug.print("{s} at {d:.2} to 1\n", .{ text, ratio });
            try std.testing.expect(ratio >= parts.text_contrast);
            return;
        },
        else => {},
    };
    return error.TextMissing;
}

test "errors, required marks, invalid chips and inferred badge labels read on their fills" {
    const T = struct {
        field: ui.TextBuffer = .{},
        const explicit = ui.Color.hex(0x93e5ff);
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            var f = @import("form.zig").form(c, .{ .grouped = true });
            const row = f.row("Name", .{ .required = true, .err = "Try again" });
            _ = @import("chips.zig").chipInput(c, &.{"Invalid"}, &x.field, .{ .invalid = &.{true} });
            row.end();
            f.end();
            const bars = @import("bar_list.zig");
            _ = bars.barList(c, &.{
                .{ .label = "Processor", .badge = "CPU", .value = 30 },
                .{ .label = "Graphics", .badge = "GPU", .value = 70 },
                .{ .label = "Custom", .badge = "Own", .badge_color = explicit, .value = 90 },
            }, .{ .ramp = &.{ .hex(0x00ceef), .hex(0xffe479) } });
            _ = bars.barList(c, &.{.{ .label = "Disk", .badge = "SSD", .value = 40 }}, .{});
        }
    };
    for (themes) |th| {
        var x: T = .{};
        defer x.field.deinit();
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 640, .height = 480, .theme = th });
        defer t.deinit();
        t.settle(1);
        for ([_][]const u8{ "*", "Try again", "Invalid", "CPU", "GPU", "SSD" }) |s| try checkText(&t, th.background, s, null);
        try checkText(&t, th.background, "Own", T.explicit);
    }
}

test "a palette's detail and group read on the highlighted row and on the panel" {
    const palette = @import("command_palette.zig");
    const T = struct {
        p: palette.CommandPalette = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            _ = palette.commandPalette(c, &x.p, &.{
                .{ .title = "Open", .detail = "From disk", .group = "Files" },
                .{ .title = "Open recent", .detail = "Recent items", .group = "History" },
            }, .{});
        }
    };
    for (themes) |th| {
        var x: T = .{};
        defer x.p.deinit();
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 800, .height = 620, .theme = th });
        defer t.deinit();
        x.p.show();
        t.settle(1);
        t.typeText("open");
        t.settle(1);
        for ([_][]const u8{ "From disk", "Files", "Recent items", "History" }) |s| try checkText(&t, th.background, s, null);
    }
}
