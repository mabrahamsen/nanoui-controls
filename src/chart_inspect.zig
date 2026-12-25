//! The point under inspection, shared by line, bars and trend.
const std = @import("std");
const ui = @import("nanoui").ui;
const core = @import("core.zig");
const focus = @import("focus.zig");
const tips = @import("tooltip.zig");

/// What one plot remembers. With a caller's choice, the slot is
/// looked up afresh every frame.
const Cursor = struct {
    slot: ?usize = null,
    x: ?f32 = null,
    /// A screen reader chose the slot, which stays marked until the
    /// person goes elsewhere: where the keyboard was then.
    voiced: bool = false,
    voiced_at: u64 = 0,
    dismissed: bool = false,
};

const Source = enum { pointer, keyboard, reader };

/// The chart that chose the key, shared by charts given the same
/// choice. Even choosing the same key can change who may let it go.
const Owner = struct {
    id: u64 = 0,
    key: ?i64 = null,
    source: Source = .keyboard,
};

/// The slots a chart can point at, from the first reading with a key
/// (or just the first reading when the chart keeps its own slot).
const Slots = struct {
    first: usize,
    count: usize,
    keys: []const i64,

    fn find(s: Slots, key: ?i64) ?usize {
        const i = std.mem.indexOfScalar(i64, s.keys, key orelse return null) orelse return null;
        return s.first + i;
    }

    /// Equal widths for bars. For lines take the nearest point, inset
    /// from each end as the chart draws it.
    fn under(s: Slots, x: f32, w: f32, inset: ?f32) ?usize {
        const n: f32 = @floatFromInt(s.count);
        const pos = if (inset) |p| blk: {
            const span = w - 2 * p;
            const along = if (span > 0) (x - p) / span else x / w;
            break :blk @round(along * (n - 1));
        } else x / w * n;
        const slot: usize = @intFromFloat(std.math.clamp(pos, 0, n - 1));
        return if (slot >= s.first) slot else null;
    }

    /// Takes a navigation key even at an end. Escape is the chart's
    /// only while there is a point to dismiss.
    fn move(s: Slots, c: *ui.Context, cur: *Cursor) bool {
        focus.keysOf(c, &.{ .left, .right, .home, .end });
        if (cur.slot != null) focus.keysOf(c, &.{.escape});
        // From no point, either way lands on the newest.
        const at = cur.slot orelse s.count - 1;
        const step: usize = if (c.input.shift) 10 else 1;
        const to: ?usize = switch (c.input.key orelse return false) {
            .left => if (cur.slot == null) at else @max(s.first, at -| step),
            .right => @min(s.count - 1, at +| step),
            .home => s.first,
            .end => s.count - 1,
            .escape => if (cur.slot != null) null else return false,
            else => return false,
        };
        core.takeKey(c);
        if (cur.slot != to) c.changed = true;
        cur.slot = to;
        return true;
    }
};

