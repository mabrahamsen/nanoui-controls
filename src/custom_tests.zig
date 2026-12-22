//! The tests of the parts for building controls, used from outside as an
//! app would: a tile that is a button in a surface, a list that takes the
//! keyboard for its rows and moves with the arrows, and a label that
//! measures itself.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const controls = @import("controls.zig");
const custom = controls.custom;

/// The app's ring, a color nothing else is drawn in.
const ring: ui.Color = .hex(0xff00ff);

/// A tile of the app's own: a button in a surface, its ring drawn when
/// the controls' would be, dimmed when disabled.
const Tile = struct {
    card: controls.Surface = .{},
    disabled: bool = false,
    clicks: usize = 0,
    focused: bool = false,
    box: u32 = 0,

    fn view(x: *Tile, c: *ui.Context) void {
        const root = ui.div(c).column().w(240).p(8).gap(8);
        defer root.end();
        _ = buttons.button(c, "Before", .{});
        var box = custom.surface(c, x.card, .{ .fill = custom.tokens(c).surface, .px = 10, .py = 8, .width = .{ .px = 120 } });
        defer box.end();
        x.box = box.index;
        if (x.disabled) box = box.opacity(custom.dimmed);
        const it = custom.button(c, box.index, .{ .disabled = x.disabled });
        x.focused = it.focused;
        if (custom.showRing(c, it.focused)) box = box.border(custom.ring(c)).borderW(custom.ringWidth(c));
        if (it.clicked) x.clicks += 1;
        ui.text(c, "Tile", .{});
    }
};

fn startTile(x: *Tile, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Tile.view), .{ .width = 300, .height = 200 });
    t.ctx.focus_ring = .{ .color = ring, .width = 3 };
    t.settle(1);
}

test "a box made a button in a surface: Tab reaches it, Enter clicks it, and its ring is the app's" {
    var x: Tile = .{ .card = .{ .px = 14 } };
    var t: ui.Tester = undefined;
    try startTile(&x, &t);
    defer t.deinit();
    // The caller's surface over the control's own, its lengths as given.
    const n = t.ctx.nodes.items[x.box];
    try std.testing.expectEqual(@as(f32, 14), n.style.padding.left);
    try std.testing.expectEqual(@as(f32, 8), n.style.padding.top);
    try std.testing.expectEqual(ui.Length{ .px = 120 }, n.style.width);
    t.key(.tab);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(x.focused);
    try std.testing.expectEqual(ring, t.ctx.nodes.items[x.box].style.border.?);
    try std.testing.expectEqual(@as(f32, 3), t.ctx.nodes.items[x.box].style.border_width);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.clicks);
    try t.clickText("Tile");
    try std.testing.expectEqual(@as(usize, 2), x.clicks);
}

test "with rings for the keyboard only, a click on the box acts and leaves the keyboard where it was" {
    controls.setFocusRingShows(.keyboard);
    defer controls.setFocusRingShows(.focused);
    var x: Tile = .{};
    var t: ui.Tester = undefined;
    try startTile(&x, &t);
    defer t.deinit();
    try t.clickText("Tile");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.clicks);
    try std.testing.expect(!x.focused);
    try std.testing.expect(t.ctx.nodes.items[x.box].style.border == null);
}

test "a disabled box is dimmed as the controls dim, passed by Tab and takes no click" {
    var x: Tile = .{ .disabled = true };
    var t: ui.Tester = undefined;
    try startTile(&x, &t);
    defer t.deinit();
    try std.testing.expectEqual(custom.dimmed, t.ctx.nodes.items[x.box].style.opacity);
    t.key(.tab);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(!x.focused);
    try t.clickText("Tile");
    try std.testing.expectEqual(@as(usize, 0), x.clicks);
}

test "a button that isn't a stop for Tab still takes a click" {
    const T = struct {
        clicks: usize = 0,
        focused: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).w(80).h(30);
            const it = custom.button(c, box.index, .{ .tab_stop = false });
            box.end();
            x.focused = x.focused or it.focused;
            if (it.clicked) x.clicks += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(!x.focused);
    t.click(40, 15);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.clicks);
}

