//! Bars: a row of slots, one bar each, the oldest on the left, for a bar
//! chart of any kind. Build the slots with `next`, as a grid's rows, and
//! draw each one's bar of parts with `slot.bar`, or leave it empty.
//! `trend` is a history drawn with them.
//!
//! Parts are shares of the height, or with `max`, values in units on a
//! scale from `min` that grows to the tallest bar, with `ticks` at round
//! values on it. With `readings`, a history shorter than the slots sits
//! at the right. An `axis` puts the value lines' and the ticks' labels
//! beside the chart, and `start_text` and `end_text` go under it ("-60
//! s", "now").
//!
//!     var b = controls.bars(c, .{ .count = 60, .units = true, .max = 10, .readings = read.len, .height = .{ .px = 64 }, .interactive = true, .label = "Traffic" });
//!     while (b.next()) |slot| {
//!         const i = slot.reading.?;
//!         slot.bar(&.{ .{ .value = read[i], .color = t.primary }, .{ .value = write[i], .color = t.success } });
//!     }
//!     if (b.current_reading) |i| b.tooltip(c.print("{d:.1} MB/s", .{read[i] + write[i]}));
//!     b.end();
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const chart = @import("chart.zig");
const design = @import("design.zig");
const ticks_mod = @import("ticks.zig");

pub const Part = chart.Part;

pub const Options = struct {
    /// How many slots: a bar each, or room for one.
    count: usize,
    /// The parent's width by default; in a row, the room the rest leaves.
    width: ui.Length = .fill,
    height: ui.Length = .{ .px = 26 },
    /// Between the slots; null keeps a hairline of one point at any scale,
    /// and 0 none, without seams, as the other charts' gaps.
    gap: ?f32 = null,
    /// The parts are in units, on a scale from `min` at the bottom to
    /// `max` at the top: a bar of 40 on a scale of 0 to 100 is 40% of the
    /// height. Unless `fixed_max`, the top rises to the tallest bar, its
    /// parts stacked, so none is cut off; null `max` takes the tallest, as
    /// every chart with a scale does. A `min` below zero leaves that room
    /// below zero for negative parts; one above zero starts the bars
    /// there. Off, parts are shares of the height.
    units: bool = false,
    min: f32 = 0,
    max: ?f32 = null,
    fixed_max: bool = false,
    /// Without `units`: the share of the height below zero, for bars of
    /// negative parts (a loss, a change down); 0 keeps every bar above
    /// the bottom.
    below: f32 = 0,
    /// Lines across at values on the scale (shares of the height above
    /// zero without `units`: 0.5 is halfway up), behind the bars.
    value_lines: []const chart.ValueLine = &.{},
    /// The most lines to draw across at round values (1, 2, 2.5 or 5
    /// times a power of ten), each labelled with its figure, in the muted
    /// color. A top that rises grows on to the next of them, so the top
    /// line has a label; with `fixed_max`, the top stays and they are
    /// found inside it. With a `min` below zero, they run from below zero
    /// to above it. Value lines are drawn over them, and one at a value
    /// line's value is left out. 0 draws none.
    ticks: u8 = 0,
    /// After each tick's figure: "ms" after a space, "%" right after it.
    tick_units: []const u8 = "",
    /// With .size, the readings are bytes. The scale's top sets the
    /// unit for all ticks, in place of tick_units.
    tick_figure: ticks_mod.TickFigure = .number,
    /// The shortest bar, as a share of the height: a bar shorter than it
    /// is drawn that tall, so a reading of zero still shows as a line. A
    /// bar below zero is drawn as it is.
    baseline: f32 = 0,
    /// The leftmost slot's opacity, rising to 1 at the rightmost, so the
    /// older bars are fainter; null keeps every bar opaque.
    fade: ?f32 = null,
    /// How many readings there are, for a history shorter than the slots:
    /// they sit in the slots at the right, the newest last, and the slots
    /// on the left stay empty. `next` gives only the slots with one, and
    /// `Slot.reading` says which. With more readings than slots, the
    /// newest `count` show, as `trend` and `line` show them. Null: every
    /// slot is the caller's.
    readings: ?usize = null,
    /// The value lines' and the ticks' labels in a gutter at the chart's
    /// start or end, level with their lines, instead of inside the chart.
    axis: chart.Axis = .none,
    /// Under the chart at its two ends, in muted text ("-60 s", "now").
    start_text: []const u8 = "",
    end_text: []const u8 = "",
    /// The user can point at a slot, or take the keyboard (a click or Tab)
    /// and move from slot to slot with Left and Right: `Bars.current_slot`
    /// is that slot (`current_reading` the reading in it, with
    /// `readings`), and `tooltip` says what it shows.
    interactive: bool = false,
    /// Keys for the readings, oldest first, aligned with the slots on
    /// the right. With chosen, only a slot with a key can be chosen.
    keys: []const i64 = &.{},
    /// The key under inspection, kept by the caller. Interactive
    /// charts can share it to mark the same reading.
    chosen: ?*?i64 = null,
    /// What a screen reader calls an interactive chart without a `label`.
    chart_text: []const u8 = "Chart",
    /// What a screen reader calls the chart ("Traffic"); empty leaves it
    /// out, as a decoration. With `ticks`, it hears the scale too, as the
    /// chart's hint ("0 to 50 ms"), unless the chart is interactive.
    label: []const u8 = "",
    /// What a screen reader says it shows ("2.4 MB/s, peak 9.1 MB/s"),
    /// unless a slot is current: then its tooltip.
    value_text: []const u8 = "",
    /// Multiplies the chart's lengths, for an app that zooms its layout
    /// along with `c.setZoom`, which zooms text. It takes no
    /// `theme.Size`: the type scale has no sizes for a chart.
    scale: f32 = 1,
};

