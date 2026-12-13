//! The controls' own buttons, in their look: a variant (`.default`,
//! `.primary` or `.ghost`), a size, an icon before the title or alone.
//! Tab reaches one (not a disabled one), Enter or Space presses it, its
//! ring shows as `setFocusRingShows` says, a screen reader hears its
//! words, not its symbol, and its lengths follow the control's `scale`.
//! Hover lightens it, a press gives a little and it springs back (held
//! still under Reduce Motion). Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const shape_mod = @import("shape.zig");
const tips = @import("tooltip.zig");
const focus = @import("focus.zig");
const parts = @import("parts.zig");

pub const Variant = enum {
    /// The surface, edged and lifted a little.
    default,
    /// The accent, its words in the accent's text.
    primary,
    /// Clear until the pointer is on it.
    ghost,
};

pub const Options = struct {
    variant: Variant = .default,
    size: theme.Size = .sm,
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
    /// Reached by Tab. False where the control around it takes the
    /// keyboard and moves through its buttons itself (a pager's); a click
    /// still clicks it.
    tab_stop: bool = true,
    /// Said to a screen reader to be the one chosen (a pager's page).
    selected: bool = false,
    /// As wide as the box it is in, its words centered with no padding
    /// (a pager's number in its slot).
    fill: bool = false,
    /// Multiplies its lengths and its icon, as the control's it is in;
    /// its text zooms with the app.
    scale: f32 = 1,
};

/// A button reading `title`; its interaction, `clicked` by a click, or by
/// Enter or Space while it has the keyboard.
pub fn button(c: *ui.Context, title: []const u8, opts: Options) ui.Interaction {
    const t = theme.tokens(c);
    const k = opts.scale;
    const size = design.text(opts.size);
    const h = design.height(opts.size) * k;
    var d = ui.div(c).row().itemsCenter().justifyCenter().gap(size * 0.45 * k).control().h(h).rounded(shape_mod.corner(t.radius) * k);
    d = if (opts.fill) d.wFull() else if (title.len == 0) d.w(h) else d.px(size * 0.95 * k);
    const n = c.node(d.index);
    const was = core.focused(c);
    var it = if (opts.disabled) d.interaction() else focus.button(c, d.index, opts.tab_stop);
    if (opts.keep_keyboard and c.input.pressed and was != it.id and core.focused(c) == it.id) {
        core.focusOn(c, was);
        it.focused = false;
    }
    {
        defer d.end();
        const name = if (opts.label.len > 0) opts.label else if (title.len > 0) title else opts.tooltip;
        ui.access.describe(c, d.index, .{ .role = .button, .label = name, .enabled = !opts.disabled, .selected = opts.selected });
        const live = !opts.disabled;
        const hover = c.animate(it.id, 0, if (live and it.hovered) 1 else 0, 20);
        const press = c.animate(it.id, 1, if (live and it.pressed) 1 else 0, 30);
        // Hover and a press move the accent away from its words, darker
        // under light words and lighter under dark ones, so they read at
        // least as well as at rest; hover fills the others, and a press
        // darkens the surface.
        const away: ui.Color = if (parts.contrast(t.primary_foreground, .black) > parts.contrast(t.primary_foreground, .white)) .black else .white;
        n.style.background = switch (opts.variant) {
            .primary => t.primary.mix(away, hover * 0.06 + press * 0.12),
            .default => t.surface.mix(t.surface_hover, hover).mix(t.border, press * 0.5),
            .ghost => t.surface_hover.alpha(hover * t.surface_hover.a),
        };
        if (opts.variant == .default) {
            n.style.border = t.border;
            n.style.shadow = design.raised.of(t, 1);
        }
        if (focus.showRing(c, it.focused)) {
            n.style.border = focus.ring(c);
            n.style.border_width = focus.ringWidth(c);
        }
        // Disabled and enabled fade into each other.
        n.style.opacity = ui.motion.number(c, "opacity", if (opts.disabled) focus.dimmed else 1, .{ .tween = .{ .duration = design.motion.fade, .ease = .ease_out } });
        const scale_to: f32 = if (core.reducedMotion(c) or !live) 1 else if (it.pressed) 0.965 else 1;
        n.style.scale = if (core.reducedMotion(c)) 1 else ui.motion.number(c, "scale", scale_to, .{ .spring = design.motion.press });
        const fg = if (opts.variant == .primary) t.primary_foreground else t.foreground;
        // Alone, the symbol is centered in the whole square, by its drawn
        // bounds rather than its advance and baseline.
        if (opts.icon.len > 0) ui.icon(c, opts.icon, .{ .size = size * k, .weight = .medium, .color = fg, .frame = if (title.len == 0 and !opts.fill) h else null });
        if (title.len > 0) ui.text(c, title, .{ .size = size, .weight = .medium, .color = fg });
    }
    if (opts.tooltip.len > 0) tips.show(c, it, opts.tooltip, .{});
    // Disabled: hovered, for its tooltip, and no activation of any kind.
    if (opts.disabled) it = .{ .id = it.id, .rect = it.rect, .hovered = it.hovered, .pressed = false, .clicked = false, .focused = false };
    if (it.clicked) c.changed = true;
    return it;
}

/// A square button showing only `icon`, ghost unless it says, named by
/// its `label` or else its `tooltip`: one of them is needed, as a screen
/// reader would otherwise hear the symbol's name.
pub fn iconButton(c: *ui.Context, icon: []const u8, opts: Options) ui.Interaction {
    if (opts.label.len == 0 and opts.tooltip.len == 0) @panic("iconButton: name it with `label` or `tooltip`");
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
