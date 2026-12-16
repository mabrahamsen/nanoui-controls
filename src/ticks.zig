//! A chart's ticks: lines across at round values, steps of 1, 2, 2.5 or
//! 5 times a power of ten, each labelled with its figure, in the theme's
//! muted color. `bars`, `trend` and `line` take them as `ticks`, the most
//! lines to draw. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const chart = @import("chart.zig");

/// How a chart writes the figures on its scale.
pub const TickFigure = enum {
    /// A number followed by the caller's tick_units.
    number,
    /// Bytes in the decimal unit of the scale's top.
    size,
};

/// A scale's ticks: `count` of them, `step` apart, the lowest at `first`
/// times the step.
pub const Ticks = struct {
    /// The step between ticks, a round value; 0 for none.
    step: f64 = 0,
    /// The lowest tick, as a multiple of `step`.
    first: i64 = 0,
    count: usize = 0,
    /// The labels' decimals: the fewest that tell the steps apart.
    decimals: u8 = 0,
    /// After each label's figure ("ms", "%").
    units: []const u8 = "",
    /// Bytes per unit on a size scale, null on a number scale.
    bytes: ?f64 = null,
    /// The scale's bottom and top, in the chart's units: the top grown to
    /// a step when it rises.
    bottom: f32 = 0,
    top: f32 = 0,
    /// Taken off each tick's value where it is drawn: a trend draws its
    /// bars from its `min`, as `bars` draws them from 0.
    shift: f32 = 0,

    /// Tick `i`'s value, from the lowest, in the chart's units.
    pub fn value(t: Ticks, i: usize) f64 {
        return @as(f64, @floatFromInt(t.first + @as(i64, @intCast(i)))) * t.step;
    }

    /// Where tick `i` is drawn, on the scale the chart draws on.
    pub fn at(t: Ticks, i: usize) f32 {
        const v: f32 = @floatCast(t.value(i));
        return v - t.shift;
    }

    /// Tick `i`'s label: its figure, then the units ("2.5 ms").
    pub fn label(t: Ticks, c: *ui.Context, i: usize) []const u8 {
        return t.say(c, t.value(i), true);
    }

    /// What a screen reader hears of the scale: "0 to 50 ms". Empty
    /// without ticks.
    pub fn hint(t: Ticks, c: *ui.Context) []const u8 {
        if (t.count == 0) return "";
        // The ends needn't be ticks. Keep their own precision, even
        // when the step is a whole number of GB.
        if (t.bytes) |unit| {
            return c.print("{d} to {d} {s}", .{ endpoint(t.bottom, unit), endpoint(t.top, unit), t.units });
        }
        return c.print("{s} to {s}", .{ t.say(c, t.bottom, false), t.say(c, t.top, true) });
    }

    // The shortest decimal that gives back the same f32 in bytes.
    // For example, 15 GB is stored as 15,000,000,512 bytes.
    fn endpoint(bytes: f32, unit: f64) f64 {
        const size = bytes / unit;
        var k: f64 = 1;
        while (k <= 1e9) : (k *= 10) {
            const rounded = @round(size * k) / k;
            if (@as(f32, @floatCast(rounded * unit)) == bytes) return rounded;
        }
        return size;
    }

    /// Whether a tick at `v`, on the drawn scale, is at the value of one
    /// of `lines`, which is drawn in its place.
    pub fn atLine(t: Ticks, v: f32, lines: []const chart.ValueLine) bool {
        const near: f32 = @floatCast(t.step * 1e-3);
        for (lines) |l| if (@abs(l.value - v) <= near) return true;
        return false;
    }

    /// Whether `v`, on the drawn scale, is on a scale from `lo` to `hi`,
    /// allowing for the rounding of a top grown to a step.
    pub fn within(v: f32, lo: f32, hi: f32) bool {
        const slack = (hi - lo) * 1e-5;
        return v >= lo - slack and v <= hi + slack;
    }

    fn say(t: Ticks, c: *ui.Context, v: f64, with_units: bool) []const u8 {
        var buf: [64]u8 = undefined;
        var fig = figureBuf(&buf, v / (t.bytes orelse 1), t.decimals);
        if (t.bytes != null) {
            if (v == 0) return "0";
            if (t.decimals > 0) fig = std.mem.trimEnd(u8, std.mem.trimEnd(u8, fig, "0"), ".");
        }
        if (!with_units or t.units.len == 0) return c.print("{s}", .{fig});
        // "50%", but "50 ms".
        const gap = if (std.mem.startsWith(u8, t.units, "%")) "" else " ";
        return c.print("{s}{s}{s}", .{ fig, gap, t.units });
    }
};

/// The steps tried, times a power of ten.
const mantissas = [_]f64{ 1, 2, 2.5, 5 };

/// Allowance for a value a hair off a step, as a reading in `f32` is.
const eps = 1e-6;

