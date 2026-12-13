//! A stat: a figure to read at a glance, in a tile. Its label, the figure
//! large, how it changed (a kit tag in the color of its status), and a
//! trend of its history under it. A dashboard's row of them says how
//! things stand.
//!
//! The figure can have a unit after it and a line of detail under it, the
//! label a dot in the color of a chart's series it reads, and it shows a
//! spinner while it is loading; `statButton` is a stat that can be
//! clicked, to lead to more.
//!
//!     controls.stat(c, "Requests", "12,480", .{ .change = "+8%", .change_status = .success, .history = per_minute });
//!     controls.stat(c, "Peak", "87", .{ .unit = "%", .detail = "over the last hour" });
//!     if (controls.statButton(c, "Alerts", "3", .{}).clicked) show(.alerts);
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const labels = @import("labels.zig");
const loading = @import("loading.zig");
const tips = @import("tooltip.zig");
const focus = @import("focus.zig");
const surface = @import("surface.zig");
const Surface = surface.Surface;
const trend_mod = @import("trend.zig");
const shape_mod = @import("shape.zig");
const parts = @import("parts.zig");
const measure = @import("measure.zig");

pub const Options = struct {
    /// How it changed ("+8%", "−2 since yesterday"), in a tag beside the
    /// figure; empty shows none.
    change: []const u8 = "",
    /// The change's color: success for good news, danger for bad, as the
    /// kit's statuses.
    change_status: theme.Status = .neutral,
    /// Readings to draw as a trend under the figure, oldest first from
    /// `history_head`; empty draws none.
    history: []const f32 = &.{},
    history_head: usize = 0,
    /// The trend's slots; 0 takes the history's length.
    history_capacity: usize = 0,
    /// The trend's color; null takes the theme's accent.
    history_color: ?ui.Color = null,
    /// The trend's scale, as a trend takes it: `history_max` rising to the
    /// history's peak unless `history_fixed_max`, null taking the peak.
    history_min: f32 = 0,
    history_max: ?f32 = 1,
    history_fixed_max: bool = false,
    /// The trend's colors by height, as a trend's `ramp`; over `history_color`.
    history_ramp: []const ui.Color = &.{},
    /// The figure in a status's color, for one that says how something
    /// stands ("Degraded" in the warning color), in the shade of it that
    /// reads as text, as a pill's label is.
    value_status: theme.Status = .neutral,
    /// The figure's color, over `value_status`'s, used as given; null
    /// takes the status's, or the theme's text.
    value_color: ?ui.Color = null,
    /// The figure's size, as the kit's: `.md` draws it at twice the kit's
    /// text at that size. At `.xs` without a `card`, it is a compact
    /// reading: the label a caption, and the figure a point over the kit's
    /// text, for readings packed in rows ("FILES 312 · SIZE 4.2 GB").
    size: theme.Size = .md,
    /// The figure's size in points, over `size`'s; the label and the
    /// detail keep theirs.
    text_size: ?f32 = null,
    /// The label and the detail wrap within the stat's width; otherwise
    /// they are cut short with "…", and show whole in a tooltip.
    wrap: bool = false,
    /// The figure in the monospaced font, so figures line up.
    mono: bool = false,
    /// The parent's width by default; in a row, a share of the room the
    /// rest leaves. A width in points is multiplied by `scale`.
    width: ui.Length = .fill,
    /// Its tile: the theme's surface, border and radius and 12 points of
    /// padding, unless it says; null draws none, and the stat sits on what
    /// it is drawn on.
    card: ?Surface = .{},
    /// After the figure, smaller and muted, on its line: "87" then "%".
    unit: []const u8 = "",
    /// A line of muted text under the figure: "over the last hour".
    detail: []const u8 = "",
    /// A dot before the label in this color, the color of the series the
    /// stat reads in a chart beside it; null draws none.
    key: ?ui.Color = null,
    /// A spinner in place of the figure, which isn't known yet: a figure
    /// still loading never reads as 0. On only while a request for it is out: off when nothing
    /// was asked and when the request failed. While it is on, nanoui
    /// draws the window at every refresh of the display.
    loading: bool = false,
    /// What a screen reader says while it is loading.
    loading_text: []const u8 = "loading",
    /// Multiplies its lengths but not its text, as the charts'.
    scale: f32 = 1,
};

/// Draws the stat `label` reading `value`.
pub fn stat(c: *ui.Context, label: []const u8, value: []const u8, opts: Options) void {
    const box = open(c, opts, false);
    defer box.end();
    const cut = draw(c, box, label, value, opts, false);
    if (cut.len > 0) tips.show(c, parts.still(c, box), cut, .{});
}

