//! The controls' tooltips: a word or two over what the pointer rests on,
//! or what the keyboard is on, in the theme's text color with its
//! background for ink. It shows once the pointer has rested for `delay` (a
//! chart's at once), goes when it leaves, and waits again after a press.
//! At the keyboard (`showAt`), it shows once the ring has stayed as long,
//! while it stays, until Escape or a press. The pointer's comes first.
//! It is drawn once the view is built, in nanoui's tooltip (one a frame,
//! over everything), so it never moves or renames the boxes after it, and
//! it takes neither clicks nor the keyboard. Not a control of its own.
//!
//!     tips.show(c, parts.still(c, box), "Saved at 10:42", .{});
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const measure = @import("measure.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const shape_mod = @import("shape.zig");
const focus = @import("focus.zig");

/// Which side of what it explains it goes: above, or to the right (a
/// collapsed sidebar's). Turned to the other side where it wouldn't fit.
pub const Placement = enum { top, right };

pub const Options = struct {
    placement: Placement = .top,
    /// Seconds the pointer rests, or the keyboard's ring stays, before it
    /// shows.
    delay: f32 = 0.5,
};

/// The gap between it and what it explains, and its least distance from
/// the window's edges, in points.
const gap = 6;
const edge = 6;

/// Its words' style, and the room round them.
const style: ui.TextStyle = .{ .size = 11.5 };
const pad_x = 8;
const pad_y = 4;
/// The widest it is, in points; longer words wrap.
const max_width = 280;

/// Explains what `trigger` is or why it can't be used now ("Refreshing
/// already"): `text` shows beside it while the pointer rests on it, or the
/// keyboard is on it with its ring showing, and a screen reader hears it
/// in the hint of what describes its box, before either comes. Called
/// after the call that made and described the box, such as a button's: a
/// box not described by then (`ui.access.describe`) shows it, and a screen
/// reader doesn't hear it. It adds no box that takes the pointer or Tab.
/// Empty text shows nothing.
pub fn hint(c: *ui.Context, trigger: ui.Interaction, text: []const u8, opts: Options) void {
    if (text.len == 0) return;
    const items = core.described(c);
    var i = items.len;
    while (i > 0) {
        i -= 1;
        const item = &items[i];
        if (item.id != trigger.id or item.hidden) continue;
        if (!std.mem.eql(u8, item.label, text) and !includes(item.hint, text))
            item.hint = @import("parts.zig").both(c, item.hint, text);
        break;
    }
    showAt(c, trigger, focus.showRing(c, trigger.focused), text, opts);
}

/// A whole hint, or one of the explanations already joined in it.
fn includes(existing: []const u8, text: []const u8) bool {
    if (std.mem.eql(u8, existing, text)) return true;
    var words = std.mem.splitScalar(u8, existing, ',');
    while (words.next()) |part| {
        if (std.mem.eql(u8, std.mem.trim(u8, part, " "), text)) return true;
    }
    return false;
}

/// Shows `text` beside `trigger` while it is hovered (a chart's slot,
/// passed as hovered, while it is inspected).
pub fn show(c: *ui.Context, trigger: ui.Interaction, text: []const u8, opts: Options) void {
    if (text.len == 0 or !trigger.hovered) return;
    const anchor = trigger.rect orelse return;
    const wait = c.state(Wait, c.print("hint-{x}", .{trigger.id}));
    // New, or not asked for in the last frame: the wait starts now.
    if (wait.seen == null or wait.seen.? + 1 < c.frame) wait.* = .{ .since = c.time };
    wait.seen = c.frame;
    // Leave Escape for the dialog. While the pointer rests where it
    // was, keep the hint away, even one with no delay.
    if (escaped(c) and wait.shown) wait.dismissed = c.input.mouse;
    if (wait.dismissed) |at| {
        if (std.meta.eql(at, c.input.mouse)) {
            // A move inside this same box must wake an idle window.
            c.wants_moves = true;
            return;
        }
        wait.dismissed = null;
        wait.since = c.time;
    }
    wait.shown = false;
    // A press on the box puts it away, whether or not it acts (a disabled
    // box's interaction says none), until the pointer rests again.
    const pressed = trigger.pressed or c.input.down;
    if (pressed) wait.since = c.time;
    const waited: f32 = @floatCast(c.time - wait.since);
    if (pressed or waited + 1e-4 < opts.delay) {
        if (!pressed) c.frameIn(opts.delay - waited);
        return;
    }
    wait.shown = true;
    _ = ask(c, trigger.id, anchor, text, opts);
}

/// As `show`, and while the keyboard is on `trigger` with its ring showing
/// (`keyed`): the button that has it, or the entry at a control's keys.
/// Another tooltip asked for in the frame, the pointer's, stays. Escape
/// puts it away, still for the dialog to take, and so does a press from
/// the keys, until the keyboard comes back.
pub fn showAt(c: *ui.Context, trigger: ui.Interaction, keyed: bool, text: []const u8, opts: Options) void {
    show(c, trigger, text, opts);
    if (text.len == 0 or !keyed) return;
    const anchor = trigger.rect orelse return;
    const wait = c.state(Keyed, c.print("hint-at-keys-{x}", .{trigger.id}));
    if (wait.seen == null or wait.seen.? + 1 < c.frame) wait.* = .{ .since = c.time };
    wait.seen = c.frame;
    if (trigger.clicked or (escaped(c) and wait.shown)) wait.dismissed = true;
    wait.shown = false;
    if (wait.dismissed) return;
    const waited: f32 = @floatCast(c.time - wait.since);
    if (waited + 1e-4 < opts.delay) {
        c.frameIn(opts.delay - waited);
        return;
    }
    wait.shown = true;
    if (core.otherTooltip(c, core.windowState(c, Last, "hint-at-keys").at)) return;
    const at = ask(c, trigger.id, anchor, text, opts);
    core.windowState(c, Last, "hint-at-keys").at = at;
}

/// Escape was pressed, whoever takes it.
fn escaped(c: *const ui.Context) bool {
    return c.input.key == .escape or (if (c.input.shortcut) |s| s.key == ui.Shortcut.escape else false);
}

/// Asks for the tooltip `text` beside `anchor`, over any asked for before
/// it: nanoui's, bare, as its box is the hint's own, placed by it.
fn ask(c: *ui.Context, id: u64, anchor: ui.Rect, text: []const u8, opts: Options) ?*const anyopaque {
    const h = c.alloc().create(Hint) catch return null;
    h.* = .{ .id = id, .text = c.alloc().dupe(u8, text) catch return null, .anchor = anchor, .placement = opts.placement };
    core.tooltip(c, h, draw);
    return h;
}

/// What a hint keeps between frames: when the pointer came to rest.
const Wait = struct {
    since: f64 = 0,
    seen: ?u64 = null,
    shown: bool = false,
    dismissed: ?ui.Point = null,
};

/// What a hint at the keyboard keeps: when the ring came to it.
const Keyed = struct {
    since: f64 = 0,
    seen: ?u64 = null,
    shown: bool = false,
    dismissed: bool = false,
};

/// The keyboard's tooltip last asked for, which the same box's next one (a
/// `hint` after a button's own tooltip) takes the place of, as the
/// pointer's does.
const Last = struct { at: ?*const anyopaque = null };

const Hint = struct {
    id: u64,
    text: []const u8,
    anchor: ui.Rect,
    placement: Placement,
};

fn draw(ptr: *const anyopaque, c: *ui.Context) void {
    const h: *const Hint = @ptrCast(@alignCast(ptr));
    const t = theme.tokens(c);
    var s = style;
    s.color = t.background;
    // One line, or wrapped to the narrower of `max_width` and the window
    // where it is longer: its height from its lines.
    const room = @max(1, @min(max_width, c.size.w - 2 * edge) - 2 * pad_x);
    const natural = @ceil(measure.textWidth(c, h.text, s));
    var width = natural;
    var lines: f32 = 1;
    if (natural > room) {
        s.wrap = true;
        width = room;
        lines = @floatFromInt(@max(1, measure.lineCount(c, h.text, s, room)));
    }
    const size: ui.Size = .{ .w = width + 2 * pad_x, .h = measure.lineHeight(c, s) * lines + 2 * pad_y };
    const at = place(h.anchor, size, c.size, h.placement);
    const f = ui.motion.present(c, c.print("hint-{x}", .{h.id}), true, .{ .initial = .{ .opacity = 0, .scale = 0.96 }, .transition = .{ .tween = .{ .duration = design.motion.quick } } }) orelse return;
    var d = ui.div(c).fixed().offset(at.x, at.y).layer(design.layer.tooltip).px(pad_x).py(pad_y).rounded(shape_mod.corner(6)).bg(t.foreground).shadow(design.floating.of(t, 1)).motion(f);
    if (s.wrap) d = d.w(size.w);
    defer d.end();
    // What it says, a screen reader hears from what it is on.
    ui.access.hide(c, d.index);
    ui.text(c, h.text, s);
}

/// Where a hint `size` goes beside `anchor` in a window `window`: on its
/// side, else the other where only that has room, kept `edge` points in.
pub fn place(anchor: ui.Rect, size: ui.Size, window: ui.Size, placement: Placement) ui.Point {
    var x: f32 = undefined;
    var y: f32 = undefined;
    switch (placement) {
        .top => {
            const above = anchor.y - gap - size.h;
            const below = anchor.y + anchor.h + gap;
            y = if (above < edge and below + size.h <= window.h - edge) below else above;
            x = anchor.x + (anchor.w - size.w) / 2;
        },
        .right => {
            const right = anchor.x + anchor.w + gap;
            x = if (right + size.w > window.w - edge) anchor.x - gap - size.w else right;
            y = anchor.y + (anchor.h - size.h) / 2;
        },
    }
    return .{
        .x = std.math.clamp(x, edge, @max(edge, window.w - size.w - edge)),
        .y = std.math.clamp(y, edge, @max(edge, window.h - size.h - edge)),
    };
}

test {
    _ = @import("tooltip_tests.zig");
    _ = @import("tooltip_keys_tests.zig");
}