/// A scale from `bottom` to `top` with at most `most` ticks: the smallest
/// round step that fits that many, each a multiple of it, and with
/// `grows`, the top grown to the next step so the top line has a label.
/// Without `most`, or without room for a tick, there are none, and the
/// top is as it was.
pub fn scale(bottom: f32, top: f32, grows: bool, most: u8, units: []const u8, figure: TickFigure) Ticks {
    const none: Ticks = .{ .units = units, .bottom = bottom, .top = top };
    if (most == 0 or !std.math.isFinite(bottom) or !std.math.isFinite(top) or !(top > bottom)) return none;
    const lo: f64 = bottom;
    const hi: f64 = top;
    // From a tenth of each tick's share of the range, over four decades:
    // past them, no step fits.
    var e: i32 = @intFromFloat(@floor(std.math.log10((hi - lo) / @as(f64, @floatFromInt(most)))));
    e -= 1;
    for (0..16) |j| {
        if (j > 0 and j % mantissas.len == 0) e += 1;
        const m = mantissas[j % mantissas.len];
        const step = m * std.math.pow(f64, 10, @floatFromInt(e));
        var end = if (grows) @ceil(hi / step - eps) * step else hi;
        // Not below the top, a hair off a step or a hair over zero.
        if (@as(f32, @floatCast(end)) < top) end += step;
        const from = @ceil(lo / step - eps);
        const to = @floor(end / step + eps);
        if (!std.math.isFinite(@as(f32, @floatCast(end))) or @abs(from) > 1e15 or @abs(to) > 1e15) continue;
        if (to < from or to - from + 1 > @as(f64, @floatFromInt(most))) continue;
        // 2.5 has a decimal more than its power of ten.
        const unit = @import("size_unit.zig").of(end);
        const places = (if (m == 2.5) 1 - e else -e) + (if (figure == .size) unit.exponent else 0);
        return .{
            .step = step,
            .first = @intFromFloat(from),
            .count = @intFromFloat(to - from + 1),
            .decimals = @intCast(std.math.clamp(places, 0, 9)),
            .units = if (figure == .size) unit.name else units,
            .bytes = if (figure == .size) unit.bytes else null,
            .bottom = bottom,
            .top = @floatCast(end),
        };
    }
    return none;
}

/// "1,250", "0.25", "-40": `v` with `decimals` decimals, its thousands
/// grouped, without a sign on a figure that rounds to 0.
pub fn figureBuf(buf: []u8, v: f64, decimals: u8) []const u8 {
    if (!std.math.isFinite(v)) return "?";
    const k = std.math.pow(f64, 10, @floatFromInt(decimals));
    const scaled = @round(@abs(v) * k);
    if (!(scaled < 1e38)) return "?";
    const q: u128 = @intFromFloat(scaled);
    const unit: u128 = @intFromFloat(k);
    var raw: [48]u8 = undefined;
    const digits = std.fmt.bufPrint(&raw, "{d}", .{q / unit}) catch return "?";
    var w: std.Io.Writer = .fixed(buf);
    if (v < 0 and q > 0) w.writeByte('-') catch return "?";
    for (digits, 0..) |ch, i| {
        if (i > 0 and (digits.len - i) % 3 == 0) w.writeByte(',') catch return "?";
        w.writeByte(ch) catch return "?";
    }
    if (decimals > 0) w.print(".{d:0>[1]}", .{ q % unit, decimals }) catch return "?";
    return w.buffered();
}

/// The color of the ticks' lines: the muted color, faint, so value lines
/// stand out over them.
pub fn lineColor(c: *ui.Context) ui.Color {
    return theme.tokens(c).muted.alpha(0.14);
}

/// Draws `t`'s lines across the open box, `h` points tall, behind what
/// follows, on a scale from `lo` at the bottom to `hi` at `top` points
/// down, as `chart.valueLines` draws its lines: each with its label at its
/// start, above it or, at the top, under it, unless `labels` is false (an
/// axis says them), their room at `scale` `k`. A tick at a value line's
/// value is left out, as is a label that would overlap a value line's or
/// the tick's above it. They sit in a box of their own, there with no
/// ticks too.
pub fn draw(c: *ui.Context, t: Ticks, lines: []const chart.ValueLine, h: f32, top: f32, lo: f32, hi: f32, labels: bool, k: f32) void {
    const box = ui.div(c).absolute().wFull().h(h);
    defer box.end();
    if (!(hi > lo)) return;
    const tk = theme.tokens(c);
    var last: ?f32 = null;
    var i = t.count;
    // From the top down, as an axis reads.
    while (i > 0) {
        i -= 1;
        const v = t.at(i);
        if (!Ticks.within(v, lo, hi) or t.atLine(v, lines)) continue;
        const y = @round(top + (hi - @min(v, hi)) / (hi - lo) * (h - top));
        ui.div(c).absolute().offset(0, @max(0, @min(y, h - 1))).wFull().h(1).bg(lineColor(c)).end();
        if (!labels) continue;
        const ly = if (y - 13 * k >= 0) y - 13 * k else y + 2 * k;
        if (last) |prev| if (ly - prev < 12 * k) continue;
        if (nearLabel(ly, lines, h, top, lo, hi, k)) continue;
        last = ly;
        const d = ui.div(c).absolute().offset(2 * k, ly).h(12 * k);
        defer d.end();
        ui.text(c, t.label(c, i), .{ .size = chart.axis_text_size, .mono = true, .color = tk.muted });
    }
}

/// Whether a label at `y` would overlap one of `lines`' labels, where
/// `chart.valueLines` puts them at `scale` `k`.
fn nearLabel(y: f32, lines: []const chart.ValueLine, h: f32, top: f32, lo: f32, hi: f32, k: f32) bool {
    for (lines) |l| {
        if (l.label.len == 0 or !(l.value >= lo and l.value <= hi)) continue;
        const ly = @max(0, @round(top + (hi - l.value) / (hi - lo) * (h - top)) - 13 * k);
        if (@abs(ly - y) < 12 * k) return true;
    }
    return false;
}

test {
    _ = @import("ticks_tests.zig");
}
