//! One choice out of a few, as one stop for Tab: what each option is
//! (`Choice`), the keys that move the choice, and what a click on an
//! option does. Shared by `segmented` and `tabStrip`; not a control of
//! its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const measure = @import("measure.zig");
const theme = @import("theme.zig");
const shape_mod = @import("shape.zig");
const design = @import("design.zig");
const loading = @import("loading.zig");
const tips = @import("tooltip.zig");
const focus = @import("focus.zig");
const core = @import("core.zig");
const parts = @import("parts.zig");

/// An option of a segmented group or a tab strip.
pub const Choice = struct {
    label: []const u8,
    /// An SF Symbol before the label.
    icon: []const u8 = "",
    /// How many it holds, in a badge after the label; null for none.
    count: ?usize = null,
    /// A spinner in the count's place, for a count still loading: it
    /// never reads as 0. On only while a request for it is out: off when nothing
    /// was asked and when the request failed. While it is on, nanoui
    /// draws the window at every refresh of the display.
    loading: bool = false,
    /// Asks for attention: the count in the danger color when above 0,
    /// or else a dot in it after the label, and said after the count
    /// (the control's `alert_text`).
    alert: bool = false,
    /// Dimmed, not chosen by a click, and passed by the keys.
    disabled: bool = false,
    /// Shown when the pointer rests on it, and heard by a screen reader in
    /// the option's hint (after a segmented group's `label`).
    tooltip: []const u8 = "",
};

/// The keys that move the choice this frame, while the control has the
/// keyboard: the arrows, Home and End. Taken also where nanoui offers them
/// first as shortcuts; Enter is left for the app.
pub const Keys = struct {
    /// -1 to the one before, 1 to the one after.
    step: i2 = 0,
    first: bool = false,
    last: bool = false,

    pub fn read(c: *ui.Context) Keys {
        const keys = [_]focus.Key{ .left, .right, .up, .down, .home, .end };
        focus.keysOf(c, &keys);
        return switch (c.input.key orelse return .{}) {
            .left, .up => .{ .step = -1 },
            .right, .down => .{ .step = 1 },
            .home => .{ .first = true },
            .end => .{ .last = true },
            else => .{},
        };
    }

    pub fn any(k: Keys) bool {
        return k.step != 0 or k.first or k.last;
    }

    /// The option the keys move `at` to among `choices`, passing disabled
    /// ones; `at` when there is none that way.
    pub fn moved(k: Keys, at: usize, choices: []const Choice) usize {
        if (k.first) return seek(choices, null, 1) orelse at;
        if (k.last) return seek(choices, choices.len, -1) orelse at;
        return seek(choices, at, k.step) orelse at;
    }
};

/// The first option that isn't disabled from `from` (exclusive; null:
/// before the first, `choices.len`: after the last) in direction `dir`.
fn seek(choices: []const Choice, from: ?usize, dir: i2) ?usize {
    var i: isize = if (from) |f| @as(isize, @intCast(f)) + dir else 0;
    while (i >= 0 and i < choices.len) : (i += dir) {
        if (!choices[@intCast(i)].disabled) return @intCast(i);
    }
    return null;
}

/// A choice kept as a value of the enum `E` (`segmentedOf`,
/// `tabStripOf`): its values in their order, and a value's index.
pub fn Typed(comptime E: type) type {
    return struct {
        pub const all = std.enums.values(E);
        pub const count = all.len;

        pub fn index(value: E) usize {
            return std.mem.indexOfScalar(E, all, value) orelse 0;
        }
    };
}

