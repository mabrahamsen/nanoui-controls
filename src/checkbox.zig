//! A checkbox and a switch: something on or off, with its title after it.
//! The caller keeps the value, and applies it when the call returns true.
//!
//!     if (controls.checkbox(c, "Back up hidden files", &s.hidden, .{})) s.save();
//!     _ = controls.toggle(c, "Wi-Fi", &s.wifi, .{ .disabled = !s.has_radio, .tooltip = "This computer has no radio" });
//!
//! Either can be `disabled`, dimmed as it stands, its `tooltip` saying
//! why, and a checkbox over others can be `mixed`, a dash for some of them
//! on. What shows it, its edge and a switch's knob, stands out at 3 to 1
//! from what is behind it, on or off, as WCAG asks of a control.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const design = @import("design.zig");
const focus = @import("focus.zig");
const parts = @import("parts.zig");
const shape_mod = @import("shape.zig");
const theme = @import("theme.zig");
const tips = @import("tooltip.zig");

/// What a checkbox takes.
pub const Options = struct {
    /// What a screen reader calls it; empty takes its title. One without
    /// a title needs it, but in a form's row, whose label names it.
    label: []const u8 = "",
    /// What it does, or why it can't be used now: shown when the pointer
    /// rests on it or the keyboard is on it, and heard as its hint.
    tooltip: []const u8 = "",
    /// Dimmed as it stands: it takes no activation of any kind, and Tab
    /// passes it by.
    disabled: bool = false,
    /// Some of what it stands for is on and some off: a dash, whatever
    /// the value is. Turned, it goes on.
    mixed: bool = false,
    /// What a screen reader says of it while `mixed`.
    mixed_text: []const u8 = "mixed",
    /// The title's size on the type scale; it is as tall as a control of
    /// that size, and its box follows the title. `text_size` in points,
    /// over it.
    size: theme.Size = .sm,
    text_size: ?f32 = null,
    /// Multiplies its lengths, for an app that zooms its layout along with
    /// `c.setZoom`, which zooms its text.
    scale: f32 = 1,
};

/// What a switch takes: as a checkbox, but it is never `mixed`.
pub const ToggleOptions = struct {
    label: []const u8 = "",
    tooltip: []const u8 = "",
    disabled: bool = false,
    size: theme.Size = .sm,
    text_size: ?f32 = null,
    scale: f32 = 1,
};

/// A checkbox titled `title`, on as `value` holds; true when a click, or
/// Space or Enter once Tab reaches it, turned it.
pub fn checkbox(c: *ui.Context, title: []const u8, value: *bool, opts: Options) bool {
    return control(c, title, value, opts, .checkbox);
}

/// As `checkbox`, a switch: for what takes effect as it is turned.
pub fn toggle(c: *ui.Context, title: []const u8, value: *bool, opts: ToggleOptions) bool {
    return control(c, title, value, .{
        .label = opts.label,
        .tooltip = opts.tooltip,
        .disabled = opts.disabled,
        .size = opts.size,
        .text_size = opts.text_size,
        .scale = opts.scale,
    }, .toggle);
}

const Kind = enum { checkbox, toggle };

/// The least contrast what shows a control has with what is behind it, as
/// WCAG asks (1.4.11).
pub const edge_contrast: f32 = 3;

