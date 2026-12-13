//! Tests: the controls' own buttons, labels and progress bars are laid
//! out and painted as nanoui's kit draws its own, box for box, in the
//! light theme and the dark, at rest, under the pointer and pressed: so
//! they sit beside the kit's in an app and look the same. A box's place
//! and size, its fill, edge, corners, shadow, opacity and scale, and its
//! text or icon are compared; what takes the keyboard isn't, as the kit's
//! don't.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const kit = nanoui.kit;
const theme = @import("theme.zig");
const buttons = @import("buttons.zig");
const labels = @import("labels.zig");
const loading = @import("loading.zig");

const Draw = *const fn (c: *ui.Context) void;

const Page = struct {
    draw: Draw,
    fn view(p: *Page, c: *ui.Context) void {
        const root = ui.div(c).column().p(12).gap(8).itemsStart();
        defer root.end();
        p.draw(c);
    }
};

/// Where the pointer is, and whether it is held down.
const Pointer = enum { away, over, pressed };

/// `kit_draw` and `own_draw` lay out and paint the same boxes, in both
/// themes, with the pointer `pointer` on the first box that takes it, and
/// with Reduce Motion if `still`.
fn expectAlike(kit_draw: Draw, own_draw: Draw, pointer: Pointer, still: bool) !void {
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        var a: Page = .{ .draw = kit_draw };
        var b: Page = .{ .draw = own_draw };
        var ta: ui.Tester = undefined;
        try ta.init(std.testing.allocator, .init(&a, Page.view), .{ .width = 480, .height = 120, .theme = th });
        defer ta.deinit();
        var tb: ui.Tester = undefined;
        try tb.init(std.testing.allocator, .init(&b, Page.view), .{ .width = 480, .height = 120, .theme = th });
        defer tb.deinit();
        for ([_]*ui.Tester{ &ta, &tb }) |t| {
            // Both, as nanoui sets them from the system.
            t.ctx.reduce_motion = still;
            t.ctx.reduced_motion = still;
            t.settle(1);
            if (pointer != .away) {
                const r = first(t) orelse return error.NothingToPoint;
                const x = r.x + r.w / 2;
                const y = r.y + r.h / 2;
                if (pointer == .pressed) t.down(x, y) else t.moveTo(x, y);
                t.settle(2);
            }
        }
        try expectSameBoxes(&ta, &tb);
    }
}

/// The first box that takes the pointer.
fn first(t: *ui.Tester) ?ui.Rect {
    for (t.ctx.nodes.items) |n| if (n.interactive) return n.rect;
    return null;
}

fn expectSameBoxes(a: *ui.Tester, b: *ui.Tester) !void {
    const na = a.ctx.nodes.items;
    const nb = b.ctx.nodes.items;
    try std.testing.expectEqual(na.len, nb.len);
    for (na, nb, 0..) |x, y, i| {
        errdefer std.debug.print("box {d} differs\n", .{i});
        try expectRect(x.rect, y.rect);
        try std.testing.expectEqual(x.style.background, y.style.background);
        try std.testing.expectEqual(x.style.gradient, y.style.gradient);
        try std.testing.expectEqual(x.style.border, y.style.border);
        try std.testing.expectEqual(x.style.border_width, y.style.border_width);
        try std.testing.expectEqual(x.style.radius, y.style.radius);
        try std.testing.expectEqual(x.style.shadow, y.style.shadow);
        try std.testing.expectApproxEqAbs(x.style.opacity, y.style.opacity, 1e-4);
        try std.testing.expectApproxEqAbs(x.style.scale, y.style.scale, 1e-4);
        try std.testing.expectEqual(std.meta.activeTag(x.content), std.meta.activeTag(y.content));
        switch (x.content) {
            .text => |tx| {
                try std.testing.expectEqualStrings(tx.str, y.content.text.str);
                try std.testing.expectEqual(tx.style.size, y.content.text.style.size);
                try std.testing.expectEqual(tx.style.weight, y.content.text.style.weight);
                try std.testing.expectEqual(tx.color, y.content.text.color);
            },
            .icon => |ic| {
                try std.testing.expectEqualStrings(ic.name, y.content.icon.name);
                try std.testing.expectEqual(ic.size, y.content.icon.size);
                try std.testing.expectEqual(ic.color, y.content.icon.color);
            },
            else => {},
        }
    }
}