/// The chart's scale this frame: the values at its bottom and top, where
/// bars start from, whether bars taller than it are squeezed to fit, and
/// its ticks.
const Scale = struct {
    lo: f32,
    hi: f32,
    base: f32,
    squeeze: bool,
    ticks: ticks_mod.Ticks,

    /// With `given` ticks, worked out by the caller on a scale of its
    /// own, as a trend's, the top is as the options say.
    fn of(opts: Options, peak: f32, given: ?ticks_mod.Ticks) Scale {
        if (opts.units) {
            const fixed = opts.fixed_max and opts.max != null;
            const top = chart.scaleTop(opts.min, opts.max, fixed, peak);
            const ticks = given orelse ticks_mod.scale(opts.min, top, !fixed, opts.ticks, opts.tick_units, opts.tick_figure);
            const hi = if (given != null) top else ticks.top;
            // Bars start from zero, or from the scale's end nearest it: its
            // bottom when it is all above zero, its top when all below.
            return .{ .lo = opts.min, .hi = hi, .base = std.math.clamp(0, opts.min, hi), .squeeze = fixed, .ticks = ticks };
        }
        const below = if (opts.below > 0) @min(opts.below, 1) else 0;
        const ticks = given orelse ticks_mod.scale(-below, 1 - below, false, opts.ticks, opts.tick_units, opts.tick_figure);
        return .{ .lo = -below, .hi = 1 - below, .base = 0, .squeeze = true, .ticks = ticks };
    }
};

/// A slot being built: draw its bar with `bar`, or leave it empty. Its box
/// can be styled.
pub const Slot = struct {
    index: usize,
    /// With `Options.readings`, the reading in this slot, from 0 for the
    /// oldest.
    reading: ?usize = null,
    box: ui.Div,
    /// It is the slot pointed at, or moved to with the keys.
    current: bool = false,

    // The rest is the slot's own.
    scale: Scale,
    /// The tallest bar so far this frame, in units.
    peak: *f32,
    /// The shortest bar, as a share of the height, and the bar's opacity.
    baseline: f32,
    opacity: f32,

    /// Draws a bar of `parts` from zero (or from `min` above it): on the
    /// chart's scale, positive ones up and, with room below zero, negative
    /// ones down; the first part is nearest zero. On a fixed scale, parts
    /// that add up to more than their side's room are squeezed to fit,
    /// each keeping its share.
    pub fn bar(s: Slot, parts: []const Part) void {
        const c = s.box.c;
        const sc = s.scale;
        // The next frame needs the peak even when this frame's scale
        // has no room to draw the bar.
        var total: f32 = 0;
        for (parts) |p| total += chart.partShare(p.value);
        s.peak.* = @max(s.peak.*, total);
        const range = sc.hi - sc.lo;
        if (!(range > 0)) return;
        const up_room = (sc.hi - sc.base) / range;
        const down_room = (sc.base - sc.lo) / range;
        const ups = c.alloc().alloc(f32, parts.len) catch return;
        const downs = c.alloc().alloc(f32, parts.len) catch return;
        var up: f32 = 0;
        var down: f32 = 0;
        // A scale that starts above zero, or ends below it, takes that
        // much off the bars, from the part nearest zero.
        var skip = @max(sc.base, 0);
        var skip_down = @max(-sc.base, 0);
        for (parts, ups, downs) |p, *u, *d| {
            const v = chart.partShare(p.value);
            const cut = @min(v, skip);
            skip -= cut;
            u.* = (v - cut) / range;
            up += u.*;
            const n = chart.partShare(-p.value);
            const cut_down = @min(n, skip_down);
            skip_down -= cut_down;
            d.* = if (down_room > 0) (n - cut_down) / range else 0;
            down += d.*;
        }
        var up_k = if (up > up_room and (sc.squeeze or up_room <= 0)) (if (up > 0) up_room / up else 1) else 1;
        const down_k = if (down > down_room) down_room / down else 1;
        // A bar shorter than the baseline is drawn that tall; one of no
        // height at all, in its first part's color.
        const low = @min(s.baseline, up_room);
        if (parts.len > 0 and down == 0 and up * up_k < low) {
            if (up > 0) up_k = low / up else {
                ups[0] = low;
                up = low;
            }
        }
        chart.weighted(ui.div(c).wFull(), @max(0, up_room - up * up_k)).end();
        var i = parts.len;
        while (i > 0) {
            i -= 1;
            if (ups[i] > 0) chart.weighted(ui.div(c).wFull().bg(parts[i].color.alpha(s.opacity)), ups[i] * up_k).end();
        }
        if (down_room == 0) return;
        for (parts, downs) |p, d| {
            if (d > 0) chart.weighted(ui.div(c).wFull().bg(p.color.alpha(s.opacity)), d * down_k).end();
        }
        chart.weighted(ui.div(c).wFull(), @max(0, down_room - down * down_k)).end();
    }
};