/// A choice group taking the keyboard: the keys choose while it has it,
/// and a click on an option chooses it and gives the group the keyboard.
/// The chosen option, a disabled one and every one while the group is
/// disabled show no hand. An index past the last option moves to the last
/// that isn't disabled, a change as a click is.
pub const Group = struct {
    /// The group's own interaction: `focused` while it has the keyboard.
    own: ui.Interaction,
    index: *usize,
    choices: []const Choice,
    disabled: bool,
    changed: bool = false,

    /// Takes the keyboard for `box`, open now and the control's first,
    /// unless disabled or with no option that can be chosen: keyed by the
    /// option chosen, so the keyboard moves with the choice.
    pub fn take(c: *ui.Context, box: ui.Div, index: *usize, choices: []const Choice, disabled: bool) Group {
        const usable = seek(choices, null, 1) != null;
        var changed = false;
        // An index past the end moves to the last that can be chosen, as
        // a change; disabled, or with none that can be chosen, it stays.
        if (!disabled and usable and index.* >= choices.len) {
            const to = seek(choices, choices.len, -1) orelse choices.len - 1;
            changed = to != index.*;
            index.* = to;
        }
        return .{ .own = focus.takeAt(c, c.node(box.index).id, !disabled and usable, index.*), .index = index, .choices = choices, .disabled = disabled, .changed = changed };
    }

    /// Makes the element just described for option `i`'s box `index` the
    /// one a screen reader hears where the keyboard is, when it is the
    /// chosen one and the group has the keyboard.
    pub fn atKeys(g: *const Group, c: *ui.Context, i: usize, index: u32) void {
        if (g.own.focused and g.index.* == i) focus.atKeys(c, g.own.id, index);
    }

    /// The group's ring shows now.
    pub fn ringed(g: *const Group, c: *ui.Context) bool {
        return focus.showRing(c, g.own.focused);
    }

    /// Option `i`'s interaction, its box just made, with its tooltip.
    pub fn interact(g: *const Group, c: *ui.Context, box: ui.Div, i: usize) ui.Interaction {
        const off = g.disabled or g.choices[i].disabled;
        const it = if (off) focus.disabled(c, box.index) else if (g.index.* == i) parts.still(c, box) else box.interaction();
        if (g.choices[i].tooltip.len > 0) tips.show(c, it, g.choices[i].tooltip, .{});
        return it;
    }

    /// Chooses `i` if `hit` says it was clicked, and gives the group the
    /// keyboard, drawn again at once.
    pub fn click(g: *Group, c: *ui.Context, i: usize, hit: ui.Interaction) void {
        if (g.disabled or g.choices[i].disabled or !hit.clicked) return;
        c.focusId(g.own.id);
        if (g.index.* == i) return;
        g.index.* = i;
        g.changed = true;
    }

    /// Moves the choice as the keys ask, while the group has the keyboard:
    /// before the options are drawn, for them to show it. The keys it
    /// moves by are used up, even at an end.
    pub fn keys(g: *Group, c: *ui.Context) void {
        if (!g.own.focused or g.disabled or g.choices.len == 0) return;
        const k = Keys.read(c);
        if (!k.any()) return;
        core.takeKey(c);
        const to = k.moved(g.index.*, g.choices);
        if (to == g.index.*) return;
        g.index.* = to;
        g.changed = true;
    }

    /// Whether the choice changed this frame, which then shows in it.
    pub fn end(g: *Group, c: *ui.Context) bool {
        if (g.changed) c.changed = true;
        return g.changed;
    }
};

/// How strong an alerting count's tint of the danger color is.
pub const alert_tint = design.wash.alert;

/// What a screen reader says of an option's count: `loading_text` while
/// it loads, the figure, or nothing; then `alert_text` when it alerts
/// ("3, alert").
pub fn valueText(c: *ui.Context, choice: Choice, loading_text: []const u8, alert_text: []const u8) []const u8 {
    const count = if (choice.loading) loading_text else if (choice.count) |n| c.print("{d}", .{n}) else "";
    return if (choice.alert) parts.both(c, count, alert_text) else count;
}

/// What a screen reader hears of an option's tooltip, in its hint: the
/// tooltip, unless it only says the option's label again.
pub fn tooltipHint(choice: Choice) []const u8 {
    return if (std.mem.eql(u8, choice.tooltip, choice.label)) "" else choice.tooltip;
}