/// Draws the stat `label` reading `value` as something to click, which
/// leads to more: the tile lightens under the pointer, shows a pointing
/// hand, and takes the keyboard as a button does (Tab, then Enter or
/// Space). A screen reader hears it as a button.
pub fn statButton(c: *ui.Context, label: []const u8, value: []const u8, opts: Options) ui.Interaction {
    const t = theme.tokens(c);
    var box = open(c, opts, true);
    defer box.end();
    const it = focus.button(c, box.index, true);
    if (it.hovered) {
        core.hand(c, true);
        box = box.bg(if (opts.card != null) t.surface_hover else t.surface_hover.alpha(design.wash.hovered));
    }
    // Enter or Space clicks it while it has the keyboard, as nanoui
    // clicks any focusable box.
    if (focus.showRing(c, it.focused)) box = box.border(focus.ring(c)).borderW(focus.ringWidth(c));
    const cut = draw(c, box, label, value, opts, true);
    var tip = it;
    tip.hovered = it.hovered and cut.len > 0;
    tips.show(c, tip, cut, .{});
    return it;
}

/// The stat's box: a tile, or padding enough to light up when it can be
/// clicked.
fn open(c: *ui.Context, opts: Options, clickable: bool) ui.Div {
    const t = theme.tokens(c);
    const k = opts.scale;
    if (opts.card) |card| {
        const box = surface.open(c, card, .{ .fill = t.surface, .border = t.border, .px = 12, .py = 12, .gap = 4, .scale = k });
        if (card.width == null) c.node(box.index).style.width = surface.scaled(opts.width, k);
        return box;
    }
    var box = ui.div(c).column().gap(@as(f32, if (compact(opts)) 3 else 4) * k);
    c.node(box.index).style.width = surface.scaled(opts.width, k);
    if (clickable) box = box.p(6 * k).rounded(shape_mod.corner(t.radius) * k);
    return box;
}

/// A compact reading: a caption over a figure a point over the kit's text.
fn compact(opts: Options) bool {
    return opts.size == .xs and opts.card == null;
}

/// Draws the stat in `box`, and returns its label and detail where they
/// were cut short, to show whole in a tooltip; empty when neither was.
fn draw(c: *ui.Context, box: ui.Div, label: []const u8, value: []const u8, opts: Options, clickable: bool) []const u8 {
    const t = theme.tokens(c);
    const figure = if (opts.loading) opts.loading_text else if (opts.unit.len > 0) c.print("{s} {s}", .{ value, opts.unit }) else value;
    ui.access.describe(c, box.index, .{
        .role = if (clickable) .button else .static_text,
        .label = label,
        .value = if (opts.change.len > 0 and !opts.loading) c.print("{s}, {s}", .{ figure, opts.change }) else figure,
        // The detail says what the figure is of: "over the last hour".
        .hint = opts.detail,
    });
    // Compact, the label is a caption, as `caption` draws one.
    const small = compact(opts);
    const label_style: ui.TextStyle = if (small)
        .{ .size = design.text(opts.size) - 1, .weight = .semibold, .color = t.muted }
    else
        .{ .size = design.text(opts.size) - 1.5, .color = t.muted };
    var label_cut = false;
    if (opts.key) |color| {
        const head = ui.div(c).row().wFull().itemsCenter().gap(6 * opts.scale);
        defer head.end();
        ui.div(c).w(6 * opts.scale).h(6 * opts.scale).roundedFull().bg(color).end();
        // The label takes the room the dot leaves; wrapping text gives
        // back what it doesn't need.
        const room = if (opts.wrap) ui.div(c).column() else ui.div(c).column().w(0).grow();
        defer room.end();
        label_cut = line(c, label, label_style, opts.wrap);
    } else label_cut = line(c, label, label_style, opts.wrap);
    const value_color = opts.value_color orelse parts.readable(t, parts.statusColor(t, opts.value_status, null, .text), 0);
    {
        const size = opts.text_size orelse if (small) design.text(opts.size) + 1 else design.text(opts.size) * 2;
        const row = ui.div(c).row().itemsCenter().gap(8 * opts.scale);
        defer row.end();
        if (opts.loading) {
            // As tall as the figure's line, or the spinner where it is the
            // taller, at `scale`.
            const slot = ui.div(c).h(@max(@round(size * 1.2), @round(size * 0.7)) * opts.scale).row().itemsCenter();
            defer slot.end();
            loading.spinner(c, .{ .size = @round(size * 0.7) * opts.scale });
        } else if (opts.unit.len > 0) {
            // The unit on the figure's line, at its foot.
            const fig = ui.div(c).row().itemsEnd().gap(3 * opts.scale);
            defer fig.end();
            ui.text(c, value, .{ .size = size, .weight = .semibold, .mono = opts.mono, .color = value_color });
            const u = ui.div(c).pb(@round(size * 0.12) * opts.scale);
            defer u.end();
            ui.text(c, opts.unit, .{ .size = @round(size * 0.55), .weight = .medium, .color = t.muted });
        } else ui.text(c, value, .{ .size = size, .weight = .semibold, .mono = opts.mono, .color = value_color });
        if (opts.change.len > 0 and !opts.loading) labels.tag(c, opts.change, .{ .status = opts.change_status, .size = .xs, .pill = true });
    }
    const detail_cut = opts.detail.len > 0 and line(c, opts.detail, .{ .size = design.text(opts.size) - 1.5, .color = t.muted }, opts.wrap);
    if (opts.history.len > 0) {
        ui.div(c).h(2 * opts.scale).end();
        _ = trend_mod.trend(c, opts.history, .{
            .capacity = if (opts.history_capacity > 0) opts.history_capacity else opts.history.len,
            .head = opts.history_head,
            .height = .{ .px = @round(design.height(opts.size) * 0.85) },
            .color = opts.history_color,
            .min = opts.history_min,
            .max = opts.history_max,
            .fixed_max = opts.history_fixed_max,
            .ramp = opts.history_ramp,
            .scale = opts.scale,
        });
    }
    if (label_cut and detail_cut) return c.print("{s} — {s}", .{ label, opts.detail });
    return if (label_cut) label else if (detail_cut) opts.detail else "";
}