/// A list of the app's own: a stop for Tab whose clicks go to its rows,
/// moving with Up and Down, its keys taken before the app's shortcuts.
const List = struct {
    chosen: usize = 0,
    wants: bool = true,
    focused: bool = false,

    fn view(x: *List, c: *ui.Context) void {
        const box = ui.div(c).column().w(200).p(4);
        defer box.end();
        const own = custom.takeIf(c, box, x.wants);
        x.focused = own.focused;
        if (own.focused) {
            custom.keysOf(c, &.{ .up, .down });
            if (c.input.key) |k| switch (k) {
                .up => x.chosen -|= 1,
                .down => x.chosen = @min(x.chosen + 1, 2),
                else => {},
            };
        }
        for (0..3) |i| {
            ui.keyInt(c, i);
            const row = ui.div(c).row().p(4).control();
            if (row.clicked()) {
                x.chosen = i;
                controls.custom.focusOn(c, own.id);
            }
            ui.text(c, c.print("Row {d}", .{i}), .{});
            row.end();
        }
    }
};

test "a box that takes the keyboard for its rows, its keys its own before the app's shortcuts" {
    var x: List = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, List.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    // Without the keyboard, Down is the app's shortcut.
    try std.testing.expect(!t.shortcut(.{ .key = ui.Shortcut.down }));
    try t.clickText("Row 1");
    t.settle(1);
    try std.testing.expect(x.focused);
    try std.testing.expectEqual(@as(usize, 1), x.chosen);
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.down }));
    try std.testing.expectEqual(@as(usize, 2), x.chosen);
    t.key(.up);
    try std.testing.expectEqual(@as(usize, 1), x.chosen);
    // Not wanting the keyboard, it gives it up and Tab passes it.
    x.wants = false;
    t.settle(1);
    try std.testing.expect(!x.focused);
}

/// A label that knows its box's width from the last frame, and whether
/// its text was cut short.
const Measured = struct {
    width: f32 = 300,
    room: ?f32 = null,
    cut: bool = false,

    fn view(x: *Measured, c: *ui.Context) void {
        const root = ui.div(c).column().w(x.width);
        defer root.end();
        const box = ui.div(c).row().wFull();
        defer box.end();
        x.room = if (custom.lastSize(c, box.index)) |s| s.w else null;
        const style: ui.TextStyle = .{ .truncate = .ellipsis };
        ui.text(c, "A label long enough to be cut short", style);
        x.cut = custom.cutOff(c, "A label long enough to be cut short", style);
    }
};

test "a box's size from the last frame, a frame drawn at once when it changes, and text cut short" {
    var x: Measured = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Measured.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(?f32, 300), x.room);
    try std.testing.expect(!x.cut);
    // Narrowed by the app's own state, with no other event: the frame that
    // lays it out still reads the old width, and nanoui draws the next,
    // which reads the new.
    x.width = 80;
    t.frame();
    try std.testing.expectEqual(@as(?f32, 300), x.room);
    try std.testing.expect(t.ctx.animating);
    t.settle(1);
    try std.testing.expectEqual(@as(?f32, 80), x.room);
    // Once the size holds, no more frames are asked for.
    try std.testing.expect(!t.ctx.animating);
    try std.testing.expect(x.cut);
}

test "a length in points takes scale, one relative to the parent doesn't" {
    try std.testing.expectEqual(ui.Length{ .px = 24 }, custom.scaled(.{ .px = 12 }, 2));
    try std.testing.expectEqual(ui.Length.fill, custom.scaled(.fill, 2));
}

test "the theme's colors and the type scale are the controls' own" {
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 10, .height = 10 });
    defer t.deinit();
    const theme = @import("theme.zig");
    try std.testing.expectEqual(theme.tokens(&t.ctx), custom.tokens(&t.ctx));
    try std.testing.expectEqual(@import("design.zig").text(.sm), custom.textSize(.sm));
    try std.testing.expect(custom.textSize(.lg) > custom.textSize(.sm));
}

