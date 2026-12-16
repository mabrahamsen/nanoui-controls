//! A line chart: one or more histories drawn as lines, oldest on the
//! left, each optionally filled under as an area, on a scale that rises
//! to their peak. A reading that is not a number breaks its line. Drawn
//! with `ui.canvas`.
//!
//!     var l = controls.line(c, &.{ .{ .values = read, .area = 0.15 }, .{ .values = write, .color = t.success } }, .{
//!         .capacity = 60,
//!         .max = 10,
//!         .interactive = true,
//!         .label = "Disk",
//!     });
//!     // `current_slot` is a slot; `reading` is a series' reading in it.
//!     if (l.current_slot) |i| if (l.reading(0, i)) |r| l.tooltip(c.print("{d:.1} MB/s", .{r}));
//!     l.end();
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const chart = @import("chart.zig");
const ticks_mod = @import("ticks.zig");

/// One line of the chart.
pub const Series = struct {
    /// The readings, oldest first from `head`, as a trend's.
    values: []const f32,
    head: usize = 0,
    /// Null takes the theme's accent.
    color: ?ui.Color = null,
    /// The opacity of the area under the line, in its color; 0 fills none.
    area: f32 = 0,
};

pub const Options = struct {
    /// How many readings across: a history's length when full. A shorter
    /// history starts further right.
    capacity: usize,
    /// The parent's width by default; in a row, the room the rest leaves.
    width: ui.Length = .fill,
    height: ui.Length = .{ .px = 64 },
    /// The value at the bottom, and at the top unless a reading goes
    /// higher, as a trend's; null takes the readings' peak.
    min: f32 = 0,
    max: ?f32 = 1,
    fixed_max: bool = false,
    /// The lines' width, in points before `scale`.
    line_width: f32 = 1.5,
    /// Lines across at these values, behind the lines.
    value_lines: []const chart.ValueLine = &.{},
    /// The most lines across at round values, each labelled with its
    /// figure and `tick_units`, as `bars`' (`ticks`): a top that rises
    /// grows on to the next of them, and `fixed_max` keeps it. 0 draws
    /// none.
    ticks: u8 = 0,
    tick_units: []const u8 = "",
    /// With .size, the readings are bytes. The scale's top sets the
    /// unit for all ticks, in place of tick_units.
    tick_figure: ticks_mod.TickFigure = .number,
    /// The value lines' and the ticks' labels in a gutter at the chart's
    /// start or end, as `bars`' axis.
    axis: chart.Axis = .none,
    /// Under the chart at its two ends, as `bars`' ("-60 s", "now").
    start_text: []const u8 = "",
    end_text: []const u8 = "",
    /// The user can point at a reading, or take the keyboard and move
    /// from one to the next with Left and Right, as `bars`:
    /// `Line.current_slot` is its index in the slots, and the chart marks
    /// it.
    interactive: bool = false,
    /// Keys for the readings, oldest first, aligned with the slots on
    /// the right. With chosen, only a slot with a key can be chosen.
    keys: []const i64 = &.{},
    /// The key under inspection, kept by the caller. Interactive
    /// charts can share it to mark the same reading.
    chosen: ?*?i64 = null,
    /// What a screen reader calls an interactive chart without a `label`.
    chart_text: []const u8 = "Chart",
    /// What a screen reader calls the chart and says it shows, as `bars`.
    label: []const u8 = "",
    value_text: []const u8 = "",
    /// Multiplies the chart's lengths, as `bars`.
    scale: f32 = 1,
};