/// `text` in `style` on its own line in the room it has: wrapped with
/// `wrap`, else cut short with "…" where the room ends. Returns whether
/// it was cut short where the last frame laid it out.
fn line(c: *ui.Context, text: []const u8, style: ui.TextStyle, wrap: bool) bool {
    var s = style;
    if (wrap) {
        s.wrap = true;
        ui.text(c, text, s);
        return false;
    }
    s.truncate = .ellipsis;
    const room = ui.div(c).row().wFull();
    defer room.end();
    ui.text(c, text, s);
    return measure.cutOff(c, text, style);
}

test "a stat says its label, figure and change, and a screen reader hears them as one" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(240);
            defer root.end();
            stat(c, "Requests", "12,480", .{ .change = "+8%", .change_status = .success, .history = &.{ 1, 3, 2, 5 } });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(t.hasText("Requests") and t.hasText("12,480") and t.hasText("+8%"));
    // The figure is larger than its label.
    try std.testing.expect(t.findText("12,480").?.h > t.findText("Requests").?.h);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 1), list.items.len);
    try std.testing.expectEqualStrings("Requests", list.items[0].label);
    try std.testing.expectEqualStrings("12,480, +8%", list.items[0].value);
}

test "a stat's detail is its hint to a screen reader, a button's too" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(240);
            defer root.end();
            stat(c, "Requests", "42", .{ .detail = "over the last hour" });
            _ = statButton(c, "Errors", "3", .{ .detail = "since midnight" });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 2), list.items.len);
    try std.testing.expectEqualStrings("42", list.items[0].value);
    try std.testing.expectEqualStrings("over the last hour", list.items[0].hint);
    try std.testing.expectEqual(ui.access.Role.button, list.items[1].role);
    try std.testing.expectEqualStrings("since midnight", list.items[1].hint);
}

test "a stat without a change or a history draws neither" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            stat(c, "Uptime", "14 days", .{ .card = null });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 120 });
    defer t.deinit();
    t.settle(1);
    var backgrounds: usize = 0;
    for (t.ctx.nodes.items[1..]) |node| backgrounds += @intFromBool(node.style.background != null);
    try std.testing.expectEqual(@as(usize, 0), backgrounds);
}

test "a stat's figure takes value_color, and the theme's text without it" {
    const T = struct {
        color: ?ui.Color = null,
        fn view(x: *@This(), c: *ui.Context) void {
            stat(c, "Thermal", "Nominal", .{ .card = null, .value_color = x.color });
        }
        fn figure(t: *ui.Tester) ui.Color {
            for (t.ctx.nodes.items) |node| switch (node.content) {
                .text => |tx| if (std.mem.eql(u8, tx.str, "Nominal")) return tx.style.color.?,
                else => {},
            };
            unreachable;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 120 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(theme.tokens(&t.ctx).foreground, T.figure(&t));
    x.color = theme.tokens(&t.ctx).success;
    t.settle(1);
    try std.testing.expectEqual(theme.tokens(&t.ctx).success, T.figure(&t));
}

test {
    _ = @import("stat_tests.zig");
}
