//! A trend: a history drawn as bars, oldest first, scaled to its peak,
//! the older bars fainter. A CPU's load, a temperature, traffic over the
//! last minute. The caller keeps the history, in a slice or a ring, and
//! adds a reading to it each time one comes. It returns its scale this
//! frame, for a caller to show elsewhere.
//!
//!     _ = controls.trend(c, temps, .{ .capacity = 60, .min = 20, .max = 110, .label = "Temperature", .value_text = "62 °C" });
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const chart = @import("chart.zig");
const bars_mod = @import("bars.zig");
const ticks_mod = @import("ticks.zig");

pub const Options = struct {
    /// How many slots: the history's length when full. A shorter history
    /// leaves the oldest slots, on the left, empty.
    capacity: usize,
    /// Where the oldest reading is in `values`, for a history kept in a
    /// ring that wraps around its end; 0 for one kept in order.
    head: usize = 0,
    /// The parent's width by default; in a row, the room the rest leaves.
    width: ui.Length = .fill,
    height: ui.Length = .{ .px = 16 },
    /// Between the bars; null keeps a hairline of one point at any scale.
    gap: ?f32 = null,
    /// Every bar's color; null takes the theme's accent.
    color: ?ui.Color = null,
    /// Colors from the bottom to the top, blended between: a bar takes
    /// the color at its height, such as from cool to hot. Takes over from
    /// `color`.
    ramp: []const ui.Color = &.{},
    /// The value at the bottom.
    min: f32 = 0,
    /// The value at the top. A history that goes higher raises the top to
    /// its peak, so a quiet history doesn't fill the chart and a loud one
    /// isn't cut off, unless `fixed_max`. Null takes the history's peak,
    /// as every chart with a scale does.
    max: ?f32 = 1,
    /// The top stays at `max`, and readings above it are drawn full.
    fixed_max: bool = false,
    /// The shortest bar, as a share of the height, so a reading at `min`
    /// still shows as a line.
    baseline: f32 = 0.03,
    /// The oldest bar's opacity, rising to 1 at the newest; null keeps
    /// every bar opaque.
    fade: ?f32 = 0.35,
    /// Lines across at these values, behind the bars.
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
    /// The value lines' and the ticks' labels in a gutter beside the
    /// chart, and texts under it, as `bars`' (`axis`, `start_text`,
    /// `end_text`).
    axis: chart.Axis = .none,
    start_text: []const u8 = "",
    end_text: []const u8 = "",
    /// The user can point at a reading, or take the keyboard and step
    /// through them, as `bars`: each says its `tips` text in a tooltip and
    /// to a screen reader, one a reading shown, oldest first.
    interactive: bool = false,
    /// Keys for the readings, oldest first, aligned with the slots on
    /// the right. With chosen, only a slot with a key can be chosen.
    keys: []const i64 = &.{},
    /// The key under inspection, kept by the caller. Interactive
    /// charts can share it to mark the same reading.
    chosen: ?*?i64 = null,
    tips: []const []const u8 = &.{},
    /// What a screen reader calls the chart, and says it shows, as `bars`.
    label: []const u8 = "",
    value_text: []const u8 = "",
    chart_text: []const u8 = "Chart",
    /// Multiplies the chart's lengths, as `bars`.
    scale: f32 = 1,
};

/// What a trend drew: its scale this frame.
pub const Trend = struct {
    /// The values at the chart's top and bottom: `max`, or the peak above
    /// it, grown to a tick with `ticks`; and `min`.
    top: f32,
    bottom: f32,
};

/// Draws `values`, oldest first (from `head`), as a bar each,
/// right-aligned in `capacity` slots; with more values than slots, the
/// newest. A value that is not a number or is infinite is no reading: its
/// slot stays empty, and it doesn't count toward the peak. Returns its
/// scale, for the caller to show elsewhere ("peak 42 ms").
pub fn trend(c: *ui.Context, values: []const f32, opts: Options) Trend {
    const col = opts.color orelse theme.tokens(c).primary;
    const shown = @min(values.len, opts.capacity);
    const skip = values.len - shown;
    const head = if (values.len > 0) opts.head % values.len else 0;
    var most: f32 = -std.math.inf(f32);
    for (0..shown) |i| {
        const v = values[(head + skip + i) % values.len];
        if (std.math.isFinite(v)) most = @max(most, v);
    }
    const fixed = opts.fixed_max and opts.max != null;
    // The ticks in the trend's units, the top grown to one unless fixed.
    var ticks = ticks_mod.scale(opts.min, chart.scaleTop(opts.min, opts.max, opts.fixed_max, most), !fixed, opts.ticks, opts.tick_units, opts.tick_figure);
    const peak = ticks.top;
    // Drawn as bars in units from `min`, so the bars rise from the bottom
    // whatever `min` is, and value lines, ticks and an axis sit on the
    // same scale.
    const range = peak - opts.min;
    ticks.shift = opts.min;
    const lines = c.alloc().alloc(chart.ValueLine, opts.value_lines.len) catch @panic("trend: out of memory");
    for (lines, opts.value_lines[0..lines.len]) |*l, v| l.* = .{ .value = v.value - opts.min, .label = v.label };
    var b = bars_mod.barsTicked(c, .{
        .count = opts.capacity,
        .readings = shown,
        .units = true,
        .max = range,
        .fixed_max = true,
        .width = opts.width,
        .height = opts.height,
        .gap = opts.gap,
        .value_lines = lines,
        .baseline = opts.baseline,
        .fade = opts.fade,
        .axis = opts.axis,
        .start_text = opts.start_text,
        .end_text = opts.end_text,
        .interactive = opts.interactive,
        .keys = opts.keys,
        .chosen = opts.chosen,
        .label = opts.label,
        .value_text = opts.value_text,
        .chart_text = opts.chart_text,
        .scale = opts.scale,
    }, if (opts.ticks > 0) ticks else null, &.{.{ .values = values, .head = opts.head }});
    defer b.end();
    if (b.current_reading) |r| if (r < opts.tips.len) b.tooltip(opts.tips[r]);
    while (b.next()) |slot| {
        const r = chart.slotReading(values, opts.head, opts.capacity, slot.index) orelse continue;
        const v = chart.level(r, opts.min, peak) orelse continue;
        const base = if (opts.ramp.len > 0) chart.rampColor(opts.ramp, v) else col;
        slot.bar(&.{.{ .value = v * range, .color = base }});
    }
    return .{ .top = peak, .bottom = opts.min };
}

/// Where `x` falls between `min` and `peak`, as the charts share it.
pub const level = chart.level;

/// Slot `i` of `n`'s opacity, as `bars` fades its slots.
pub const opacity = bars_mod.opacity;

test {
    _ = @import("trend_tests.zig");
}