/// A dot in the danger color, 6 points across before `scale`, for an
/// option that alerts with no count to tint: none, 0, or not loading. On
/// the accent's fill (`on_accent`, a chosen segment), where the danger
/// color shows by its hue alone, it is the accent's text color.
pub fn alertDot(c: *ui.Context, choice: Choice, on_accent: bool, k: f32) void {
    if (!dotted(choice)) return;
    const t = theme.tokens(c);
    parts.dot(c, if (on_accent) t.primary_foreground else t.danger, dot_size * k, 0);
}

/// The alert dot's width, in points before `scale`.
pub const dot_size: f32 = 6;

/// `choice` shows the alert dot: it alerts with no count to tint.
pub fn dotted(choice: Choice) bool {
    return choice.alert and !choice.loading and (choice.count orelse 0) == 0;
}

/// `choice` shows a badge: a count, or a spinner while it loads.
pub fn badged(choice: Choice) bool {
    return choice.count != null or choice.loading;
}

/// A badge's least width, its padding across and its spinner's size, in
/// points before `scale`.
const badge_min_w: f32 = 20;
const badge_px: f32 = 7;
const badge_spinner: f32 = 11;

/// The figure a badge shows for `n`: past `max_count`, "999+".
fn figure(c: *ui.Context, n: usize, max_count: usize) []const u8 {
    return if (n > max_count) c.print("{d}+", .{max_count}) else c.print("{d}", .{n});
}

fn figureStyle(ink: ?ui.Color) ui.TextStyle {
    return .{ .size = design.text(theme.Size.xs), .weight = .semibold, .color = ink };
}

/// How wide `badge` lays out `choice`'s badge, in points.
pub fn badgeWidth(c: *ui.Context, choice: Choice, max_count: usize, k: f32) f32 {
    const inner = if (choice.loading) badge_spinner * k else measure.textWidth(c, figure(c, choice.count orelse 0, max_count), figureStyle(null));
    return @max(badge_min_w * k, inner + 2 * badge_px * k);
}

/// An option's count as a badge: the accent on the chosen one (`on`), the
/// danger color's tint when it alerts, plain and outlined otherwise, its
/// figure in the accent's text, the danger color or the muted text, each
/// in a shade that reads on the badge at 4.5:1; a spinner while it loads.
/// Past `max_count`, "999+".
pub fn badge(c: *ui.Context, choice: Choice, on: bool, max_count: usize, k: f32) void {
    const t = theme.tokens(c);
    const n = choice.count orelse 0;
    const alert = choice.alert and n > 0 and !choice.loading;
    const fill = if (alert) t.surface.mix(t.danger, alert_tint) else if (on) parts.readableFill(t.primary, t.primary_foreground) else t.surface_hover;
    // The figure on the badge's own fill, which is opaque.
    const ink = if (alert) parts.readableOn(t, t.danger, &.{fill}) else if (on) t.primary_foreground else parts.readableOn(t, t.muted, &.{fill});
    var b = shape_mod.capsule(ui.div(c).row().itemsCenter().justifyCenter().minW(badge_min_w * k).px(badge_px * k).py(1 * k), shape_mod.corner(5) * k).bg(fill);
    if (alert) b = b.border(t.danger.alpha(0.4)) else if (!on) b = b.border(t.border);
    defer b.end();
    if (choice.loading) return loading.spinner(c, .{ .size = badge_spinner * k, .color = if (on) t.primary_foreground else t.primary });
    ui.text(c, figure(c, n, max_count), figureStyle(ink));
}

test "the keys move to the next option that isn't disabled, and stay at an end" {
    const choices = [_]Choice{ .{ .label = "a" }, .{ .label = "b", .disabled = true }, .{ .label = "c" }, .{ .label = "d", .disabled = true } };
    try std.testing.expectEqual(@as(usize, 2), (Keys{ .step = 1 }).moved(0, &choices));
    try std.testing.expectEqual(@as(usize, 2), (Keys{ .step = 1 }).moved(2, &choices));
    try std.testing.expectEqual(@as(usize, 0), (Keys{ .step = -1 }).moved(2, &choices));
    try std.testing.expectEqual(@as(usize, 2), (Keys{ .last = true }).moved(0, &choices));
    try std.testing.expectEqual(@as(usize, 0), (Keys{ .first = true }).moved(2, &choices));
}