/// What the chart keeps between frames: its tallest bar, in units, which
/// the scale rises to.
const Kept = struct { peak: f32 = 0 };

fn kept(c: *ui.Context) *Kept {
    ui.key(c, "bars-state");
    defer core.endKey(c);
    return c.state(Kept, "bars");
}

/// Opens a row of `opts.count` slots: build them with `next`, then `end`.
/// What is drawn before the first `next` (absolute) sits behind the bars.
pub fn bars(c: *ui.Context, opts: Options) Bars {
    return barsTicked(c, opts, null, null);
}

/// As `bars`, with ticks worked out by the caller in place of its own:
/// a trend's, labelled in its units while its bars are drawn from its
/// `min`. Its series tells which slots are empty.
pub fn barsTicked(c: *ui.Context, opts: Options, given: ?ticks_mod.Ticks, series: ?[]const chart.Series) Bars {
    var b = open(c, opts, given, series);
    b.top = b.scale.hi;
    b.bottom = b.scale.lo;
    return b;
}

fn open(c: *ui.Context, opts: Options, given: ?ticks_mod.Ticks, series: ?[]const chart.Series) Bars {
    const k = opts.scale;
    const empty = if (opts.readings) |r| opts.count - @min(r, opts.count) else 0;
    // With more readings than slots, the older ones that don't show.
    const skip = if (opts.readings) |r| r -| opts.count else 0;
    // The scale is known before the row, for the frame's axis: the tallest
    // bar is the last frame's, kept by the frame around the chart.
    const framed = opts.axis != .none or opts.start_text.len > 0 or opts.end_text.len > 0;
    const holder = ui.div(c).column();
    c.node(holder.index).style.width = chart.scaled(opts.width, k);
    // As tall as the chart, unless its frame adds texts under it.
    if (!(framed and opts.height == .px)) c.node(holder.index).style.height = chart.scaled(opts.height, k);
    const peak = kept(c).peak;
    const sc = Scale.of(opts, peak, given);
    const frame: chart.Frame = .open(c, .fill, .{ .axis = opts.axis, .lines = opts.value_lines, .ticks = sc.ticks, .lo = sc.lo, .hi = sc.hi, .start_text = opts.start_text, .end_text = opts.end_text, .scale = k }, opts.height != .px);
    // Without gaps, the slots overlap by a point, as a meter's segments.
    const row = ui.div(c).row().gap(if (opts.gap) |g| (if (g > 0) g * k else -1) else 1);
    frame.size(c, row.index, .fill, if (framed) opts.height else .fill);
    const in: chart.Inspect = if (opts.interactive) .beginFrom(c, row.index, opts.count, empty, null, opts.keys, opts.chosen, series) else .{};
    // The ticks first, so the value lines are drawn over them.
    if (opts.ticks > 0 or given != null) {
        ticks_mod.draw(c, sc.ticks, opts.value_lines, chart.linesHeight(c, opts.height, k, row.index), 0, sc.lo, sc.hi, opts.axis == .none, k);
    }
    if (opts.value_lines.len > 0) {
        chart.valueLines(c, opts.value_lines, chart.linesHeight(c, opts.height, k, row.index), 0, sc.lo, sc.hi, opts.axis == .none, k);
    }
    const reading = if (opts.readings != null) if (in.current) |s| s - empty + skip else null else null;
    return .{ .current_reading = reading, .focused = in.focused, .c = c, .holder = holder, .frame = frame, .plot = row, .opts = opts, .inspect = in, .scale = sc, .empty = empty, .skip = skip, .current_slot = in.current, .last_peak = peak };
}

