//! A sidebar row's count: a number at the row's end, as muted text or a
//! pill, a dot at its icon's corner when the sidebar is narrowed, or a
//! spinner in either place while it is loading. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const shape_mod = @import("shape.zig");
const design = @import("design.zig");
const loading = @import("loading.zig");
const parts = @import("parts.zig");
const sidebar = @import("sidebar.zig");
const Item = sidebar.Item;

/// The count's color: the caller's `count_color`, the selection's `tint`
/// for a pill, or the theme's muted text, in a shade that reads at 4.5:1
/// on the selected row (`on`), tinted at 12% over the background or a
/// surface.
pub fn countColor(t: theme.Tokens, opts: Item, on: bool, tint: ui.Color) ui.Color {
    if (opts.count_color) |col| return col;
    if (opts.count_style == .pill) return tint;
    if (!on) return t.muted;
    return parts.readableOn(t, t.muted, &.{ parts.over(t.background, tint.alpha(design.wash.selected)), parts.over(t.surface, tint.alpha(design.wash.selected)) });
}

/// Draws the count of a row whose text is `text` points at the end of
/// the row, in `color`: right-aligned where the count goes, so a spinner
/// becoming a count doesn't move the label.
pub fn count(c: *ui.Context, opts: Item, text: f32, k: f32, color: ui.Color) void {
    if (opts.loading) {
        loading.spinner(c, .{ .size = @round(text - 2) * k, .color = color });
        return;
    }
    const n = opts.count orelse return;
    if (opts.count_style == .pill) {
        const t = theme.tokens(c);
        const p = shape_mod.capsule(ui.div(c).h(@round(text * 1.25) * k).px(@round(text * 0.45) * k), shape_mod.corner(5) * k).bg(pillFill(t, opts, color)).center();
        defer p.end();
        ui.textf(c, .{ .size = text - 2, .weight = .semibold, .color = pillInk(t, opts, color) }, "{d}", .{n});
    } else ui.textf(c, .{ .size = text - 2, .mono = true, .color = color }, "{d}", .{n});
}

/// A pill's fill for `color`: the caller's `count_color` as given, or the
/// selection's tint shaded until the theme's `primary_foreground` reads on
/// it at 4.5:1, as a chosen tab's count is.
fn pillFill(t: theme.Tokens, opts: Item, color: ui.Color) ui.Color {
    if (opts.count_color != null) return color;
    return parts.readableFill(color, t.primary_foreground);
}

/// The figure on a pill filled with `fill`: the theme's
/// `primary_foreground`, as on the selection's tint, or on the caller's
/// `count_color` whichever of it and the theme's text reads better, at
/// 4.5:1 where either does.
fn pillInk(t: theme.Tokens, opts: Item, fill: ui.Color) ui.Color {
    if (opts.count_color == null) return t.primary_foreground;
    const unders = [_]ui.Color{ parts.over(t.background, fill), parts.over(t.surface, fill) };
    var best = t.primary_foreground;
    var most: f32 = 0;
    for ([_]ui.Color{ t.primary_foreground, t.foreground }) |ink| {
        var least: f32 = std.math.inf(f32);
        for (unders) |u| least = @min(least, parts.contrast(ink, u));
        if (least >= parts.text_contrast) return ink;
        if (least > most) {
            best = ink;
            most = least;
        }
    }
    return best;
}

/// Draws the count of a narrowed row at its icon's corner, in `color`: a
/// dot when there are any, or a small spinner while it is loading. Call
/// it in the icon's slot.
pub fn badge(c: *ui.Context, opts: Item, text: f32, k: f32, color: ui.Color) void {
    const slot = @round(text * 1.3) * k;
    if (opts.loading) {
        const size = @round(text * 0.6) * k;
        const at = ui.div(c).absolute().offset(slot - size * 0.7, -size * 0.4).w(size).h(size);
        defer at.end();
        loading.spinner(c, .{ .size = size, .color = color });
        return;
    }
    const n = opts.count orelse return;
    if (n == 0) return;
    const dot = @round(text * 0.45) * k;
    ui.div(c).absolute().offset(slot - dot * 0.6, -dot * 0.3).w(dot).h(dot).roundedFull().bg(color).end();
}

/// What a screen reader says of the row's count: the number, or
/// `loading_text` while it is loading; empty without one.
pub fn said(c: *ui.Context, opts: Item, loading_text: []const u8) []const u8 {
    if (opts.loading) return loading_text;
    const n = opts.count orelse return "";
    return c.print("{d}", .{n});
}

/// What a screen reader says of a row after its label: its `value_text`,
/// its count, and for a branch that folds, whether it is `open`.
pub fn value(c: *ui.Context, opts: Item, sb: sidebar.Options, open: ?bool) []const u8 {
    const count_said = said(c, opts, sb.loading_text);
    const both = if (opts.value_text.len == 0) count_said else if (count_said.len == 0) opts.value_text else c.print("{s}, {s}", .{ opts.value_text, count_said });
    const o = open orelse return both;
    const state_text = if (o) sb.expanded_text else sb.collapsed_text;
    return if (both.len > 0) c.print("{s}, {s}", .{ both, state_text }) else state_text;
}