fn control(c: *ui.Context, title: []const u8, value: *bool, opts: Options, kind: Kind) bool {
    const k = opts.scale;
    const t = theme.tokens(c);
    const text = opts.text_size orelse design.text(opts.size);
    const box = ui.div(c).row().itemsCenter().gap(@round(text * 0.6) * k).h(design.height(opts.size) * k).control();
    defer box.end();
    const n = c.node(box.index);
    const style = n.style;
    const it = if (opts.disabled) focus.disabled(c, box.index) else focus.button(c, box.index, true);
    // The ring goes round what is turned, not its title.
    n.style.border = style.border;
    n.style.border_width = style.border_width;
    if (it.clicked) {
        value.* = opts.mixed or !value.*;
        // What it turns shows in this frame.
        c.changed = true;
    }
    const dash = opts.mixed and !it.clicked;
    const name = if (opts.label.len > 0) opts.label else title;
    ui.access.describe(c, box.index, .{
        .role = if (kind == .toggle) .switch_toggle else .checkbox,
        .label = name,
        .value = if (dash) opts.mixed_text else "",
        .hint = if (std.mem.eql(u8, opts.tooltip, name)) "" else opts.tooltip,
        .selected = value.* and !dash,
        .enabled = !opts.disabled,
    });
    // Disabled and enabled fade into each other.
    n.style.opacity = ui.motion.number(c, "opacity", if (opts.disabled) focus.dimmed else 1, .{ .tween = .{ .duration = design.motion.fade, .ease = .ease_out } });
    const on = c.animate(it.id, 0, if (value.* or dash) 1 else 0, 22);
    const hover = c.animate(it.id, 1, if (it.hovered and !opts.disabled) 1 else 0, 20);

    const off_edge = edge(t, t.border);
    const lit = buttons.away(t.primary, t.primary_foreground, hover, 0);
    const fill = t.surface.mix(t.surface_hover, hover).mix(lit, on);
    const line = off_edge.mix(edge(t, lit), on);
    const h = @round(text * @as(f32, if (kind == .toggle) 1.6 else 1.3)) * k;
    const w = if (kind == .toggle) @round(text * 2.7) * k else h;
    const r = shape_mod.corner(if (kind == .toggle) t.radius else text * 0.36) * k;
    {
        const mark = ui.div(c).w(w).h(h);
        defer mark.end();
        switch (kind) {
            .checkbox => {
                const square = ui.div(c).w(w).h(h).center().rounded(r).bg(fill).border(line);
                defer square.end();
                if (dash) {
                    ui.div(c).w(@round(text * 0.6) * k).h(2 * k).rounded(shape_mod.corner(1) * k).bg(t.primary_foreground).opacity(on).end();
                } else if (on > 0.02) ui.icon(c, "checkmark", .{ .size = text * 0.9 * k, .weight = .bold, .color = t.primary_foreground.alpha(on) });
            },
            .toggle => {
                const pad = 3 * k;
                const d = h - 2 * pad;
                const track = shape_mod.capsule(ui.div(c).row().itemsCenter().w(w).h(h).pl(pad + on * (w - 2 * pad - d)), r).bg(fill).border(line);
                defer track.end();
                ui.div(c).w(d).h(d).roundedFull().bg(off_edge.mix(t.primary_foreground, on)).end();
            },
        }
        // Outside the edge, so it shows on one that is on, and moves
        // nothing.
        if (focus.showRing(c, it.focused)) {
            const line_w = focus.ringWidth(c);
            const out = line_w + 1 * k;
            const ring = ui.div(c).absolute().offset(-out, -out).w(w + 2 * out).h(h + 2 * out);
            (if (kind == .toggle) shape_mod.capsule(ring, r + out) else ring.rounded(if (r > 0) r + out else 0)).border(focus.ring(c)).borderW(line_w).end();
        }
    }
    if (title.len > 0) ui.text(c, title, .{ .size = text, .color = t.foreground });
    if (opts.tooltip.len > 0) tips.showAt(c, it, focus.showRing(c, it.focused), opts.tooltip, .{});
    return it.clicked;
}

/// `col` for an edge, or a shade of it toward the theme's text, enough to
/// show at `edge_contrast` on the background, a surface and a hovered one.
fn edge(t: theme.Tokens, col: ui.Color) ui.Color {
    return parts.shadeOn(t, col, &.{ t.background, t.surface, t.surface_hover }, edge_contrast);
}

test {
    _ = @import("checkbox_tests.zig");
}
