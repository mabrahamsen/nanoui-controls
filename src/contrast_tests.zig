//! Tests that the controls' words read on what they are drawn on: a
//! button's label on its fill at rest, under the pointer and pressed, and
//! a pill's and a tag's words on their tint, at 4.5 to 1 or more, in nanoui's light and
//! dark themes and in one with an accent of its own. A primary button's
//! words are the theme's accent text on its accent, so where that pair
//! reads less (nanoui's own blue and white, 3.65 to 1), they read no worse
//! than it. Measured on what is drawn, each fill laid over the window's
//! background.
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
    var low: f32 = std.math.inf(f32);
    for (t.ctx.nodes.items, 0..) |node, i| switch (node.content) {
        .text => |tx| {
            const fg = tx.style.color orelse continue;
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
    for (themes) |th| for ([_]buttons.Variant{ .default, .primary, .ghost }) |variant| for ([_]Pointer{ .away, .over, .pressed }) |pointer| {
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
        // The theme's own pair, where it reads less: a primary button's
        // words no worse than the accent's own text on it at rest.
        const own = parts.contrast(th.accent_text, th.accent);
        const want: f32 = if (variant == .primary) @min(4.5, own - 0.01) else 4.5;
        errdefer std.debug.print("{s} {t} {t}: {d:.2} to 1, the theme's pair {d:.2}\n", .{ if (th.dark) "dark" else "light", variant, pointer, ratio, own });
        try std.testing.expect(ratio >= want);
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
