//! The controls' own buttons: the kit's, which Tab passes by, made
//! focusable and named. Tab reaches one (not a disabled one), Enter or
//! Space presses it, its ring shows as `setFocusRingShows` says, and a
//! screen reader hears its words, not its symbol. Not a control of its
//! own: they go once the kit's buttons take the keyboard and a name.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const kit = nanoui.kit;
const focus = @import("focus.zig");

pub const Options = struct {
    variant: @FieldType(kit.ButtonOptions, "variant") = .default,
    size: kit.Size = .sm,
    /// An SF Symbol before the title, or alone in an `iconButton`.
    icon: []const u8 = "",
    /// What a screen reader calls it; empty takes its title, or else its
    /// `tooltip`.
    label: []const u8 = "",
    /// Shown when the pointer rests on it.
    tooltip: []const u8 = "",
    disabled: bool = false,
    /// A click leaves the keyboard where it was, whatever
    /// `setFocusRingShows` says: for a button that goes as it is pressed,
    /// a toast's.
    keep_keyboard: bool = false,
    /// Multiplies its lengths and its icon, as the control's it is in;
    /// its text zooms with the app.
    scale: f32 = 1,
};

/// A button reading `title`; its interaction, `clicked` by a click, or by
/// Enter or Space while it has the keyboard.
pub fn button(c: *ui.Context, title: []const u8, opts: Options) ui.Interaction {
    // The kit's button is the next box: its index, to make it focusable.
    const index: u32 = @intCast(c.nodes.items.len);
    const was = c.focus;
    const o: kit.ButtonOptions = .{ .variant = opts.variant, .size = opts.size, .icon = opts.icon, .disabled = opts.disabled, .tooltip = opts.tooltip };
    var it = if (title.len == 0) kit.iconButton(c, opts.icon, o) else kit.button(c, title, o);
    // A press on a box that isn't focusable takes the keyboard from where
    // it was; this one is, and says itself where the keyboard goes.
    c.focus = was;
    if (index >= c.nodes.items.len or c.nodes.items[index].id != it.id) return it;
    scaleBox(c, index, opts.scale);
    const name = if (opts.label.len > 0) opts.label else if (title.len > 0) title else opts.tooltip;
    ui.access.describe(c, index, .{ .role = .button, .label = name, .enabled = !opts.disabled });
    if (opts.disabled) return it;
    var own = focus.button(c, index, true);
    if (opts.keep_keyboard and c.input.pressed and was != own.id and c.focus == own.id) {
        c.focus = was;
        own.focused = false;
    }
    if (focus.showRing(c, own.focused)) {
        const n = c.node(index);
        n.style.border = focus.ring(c);
        n.style.border_width = focus.ringWidth(c);
    }
    if (own.clicked and !it.clicked) c.changed = true;
    it.clicked = it.clicked or own.clicked;
    it.focused = own.focused;
    return it;
}

/// A square button showing only `icon`. Name it with `label` or a
/// `tooltip`.
pub fn iconButton(c: *ui.Context, icon: []const u8, opts: Options) ui.Interaction {
    var o = opts;
    o.icon = icon;
    if (o.variant == .default) o.variant = .ghost;
    return button(c, "", o);
}

/// A ✕, `text` in its tooltip and its name to a screen reader: what
/// closes a callout or a toast, at `scale` `k`.
pub fn closeButton(c: *ui.Context, text: []const u8, keep_keyboard: bool, k: f32) ui.Interaction {
    return iconButton(c, "xmark", .{ .size = .xs, .label = text, .tooltip = text, .keep_keyboard = keep_keyboard, .scale = k });
}