pub const Bars = struct {
    /// The slot pointed at, or moved to with the keys, with `interactive`,
    /// counted from the left as `line`'s `current_slot` is.
    current_slot: ?usize,
    /// With `readings`, the reading in `current_slot`, numbered from the
    /// oldest as `slot.reading` is; null without `readings`.
    current_reading: ?usize,
    /// The chart has the keyboard.
    focused: bool,
    /// The values at the chart's top and bottom this frame: with
    /// `units`, `min` and the top as it rose or grew to a tick; without,
    /// shares of the height above zero.
    top: f32 = 0,
    bottom: f32 = 0,

    /// The plot's box, open until end. Give it a fill, corners,
    /// clipping or a border. The keyboard ring replaces its border
    /// while it shows. Draw in it before the first next.
    plot: ui.Div,

    // The rest is the chart's own.
    c: *ui.Context,
    holder: ui.Div,
    frame: chart.Frame,
    opts: Options,
    inspect: chart.Inspect,
    scale: Scale,
    /// The slots on the left without a reading, and the readings too old
    /// to show.
    empty: usize,
    skip: usize = 0,
    /// The tallest bar the last frame, and so far this one.
    last_peak: f32,
    peak: f32 = 0,
    next_index: usize = 0,
    open: ?ui.Div = null,
    current_box: ?u32 = null,
    tip: []const u8 = "",

    /// Opens the next slot, ending the one before; null after the last.
    pub fn next(b: *Bars) ?Slot {
        if (b.open) |s| s.end();
        b.open = null;
        // The empty slots before the readings take their room.
        while (b.next_index < b.empty) : (b.next_index += 1) ui.div(b.c).column().w(0).grow().hFull().end();
        if (b.next_index >= b.opts.count) return null;
        const s = ui.div(b.c).column().w(0).grow().hFull();
        b.open = s;
        b.next_index += 1;
        const i = b.next_index - 1;
        if (b.current_slot == i) {
            b.current_box = s.index;
            // Mark a shared point even where this chart has no tooltip.
            if (b.opts.chosen != null) _ = s.bg(theme.tokens(b.c).primary.alpha(design.wash.selected));
        }
        return .{
            .index = i,
            .reading = if (b.opts.readings != null) i - b.empty + b.skip else null,
            .box = s,
            .current = b.current_slot == i,
            .scale = b.scale,
            .peak = &b.peak,
            .baseline = if (b.opts.baseline > 0) @min(b.opts.baseline, 1) else 0,
            .opacity = opacity(i, b.opts.count, b.opts.fade),
        };
    }

    /// Says `text` in a tooltip over the current slot, and to a screen
    /// reader: what it shows ("Tuesday: 2.4 MB/s").
    pub fn tooltip(b: *Bars, text: []const u8) void {
        b.tip = text;
    }

    /// Ends the last slot and the row.
    pub fn end(b: *Bars) void {
        if (b.open) |s| s.end();
        b.open = null;
        const c = b.c;
        const tip = b.current_slot != null and b.tip.len > 0;
        if (tip) if (b.current_box) |i| b.inspect.tooltip(c, c.rects.get(c.node(i).id), b.tip);
        chart.describeScale(c, b.plot.index, b.opts.label, if (tip and b.inspect.speak) b.tip else b.opts.value_text, b.scale.ticks.hint(c), b.inspect.mode, b.opts.chart_text);
        b.inspect.finish(b.plot);
        b.frame.close(c);
        // A new tallest bar on a scale that rises: draw again with it.
        if (b.opts.units and !(b.opts.fixed_max and b.opts.max != null) and b.peak != b.last_peak) {
            kept(c).peak = b.peak;
            c.frameIn(0);
        }
        b.holder.end();
    }
};

/// Slot `i` of `n`'s opacity: `fade` at the leftmost, rising to 1 at the
/// rightmost; 1 without a fade, or with one slot.
pub fn opacity(i: usize, n: usize, fade: ?f32) f32 {
    const f = fade orelse return 1;
    if (n <= 1) return 1;
    const lo = if (f > 0) @min(f, 1) else 0;
    return lo + (1 - lo) * @as(f32, @floatFromInt(@min(i, n - 1))) / @as(f32, @floatFromInt(n - 1));
}

test {
    _ = @import("bars_tests.zig");
    _ = @import("bars_scale_tests.zig");
    _ = @import("bars_history_tests.zig");
}
