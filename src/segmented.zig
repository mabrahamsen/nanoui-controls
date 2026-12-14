//! A segmented control: one choice out of a few, as one bordered group,
//! the chosen option filled with the accent. nanoui's `ui.segmented`,
//! with the keyboard (one stop for Tab, the arrows choosing), counts,
//! icons, options disabled on their own, and `scale`.
//!
//! It is one row as wide as its options, for a few short ones: it doesn't
//! shrink or wrap, and in a narrower parent it runs past its edge. For
//! more options, or long ones, a `tabStrip` scrolls.
//!
//!     const ranges = [_]controls.Choice{ .{ .label = "Today" }, .{ .label = "Week", .count = 12 } };
//!     if (controls.segmented(c, &ranges, &s.range, .{ .label = "Range" })) s.refilter();
//!
//! `segmentedOf` keeps the choice as a value of an enum, an option for
//! each of its values in their order.
const std = @import("std");
const parts = @import("parts.zig");
const core = @import("core.zig");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const design = @import("design.zig");
const focus = @import("focus.zig");
const choices_mod = @import("choices.zig");
const shape_mod = @import("shape.zig");
const Choice = choices_mod.Choice;

pub const Options = struct {
    /// What the group is, said by a screen reader after each option.
    label: []const u8 = "",
    /// The labels' size on the type scale; `text_size` in points, over it.
    size: theme.Size = .sm,
    text_size: ?f32 = null,
    /// The group's fill and border; null takes the theme's background and
    /// border.
    background: ?ui.Color = null,
    border: ?ui.Color = null,
    /// An option's padding across and down, in points before `scale`.
    px: f32 = 12,
    py: f32 = 5,
    /// A count past it shows as "999+".
    max_count: usize = 999,
    /// What a screen reader says of a count still loading.
    loading_text: []const u8 = "loading",
    /// What a screen reader says of an option that alerts, after its
    /// count ("3, alert") or on its own.
    alert_text: []const u8 = "alert",
    /// Dimmed, it doesn't change or take the keyboard, and is said to be
    /// unavailable.
    disabled: bool = false,
    scale: f32 = 1,
};

/// The options `choices`, `index` the one chosen; true when a click or a
/// key changed it, or an index past the last option moved to the last that
/// can be chosen. Disabled, or with none that can be chosen, it leaves
/// `index` as it is.
pub fn segmented(c: *ui.Context, choices: []const Choice, index: *usize, opts: Options) bool {
    const k = opts.scale;
    const t = theme.tokens(c);
    const size = textSize(opts);
    var group = ui.div(c).row().itemsCenter().gap(group_gap * k).p(group_pad * k).rounded(shape_mod.corner(t.radius + 1) * k).bg(opts.background orelse t.background).border(opts.border orelse t.border);
    if (opts.disabled) group = group.opacity(focus.dimmed);
    defer group.end();
    var g = choices_mod.Group.take(c, group, index, choices, opts.disabled);
    if (g.ringed(c)) _ = group.border(focus.ring(c)).borderW(focus.ringWidth(c));
    g.keys(c);
    for (choices, 0..) |choice, i| {
        const on = index.* == i;
        const off = opts.disabled or choice.disabled;
        // Keyed by place: labels may repeat, or be empty.
        ui.keyInt(c, i);
        var seg = ui.div(c).row().itemsCenter().gap(option_gap * k).px(opts.px * k).py(opts.py * k).rounded(shape_mod.corner(@max(0, t.radius - 1)) * k).control();
        seg = if (on) seg.bg(parts.readableFill(t.primary, t.primary_foreground)) else if (off) seg else seg.hover(t.surface_hover);
        if (choice.disabled and !opts.disabled) seg = seg.opacity(focus.dimmed);
        const hit = g.interact(c, seg, i);
        {
            defer seg.end();
            const ink = if (on) t.primary_foreground else t.muted;
            if (choice.icon.len > 0) ui.icon(c, choice.icon, .{ .size = size * k, .color = ink });
            {
                // As wide as the label in semibold, chosen or not, so a
                // change of choice moves nothing.
                const room = ui.div(c).row().w(labelWidth(c, choice, size)).justifyCenter();
                defer room.end();
                ui.text(c, choice.label, .{ .size = size, .weight = if (on) .semibold else .regular, .color = ink });
            }
            choices_mod.alertDot(c, choice, on, k);
            if (choices_mod.badged(choice)) choices_mod.badge(c, choice, false, opts.max_count, k);
        }
        ui.access.describe(c, seg.index, .{ .role = .radio_button, .label = choice.label, .value = choices_mod.valueText(c, choice, opts.loading_text, opts.alert_text), .hint = parts.both(c, opts.label, choices_mod.tooltipHint(choice)), .selected = on, .enabled = !off });
        g.atKeys(c, i, seg.index);
        g.click(c, i, hit);
    }
    return g.end(c);
}

/// How wide `segmented` lays out `choices` with `opts`, in points, the
/// same whichever is chosen: for a row of them that wraps before it is
/// drawn.
pub fn segmentedWidth(c: *ui.Context, choices: []const Choice, opts: Options) f32 {
    const k = opts.scale;
    var w: f32 = 2 * group_pad * k;
    for (choices, 0..) |choice, i| {
        if (i > 0) w += group_gap * k;
        w += optionWidth(c, choice, opts);
    }
    return w;
}

/// The group's padding and the gap between its options, and the gap
/// between an option's parts, in points before `scale`.
const group_pad: f32 = 2;
const group_gap: f32 = 2;
const option_gap: f32 = 6;

fn textSize(opts: Options) f32 {
    return opts.text_size orelse design.text(opts.size);
}

/// An option's room for its label, in points: the label in semibold.
fn labelWidth(c: *ui.Context, choice: Choice, size: f32) f32 {
    return core.laidWidth(c, choice.label, .{ .size = size, .weight = .semibold });
}

/// How wide `segmented` lays out `choice`, in points: what it draws, as
/// `segmented` sizes it, and its padding and gaps.
fn optionWidth(c: *ui.Context, choice: Choice, opts: Options) f32 {
    const k = opts.scale;
    const size = textSize(opts);
    var w: f32 = labelWidth(c, choice, size);
    var n: f32 = 1;
    if (choice.icon.len > 0) {
        w += core.iconWidth(c, choice.icon, size * k, .regular) orelse size * k;
        n += 1;
    }
    if (choices_mod.dotted(choice)) {
        w += choices_mod.dot_size * k;
        n += 1;
    }
    if (choices_mod.badged(choice)) {
        w += choices_mod.badgeWidth(c, choice, opts.max_count, k);
        n += 1;
    }
    return w + (n - 1) * option_gap * k + 2 * opts.px * k;
}

/// As `segmented`, the choice kept as `value`, a value of the enum `E`:
/// `choices` has an option for each of its values, in their order. True
/// when a click or a key changed `value`.
pub fn segmentedOf(c: *ui.Context, comptime E: type, choices: *const [choices_mod.Typed(E).count]Choice, value: *E, opts: Options) bool {
    const T = choices_mod.Typed(E);
    var at = T.index(value.*);
    if (!segmented(c, choices, &at, opts)) return false;
    value.* = T.all[at];
    return true;
}

test {
    _ = @import("segmented_tests.zig");
}