/// The kit's button in box `index` at `k` times its lengths: its height,
/// a width in points, its padding, gap and corners, and its icons, which
/// nanoui draws at the size they are given; its text zooms with the app.
pub fn scaleBox(c: *ui.Context, index: u32, k: f32) void {
    if (k == 1) return;
    const s = &c.node(index).style;
    if (s.height == .px) s.height = .{ .px = s.height.px * k };
    if (s.width == .px) s.width = .{ .px = s.width.px * k };
    s.padding = .{ .top = s.padding.top * k, .right = s.padding.right * k, .bottom = s.padding.bottom * k, .left = s.padding.left * k };
    s.gap *= k;
    s.radius *= k;
    var i = c.node(index).first_child;
    while (i < c.nodes.items.len) : (i = c.node(i).next) {
        const n = c.node(i);
        switch (n.content) {
            .icon => |*icon| {
                icon.size *= k;
                if (n.style.width == .px) n.style.width = .{ .px = n.style.width.px * k };
                if (n.style.height == .px) n.style.height = .{ .px = n.style.height.px * k };
            },
            else => {},
        }
    }
}

test "a button is reached by Tab, pressed with Enter or Space, and named by its words" {
    const T = struct {
        clicked: usize = 0,
        disabled: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().gap(8).p(8);
            defer row.end();
            if (iconButton(c, "eye", .{ .label = "Show password", .disabled = x.disabled }).clicked) x.clicked += 1;
            if (closeButton(c, "Close", false, 1).clicked) x.clicked += 10;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 60 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.clicked);
    t.key(.tab);
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 11), x.clicked);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var named: usize = 0;
    for (list.items) |e| if (std.mem.eql(u8, e.label, "Show password") or std.mem.eql(u8, e.label, "Close")) {
        named += 1;
    };
    try std.testing.expectEqual(@as(usize, 2), named);
    // Disabled, Tab passes it by, to the ✕.
    x.disabled = true;
    t.ctx.focus = 0;
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 21), x.clicked);
}

test "a button's lengths and icon follow scale, its text the app's zoom" {
    const T = struct {
        k: f32 = 1,
        fn view(x: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().gap(8).p(8).itemsStart();
            defer row.end();
            _ = iconButton(c, "eye", .{ .label = "Show", .scale = x.k });
            _ = button(c, "Paste", .{ .icon = "doc.on.clipboard", .scale = x.k });
        }
    };
    var rects: [2][2]ui.Rect = undefined;
    var icons: [2][2]f32 = undefined;
    for ([_]f32{ 1, 2 }, 0..) |k, n| {
        var x: T = .{ .k = k };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 120 });
        defer t.deinit();
        t.settle(1);
        var b: usize = 0;
        var i: usize = 0;
        for (t.ctx.nodes.items) |node| {
            if (node.interactive and b < 2) {
                rects[n][b] = t.ctx.rects.get(node.id).?;
                b += 1;
            }
            switch (node.content) {
                .icon => |ic| {
                    icons[n][i] = ic.size;
                    i += 1;
                },
                else => {},
            }
        }
        try std.testing.expectEqual(@as(usize, 2), i);
    }
    // The square twice as large, the titled one twice as tall and wider.
    try std.testing.expectApproxEqAbs(rects[0][0].w * 2, rects[1][0].w, 0.5);
    try std.testing.expectApproxEqAbs(rects[0][0].h * 2, rects[1][0].h, 0.5);
    try std.testing.expectApproxEqAbs(rects[0][1].h * 2, rects[1][1].h, 0.5);
    try std.testing.expect(rects[1][1].w > rects[0][1].w * 1.3);
    for (0..2) |i| try std.testing.expectEqual(icons[0][i] * 2, icons[1][i]);
}

test "a click on a button doesn't count twice, and with .keyboard leaves the keyboard where it was" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        clicked: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().gap(8).p(8);
            defer row.end();
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 120 } });
            if (button(c, "Go", .{}).clicked) x.clicked += 1;
        }
    };
    focus.setRingShows(.keyboard);
    defer focus.setRingShows(.focused);
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 60 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    const field = t.ctx.focus;
    try std.testing.expect(field != 0);
    try t.clickText("Go");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.clicked);
    try std.testing.expectEqual(field, t.ctx.focus);
}