/// Draws `series` and returns the chart, open for a tooltip: `end` it.
pub fn line(c: *ui.Context, series: []const Series, opts: Options) Line {
    const t = theme.tokens(c);
    const k = opts.scale;
    var most: f32 = -std.math.inf(f32);
    for (series) |s| {
        for (0..@min(s.values.len, opts.capacity)) |j| {
            const v = readingOf(s, opts.capacity, opts.capacity - @min(s.values.len, opts.capacity) + j) orelse continue;
            most = @max(most, v);
        }
    }
    // The top grown to a tick, unless fixed.
    const ticks = ticks_mod.scale(opts.min, chart.scaleTop(opts.min, opts.max, opts.fixed_max, most), !(opts.fixed_max and opts.max != null), opts.ticks, opts.tick_units, opts.tick_figure);
    const peak = ticks.top;
    const pad = inset(opts);
    const frame: chart.Frame = .open(c, opts.width, .{ .axis = opts.axis, .lines = opts.value_lines, .ticks = ticks, .lo = opts.min, .hi = peak, .top = pad, .start_text = opts.start_text, .end_text = opts.end_text, .scale = k }, opts.height != .px);
    const box = ui.div(c);
    frame.size(c, box.index, opts.width, opts.height);
    // The slots before the longest history are empty: the pointer and the
    // keys don't stop on them.
    var longest: usize = 0;
    for (series) |s| longest = @max(longest, @min(s.values.len, opts.capacity));
    const in: chart.Inspect = if (opts.interactive) .beginFrom(c, box.index, opts.capacity, opts.capacity - longest, pad, opts.keys, opts.chosen) else .{};
    // The ticks and the value lines first, so the canvas draws over them,
    // and the value lines over the ticks.
    if (opts.ticks > 0) {
        ticks_mod.draw(c, ticks, opts.value_lines, chart.linesHeight(c, opts.height, k, box.index), pad, opts.min, peak, opts.axis == .none, k);
    }
    if (opts.value_lines.len > 0) {
        const lines_h = chart.linesHeight(c, opts.height, k, box.index);
        chart.valueLines(c, opts.value_lines, lines_h, pad, opts.min, peak, opts.axis == .none, k);
    }
    const cv = ui.canvas(c, .{ .absolute = true, .width = .fill, .height = .fill });
    const w = cv.size.w;
    const h = cv.size.h;
    const n = opts.capacity;
    const at = struct {
        fn x(i: usize, count: usize, width: f32, p: f32) f32 {
            return p + (if (count <= 1) 1 else @as(f32, @floatFromInt(i)) / @as(f32, @floatFromInt(count - 1))) * (width - 2 * p);
        }
        fn y(f: f32, height: f32, p: f32) f32 {
            return p + (1 - f) * (height - p);
        }
    };
    if (w > 0 and h > 0) for (series) |s| {
        const col = s.color orelse t.primary;
        // Each run of readings, between breaks, as a line and its area.
        var pts: std.ArrayList(ui.Point) = .empty;
        var i: usize = n - @min(s.values.len, n);
        while (i <= n) : (i += 1) {
            const v = if (i < n) readingOf(s, n, i) else null;
            if (v) |r| {
                const f = chart.level(r, opts.min, peak) orelse 0;
                pts.append(c.alloc(), .{ .x = at.x(i, n, w, pad), .y = at.y(f, h, pad) }) catch break;
                continue;
            }
            if (pts.items.len > 0) {
                // The area, two triangles down from each step of the line,
                // only the line's edge smoothed, so they meet without seams.
                if (s.area > 0) for (pts.items[0 .. pts.items.len - 1], pts.items[1..]) |a, b| {
                    const fill = col.alpha(s.area);
                    cv.triangle(a, b, .{ .x = b.x, .y = h }, fill, 1);
                    cv.triangle(a, .{ .x = b.x, .y = h }, .{ .x = a.x, .y = h }, fill, 0);
                };
                if (pts.items.len == 1) cv.circle(pts.items[0], opts.line_width * k, col) else cv.polyline(pts.items, .{ .width = opts.line_width * k, .color = col });
                pts.clearRetainingCapacity();
            }
        }
    };
    // The current reading: a line down through it, and a dot on each series.
    if (in.current) |i| if (w > 0 and h > 0) {
        const x = at.x(i, n, w, pad);
        cv.line(.{ .x = x, .y = 0 }, .{ .x = x, .y = h }, .{ .width = 1, .color = t.muted.alpha(0.6) });
        for (series) |s| {
            const r = readingOf(s, n, i) orelse continue;
            const f = chart.level(r, opts.min, peak) orelse continue;
            cv.circle(.{ .x = x, .y = at.y(f, h, pad) }, 3.5 * k, t.background);
            cv.circle(.{ .x = x, .y = at.y(f, h, pad) }, 2.5 * k, s.color orelse t.primary);
        }
    };
    return .{ .current_slot = in.current, .focused = in.focused, .top = peak, .bottom = opts.min, .c = c, .plot = box, .frame = frame, .opts = opts, .series = series, .inspect = in, .ticks = ticks };
}