test "a disabled button takes no activation of any kind, and is still hovered" {
    const T = struct {
        disabled: bool = true,
        acted: usize = 0,
        hovered: bool = false,
        id: u64 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).w(80).h(30);
            const it = custom.button(c, box.index, .{ .disabled = x.disabled });
            box.end();
            x.id = it.id;
            x.hovered = it.hovered;
            if (it.pressed or it.clicked or it.double_clicked or it.right_pressed or it.right_clicked or
                it.middle_clicked or it.secondary_clicked or it.focused) x.acted += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.settle(1);
    t.click(40, 15);
    t.settle(1);
    t.doubleClick(40, 15);
    t.settle(1);
    t.rightClick(40, 15);
    t.settle(1);
    t.secondaryClick(40, 15);
    t.settle(1);
    t.middleClick(40, 15);
    t.settle(1);
    t.ctx.a11yPress(x.id);
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.acted);
    t.moveTo(40, 15);
    t.settle(1);
    try std.testing.expect(x.hovered);
    // Enabled, the same click acts.
    x.disabled = false;
    t.settle(1);
    t.click(40, 15);
    t.settle(1);
    try std.testing.expect(x.acted > 0);
}

/// An app that says a message of its own in the frame a toast appears,
/// before the toast or after it.
const Said = struct {
    toasts: controls.Toasts = .{},
    message: []const u8 = "Name missing",
    after: bool = false,
    direct: bool = false,
    /// The message has come.
    come: bool = false,
    ok: ?bool = null,

    fn view(x: *Said, c: *ui.Context) void {
        if (x.after) _ = controls.toasts(c, &x.toasts, .{});
        if (x.come and x.ok != true) {
            if (x.direct) ui.access.announce(c, x.message) else x.ok = custom.announce(c, x.message);
        }
        if (!x.after) _ = controls.toasts(c, &x.toasts, .{});
    }

    /// What a screen reader is told after the frame a toast appears in.
    fn heard(x: *Said, t: *ui.Tester) ![]const u8 {
        try t.init(std.testing.allocator, .init(x, Said.view), .{ .width = 700, .height = 400 });
        _ = x.toasts.show("Sync done", .{});
        x.come = true;
        t.ctx.access.screen_reader = true;
        t.frame();
        return t.ctx.access.announcement[0..t.ctx.access.announcement_len];
    }
};

test "an app's announcement is joined with a control's, before it or after it" {
    for ([_]bool{ false, true }, [_][]const u8{ "Name missing. Sync done", "Sync done. Name missing" }) |after, want| {
        var x: Said = .{ .after = after };
        var t: ui.Tester = undefined;
        defer t.deinit();
        try std.testing.expectEqualStrings(want, try x.heard(&t));
        try std.testing.expectEqual(@as(?bool, true), x.ok);
    }
    // nanoui's own replaces what was there.
    var x: Said = .{ .after = true, .direct = true };
    var t: ui.Tester = undefined;
    defer t.deinit();
    try std.testing.expectEqualStrings("Name missing", try x.heard(&t));
}

test "an app's announcement that doesn't fit after a control's is refused, for the next frame" {
    var x: Said = .{ .after = true, .message = &@as([250]u8, @splat('a')) };
    var t: ui.Tester = undefined;
    defer t.deinit();
    try std.testing.expectEqualStrings("Sync done", try x.heard(&t));
    try std.testing.expectEqual(@as(?bool, false), x.ok);
    try std.testing.expect(t.ctx.frame_in != null);
}

test "a control's height is its button's at each size" {
    for (std.enums.values(controls.Size)) |size| {
        const Screen = struct {
            size: controls.Size,
            box: u32 = 0,
            fn view(s: *@This(), c: *ui.Context) void {
                const root = ui.div(c).column().itemsStart();
                defer root.end();
                const row = ui.div(c).row();
                defer row.end();
                s.box = row.index;
                _ = controls.button(c, "Go", .{ .size = s.size });
            }
        };
        var s: Screen = .{ .size = size };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&s, Screen.view), .{ .width = 200, .height = 100 });
        defer t.deinit();
        t.settle(1);
        try std.testing.expectApproxEqAbs(custom.controlHeight(size), t.ctx.rects.get(t.ctx.node(s.box).id).?.h, 0.01);
    }
}