fn expectRect(a: ui.Rect, b: ui.Rect) !void {
    inline for (.{ "x", "y", "w", "h" }) |f| try std.testing.expectApproxEqAbs(@field(a, f), @field(b, f), 0.01);
}

/// A kit button and ours, alike: `variant` and `size` from the kit's
/// names, with `title` and `icon`.
fn Button(comptime variant: buttons.Variant, comptime size: theme.Size, comptime title: []const u8, comptime icon: []const u8, comptime disabled: bool) type {
    return struct {
        fn kits(c: *ui.Context) void {
            const o: kit.ButtonOptions = .{ .variant = @field(@FieldType(kit.ButtonOptions, "variant"), @tagName(variant)), .size = size, .icon = icon, .disabled = disabled };
            _ = if (title.len == 0) kit.iconButton(c, icon, o) else kit.button(c, title, o);
        }
        fn own(c: *ui.Context) void {
            const o: buttons.Options = .{ .variant = variant, .size = size, .icon = icon, .disabled = disabled };
            _ = if (title.len == 0) buttons.iconButton(c, icon, o) else buttons.button(c, title, o);
        }
    };
}

test "the buttons are drawn as the kit's, at rest, under the pointer and pressed" {
    inline for (.{ buttons.Variant.default, .primary, .ghost }) |v| {
        inline for (.{ theme.Size.xs, .sm, .md }) |s| {
            inline for (.{ .{ "Paste", "" }, .{ "Paste", "doc.on.clipboard" }, .{ "", "xmark" } }) |words| {
                const B = Button(v, s, words[0], words[1], false);
                inline for (.{ Pointer.away, .over, .pressed }) |p| try expectAlike(B.kits, B.own, p, false);
            }
        }
    }
}

test "a disabled button is drawn as the kit's, under the pointer too" {
    inline for (.{ buttons.Variant.default, .primary, .ghost }) |v| {
        const B = Button(v, .sm, "Paste", "doc.on.clipboard", true);
        inline for (.{ Pointer.away, .over, .pressed }) |p| try expectAlike(B.kits, B.own, p, false);
    }
}

test "a button holds still under a press with Reduce Motion, as the kit's" {
    const B = Button(.primary, .sm, "Save", "", false);
    try expectAlike(B.kits, B.own, .pressed, true);
}

test "tags are drawn as the kit's" {
    const T = struct {
        fn kits(c: *ui.Context) void {
            kit.tag(c, "Neutral", .{});
            kit.tag(c, "+8%", .{ .status = .success, .size = .xs, .pill = true });
            kit.tag(c, "-3%", .{ .status = .danger, .size = .md });
        }
        fn own(c: *ui.Context) void {
            labels.tag(c, "Neutral", .{});
            labels.tag(c, "+8%", .{ .status = .success, .size = .xs, .pill = true });
            labels.tag(c, "-3%", .{ .status = .danger, .size = .md });
        }
    };
    try expectAlike(T.kits, T.own, .away, false);
}

test "key caps are drawn as the kit's small ones" {
    const T = struct {
        const all = [_][]const u8{ "⌘⇧P", "Ctrl+Shift+K", "Ctrl++", "G G", "Esc", "↑", "Enter", "Left", "F5" };
        fn kits(c: *ui.Context) void {
            for (all) |k| kit.kbdWith(c, k, .{ .size = .sm });
        }
        fn own(c: *ui.Context) void {
            for (all) |k| labels.keys(c, k);
        }
    };
    try expectAlike(T.kits, T.own, .away, false);
}

test "a progress bar is drawn as the kit's, part full, empty, full and unknown under Reduce Motion" {
    const T = struct {
        fn kits(c: *ui.Context) void {
            kit.progress(c, 0.4, .{ .height = 4, .width = .{ .px = 120 } });
            kit.progress(c, 0, .{ .height = 2 });
            kit.progress(c, 1, .{ .width = .auto });
            kit.progress(c, null, .{ .height = 4, .width = .{ .px = 120 } });
        }
        fn own(c: *ui.Context) void {
            loading.progress(c, 0.4, .{ .height = 4, .width = .{ .px = 120 } });
            loading.progress(c, 0, .{ .height = 2 });
            loading.progress(c, 1, .{ .width = .auto });
            loading.progress(c, null, .{ .height = 4, .width = .{ .px = 120 } });
        }
    };
    try expectAlike(T.kits, T.own, .away, true);
}