/// What a plot marks, and which chart gives the reading a voice.
pub const Inspect = struct {
    current: ?usize = null,
    focused: bool = false,
    id: u64 = 0,
    speak: bool = true,
    show_tip: bool = true,

    /// Inspect count slots, skipping the empty ones before start.
    /// A line gives its points' inset, bars give null.
    pub fn beginFrom(c: *ui.Context, index: u32, count: usize, start: usize, inset: ?f32, keys: []const i64, chosen: ?*?i64) Inspect {
        const shown = @min(count - start, keys.len);
        const slots: Slots = .{
            .first = if (chosen != null) count - shown else start,
            .count = count,
            .keys = keys[keys.len - shown ..],
        };
        const any = slots.first < count;
        const it = c.interact(index, .{ .focusable = any, .text = true });
        var cur = c.state(Cursor, "chart-slot").*;
        defer c.state(Cursor, "chart-slot").* = cur;
        var result: Inspect = .{ .id = it.id, .focused = it.focused and any };
        const owner = if (chosen) |key| core.windowState(c, Owner, c.print("chart-choice-{x}", .{@intFromPtr(key)})) else null;
        if (chosen) |key| {
            const who = owner.?;
            if (who.key != key.*) who.* = .{};
            cur.slot = slots.find(key.*);
            // The reading rolled off this chart, or the pointer that
            // chose it left. A second chart may have taken it since.
            if (who.id == it.id and (cur.slot == null or (who.source == .pointer and !it.hovered))) {
                key.* = null;
                who.* = .{};
                cur.slot = null;
                c.changed = true;
            }
        }
        if (!any) {
            cur = .{};
            return result;
        }
        if (cur.slot) |i| cur.slot = @min(i, count - 1);
        var source: ?Source = null;
        if (!it.hovered) cur.x = null;
        if (it.hovered) {
            c.wants_moves = true;
            core.hand(c, false);
            if (it.rect) |r| if (r.w > 0 and (cur.x != c.input.mouse.x or c.input.pressed)) {
                cur.x = c.input.mouse.x;
                const slot = slots.under(c.input.mouse.x - r.x, r.w, inset);
                // An empty slot can't displace another chart's choice.
                if (slot != null or owner == null or (owner.?.id == it.id and owner.?.source == .pointer)) {
                    cur.slot = slot;
                    source = .pointer;
                }
            };
        }
        if (it.focused) {
            if (chosen == null and cur.slot == null and !cur.dismissed)
                cur.slot = if (source == .pointer) slots.first else count - 1;
            if (slots.move(c, &cur)) source = .keyboard;
        }
        if (it.a11y_step != 0) {
            const up = it.a11y_step > 0;
            cur.slot = if (cur.slot) |i| (if (up) @min(i + 1, count - 1) else @max(slots.first, i -| 1)) else if (up) slots.first else count - 1;
            source = .reader;
            c.changed = true;
        }
        // The keyboard came to the chart, and leaves from there.
        if (it.focused) cur.voiced_at = it.id;
        if (cur.voiced and source == null and left(c, it, cur.voiced_at)) cur.voiced = false;
        if (source) |how| {
            cur.voiced = how == .reader;
            cur.voiced_at = c.focusedId();
            cur.dismissed = how == .keyboard and cur.slot == null;
            if (chosen) |key| {
                const next = if (cur.slot) |i| slots.keys[i - slots.first] else null;
                if (key.* != next or owner.?.id != it.id) c.changed = true;
                key.* = next;
                owner.?.* = if (next == null) .{} else .{ .id = it.id, .key = next, .source = how };
            }
        }
        if (owner) |who| {
            result.speak = it.focused or (who.id == it.id and who.source == .reader);
            result.show_tip = who.id == it.id or (who.id == 0 and it.focused);
        } else {
            if (!it.focused) cur.dismissed = false;
            if (cur.slot) |i| if (i < start) {
                cur.slot = if (it.focused) start else null;
            };
            if (!it.hovered and !it.focused and !cur.voiced) return result;
        }
        result.current = cur.slot;
        return result;
    }

    /// Draw the ring last so it takes the place of the caller's border.
    pub fn finish(in: Inspect, plot: ui.Div) void {
        const c = plot.c;
        if (focus.showRing(c, in.focused)) {
            c.node(plot.index).style.border = focus.ring(c);
            c.node(plot.index).style.border_width = focus.ringWidth(c);
        }
        plot.end();
    }

    /// A tooltip saying text over rect (as last laid out), at once.
    pub fn tooltip(in: Inspect, c: *ui.Context, rect: ?ui.Rect, text: []const u8) void {
        if (in.current == null or !in.show_tip) return;
        tips.show(c, .{ .id = in.id, .rect = rect, .hovered = true, .pressed = false, .clicked = false, .focused = in.focused }, text, .{ .delay = 0 });
    }
};

/// The person went elsewhere since a screen reader chose a point on the
/// chart `it`, the keyboard then on `at`: the keyboard moved to another
/// box, or a click or a screen reader's step went to one. nanoui doesn't
/// say where a screen reader's own cursor is.
fn left(c: *const ui.Context, it: ui.Interaction, at: u64) bool {
    const now = c.focusedId();
    if (now != at and now != it.id) return true;
    if (c.input.pressed and !it.hovered) return true;
    return if (c.input.a11y_step) |step| step.id != it.id else false;
}

test {
    _ = @import("chart_inspect_tests.zig");
}