/// How far the readings sit in from the chart's sides and top, so the
/// lines, and the dots marking the current reading, aren't cut off there.
fn inset(opts: Options) f32 {
    return (if (opts.interactive) 3.5 else opts.line_width / 2) * opts.scale;
}

/// Series `s`'s reading in slot `i` of `n`, right-aligned; null where it
/// has none, or one that is not a number.
fn readingOf(s: Series, n: usize, i: usize) ?f32 {
    return chart.slotReading(s.values, s.head, n, i);
}

pub const Line = struct {
    /// The slot pointed at, or moved to with the keys, with `interactive`,
    /// counted from the left as `bars`' `current_slot` is; `reading` gives
    /// a series' reading in it.
    current_slot: ?usize,
    /// The chart has the keyboard.
    focused: bool,
    /// The values at the chart's top and bottom this frame: `max`, or the
    /// peak above it, grown to a tick with `ticks`; and `min`.
    top: f32,
    bottom: f32,

    /// The plot's box, open until end. Give it a fill, corners,
    /// clipping or a border. The keyboard ring replaces its border
    /// while it shows. Draw in it before end.
    plot: ui.Div,

    // The rest is the chart's own.
    c: *ui.Context,
    frame: chart.Frame,
    opts: Options,
    series: []const Series,
    inspect: chart.Inspect,
    ticks: ticks_mod.Ticks,
    tip: []const u8 = "",

    /// Series `s`'s reading in slot `i`, as drawn: null where it has none,
    /// or one that is not a number. For a tooltip on `current_slot`, without
    /// the arithmetic of a history shorter than the slots or kept in a
    /// ring.
    pub fn reading(l: *const Line, s: usize, i: usize) ?f32 {
        if (s >= l.series.len) return null;
        return readingOf(l.series[s], l.opts.capacity, i);
    }

    /// Says `text` in a tooltip by the current reading, and to a screen
    /// reader, as `Bars.tooltip`.
    pub fn tooltip(l: *Line, text: []const u8) void {
        l.tip = text;
    }

    /// Ends the chart.
    pub fn end(l: *Line) void {
        const c = l.c;
        const tip = l.current_slot != null and l.tip.len > 0;
        if (tip) if (c.rects.get(c.node(l.plot.index).id)) |r| {
            const n = l.opts.capacity;
            const pad = inset(l.opts);
            const x = pad + (if (n <= 1) 1 else @as(f32, @floatFromInt(l.current_slot.?)) / @as(f32, @floatFromInt(n - 1))) * (r.w - 2 * pad);
            l.inspect.tooltip(c, .{ .x = r.x + x - 1, .y = r.y, .w = 2, .h = r.h }, l.tip);
        };
        chart.describeScale(c, l.plot.index, l.opts.label, if (tip and l.inspect.speak) l.tip else l.opts.value_text, l.ticks.hint(c), l.opts.interactive, l.opts.chart_text);
        l.inspect.finish(l.plot);
        l.frame.close(c);
    }
};

test {
    _ = @import("line_tests.zig");
}
