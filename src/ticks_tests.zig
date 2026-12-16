//! The ticks' tests: the round steps for scales of each size, the top
//! grown to a step or kept, the labels' decimals, value lines over ticks,
//! the scale in the charts' results and what a screen reader hears.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const ticks_mod = @import("ticks.zig");
const scale = ticks_mod.scale;
const bars = @import("bars.zig").bars;
const trend = @import("trend.zig").trend;
const line = @import("line.zig").line;
const red = @import("chart_tests.zig").red;

/// The values of `t`'s ticks, from the lowest.
fn values(t: ticks_mod.Ticks, out: []f64) []f64 {
    for (out[0..t.count], 0..) |*v, i| v.* = t.value(i);
    return out[0..t.count];
}

fn expectTicks(want: []const f64, t: ticks_mod.Ticks) !void {
    var buf: [16]f64 = undefined;
    const got = values(t, &buf);
    try std.testing.expectEqual(want.len, got.len);
    for (want, got) |w, g| try std.testing.expectApproxEqAbs(w, g, 1e-9);
}

test "ticks fall on round steps, as many as fit, for scales of each size" {
    // 0.7 grows to 0.8, in steps of 0.2.
    const small = scale(0, 0.7, true, 5, "", .number);
    try expectTicks(&.{ 0, 0.2, 0.4, 0.6, 0.8 }, small);
    try std.testing.expectApproxEqAbs(@as(f32, 0.8), small.top, 1e-6);
    // 7 grows to 8, in steps of 2.
    const seven = scale(0, 7, true, 5, "", .number);
    try expectTicks(&.{ 0, 2, 4, 6, 8 }, seven);
    try std.testing.expectEqual(@as(f32, 8), seven.top);
    // 42: steps of 10 would take six lines to 50, so steps of 20 to 60;
    // with six, steps of 10.
    try expectTicks(&.{ 0, 20, 40, 60 }, scale(0, 42, true, 5, "", .number));
    try expectTicks(&.{ 0, 10, 20, 30, 40, 50 }, scale(0, 42, true, 6, "", .number));
    // 1,250 in steps of 250, its own top a step.
    const big = scale(0, 1250, true, 6, "", .number);
    try std.testing.expectEqual(@as(f64, 250), big.step);
    try std.testing.expectEqual(@as(f32, 1250), big.top);
    // From below zero to above it, through zero.
    const across = scale(-40, 25, true, 5, "", .number);
    try expectTicks(&.{ -40, -20, 0, 20, 40 }, across);
    try std.testing.expectEqual(@as(f32, 40), across.top);
    // All below zero, as readings in dBm are, on a fixed scale.
    try expectTicks(&.{ -80, -60, -40 }, scale(-90, -30, false, 4, "", .number));
    // From a min above zero, at its multiples of the step.
    try expectTicks(&.{ 25, 50, 75, 100, 125 }, scale(20, 110, true, 5, "", .number));
}

test "a fixed top stays, the ticks found inside it" {
    const t = scale(0, 42, false, 5, "", .number);
    try std.testing.expectEqual(@as(f32, 42), t.top);
    try expectTicks(&.{ 0, 10, 20, 30, 40 }, t);
}

test "no ticks without room for one, or when none are asked for" {
    try std.testing.expectEqual(@as(usize, 0), scale(0, 42, true, 0, "", .number).count);
    try std.testing.expectEqual(@as(usize, 0), scale(5, 5, true, 5, "", .number).count);
    try std.testing.expectEqual(@as(usize, 0), scale(0, std.math.nan(f32), true, 5, "", .number).count);
    try std.testing.expectEqual(@as(usize, 0), scale(0, std.math.inf(f32), true, 5, "", .number).count);
    // A top that grows can't have one line only: its bottom and its top.
    const one = scale(0, 42, true, 1, "", .number);
    try std.testing.expectEqual(@as(usize, 0), one.count);
    try std.testing.expectEqual(@as(f32, 42), one.top);
}

test "ticks stay few and finite, whatever the floats" {
    const awkward = [_]f32{ 0, -0.0, 1, -1, 0.7, 1e-45, -1e-45, 1e30, -1e30, std.math.floatMax(f32), -std.math.floatMax(f32), std.math.inf(f32), std.math.nan(f32) };
    for (awkward) |lo| for (awkward) |hi| for ([_]u8{ 0, 1, 2, 5, 255 }) |most| for ([_]bool{ false, true }) |grows| {
        const t = scale(lo, hi, grows, most, "", .number);
        try std.testing.expect(t.count <= most);
        if (t.count > 0) try std.testing.expect(std.math.isFinite(t.top) and t.top >= hi);
    };
}

test "labels take the fewest decimals that tell the steps apart, their thousands grouped" {
    var buf: [32]u8 = undefined;
    const quarters = scale(0, 1, true, 5, "", .number);
    try std.testing.expectEqual(@as(f64, 0.25), quarters.step);
    try std.testing.expectEqual(@as(u8, 2), quarters.decimals);
    try std.testing.expectEqualStrings("0.75", ticks_mod.figureBuf(&buf, quarters.value(3), quarters.decimals));
    try std.testing.expectEqual(@as(u8, 1), scale(0, 0.7, true, 5, "", .number).decimals);
    try std.testing.expectEqual(@as(u8, 1), scale(0, 10, true, 5, "", .number).decimals);
    try std.testing.expectEqual(@as(u8, 0), scale(0, 100, true, 5, "", .number).decimals);
    try std.testing.expectEqual(@as(u8, 0), scale(0, 42, true, 5, "", .number).decimals);
    try std.testing.expectEqualStrings("1,250", ticks_mod.figureBuf(&buf, 1250, 0));
    try std.testing.expectEqualStrings("-1,250.5", ticks_mod.figureBuf(&buf, -1250.5, 1));
    try std.testing.expectEqualStrings("0.0", ticks_mod.figureBuf(&buf, -0.01, 1));
    try std.testing.expectEqualStrings("2.5", ticks_mod.figureBuf(&buf, 2.5, 1));
}

/// Bars in units to `peak`, `ticks` of them in ms, and what they returned.
const Latency = struct {
    peak: f32 = 42,
    fixed: bool = false,
    lines: []const @import("chart.zig").ValueLine = &.{},
    axis: @import("chart.zig").Axis = .none,
    top: f32 = 0,
    bottom: f32 = 0,
    scale: f32 = 1,

    fn view(x: *Latency, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(10);
        defer root.end();
        const read = [_]f32{ 12, x.peak, 20 };
        var b = bars(c, .{ .count = 3, .units = true, .max = if (x.fixed) x.peak else 10, .fixed_max = x.fixed, .ticks = 6, .tick_units = "ms", .value_lines = x.lines, .axis = x.axis, .height = .{ .px = 120 }, .label = "Latency", .scale = x.scale });
        while (b.next()) |slot| slot.bar(&.{.{ .value = read[slot.index], .color = red }});
        x.top = b.top;
        x.bottom = b.bottom;
        b.end();
    }
};

/// How many lines the ticks drew.
fn tickLines(t: *ui.Tester) usize {
    const color = ticks_mod.lineColor(&t.ctx);
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (std.meta.eql(bg, color)) {
        n += 1;
    };
    return n;
}

test "bars' top grows to the next step, labelled, and they say their top and bottom" {
    var x: Latency = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Latency.view), .{ .width = 400, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 50), x.top);
    try std.testing.expectEqual(@as(f32, 0), x.bottom);
    try std.testing.expectEqual(@as(usize, 6), tickLines(&t));
    try std.testing.expect(t.hasText("50 ms") and t.hasText("20 ms") and t.hasText("0 ms"));
    // A screen reader hears the scale once, as the chart's hint.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 1), list.items.len);
    try std.testing.expectEqualStrings("Latency", list.items[0].label);
    try std.testing.expectEqualStrings("0 to 50 ms", list.items[0].hint);
    // A taller bar grows it again.
    x.peak = 51;
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 60), x.top);
    try std.testing.expect(t.hasText("60 ms"));
}

test "bars with a fixed max keep their top, the ticks inside it" {
    var x: Latency = .{ .fixed = true };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Latency.view), .{ .width = 400, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 42), x.top);
    try std.testing.expect(t.hasText("40 ms") and !t.hasText("50 ms"));
    try std.testing.expectEqual(@as(usize, 5), tickLines(&t));
}

test "a value line is drawn over the ticks, and a tick at its value is left out" {
    for ([_]@import("chart.zig").Axis{ .none, .end }) |axis| {
        var x: Latency = .{ .lines = &.{.{ .value = 50, .label = "limit" }}, .axis = axis };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Latency.view), .{ .width = 400, .height = 200 });
        defer t.deinit();
        t.settle(1);
        try std.testing.expectEqual(@as(usize, 5), tickLines(&t));
        // Inside the chart, the label at the top is over 40's too.
        try std.testing.expect(t.hasText("limit") and !t.hasText("50 ms") and t.hasText("30 ms"));
        try std.testing.expectEqual(axis == .end, t.hasText("40 ms"));
        // The value line comes after the ticks, so it paints over them.
        const color = ticks_mod.lineColor(&t.ctx);
        var last_tick: usize = 0;
        var value_line: usize = 0;
        for (t.ctx.nodes.items, 0..) |node, i| if (node.style.background) |bg| if (node.style.height == .px and node.style.height.px == 1) {
            if (std.meta.eql(bg, color)) last_tick = i else value_line = i;
        };
        try std.testing.expect(value_line > last_tick);
    }
}

/// The box around the text `str`.
fn labelBox(t: *ui.Tester, str: []const u8) ui.Rect {
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .text => |tx| if (std.mem.eql(u8, tx.str, str)) return t.ctx.rects.get(t.ctx.nodes.items[node.parent].id).?,
        else => {},
    };
    unreachable;
}

test "without an axis, the labels' room over their lines follows scale" {
    for ([_]f32{ 1, 2 }) |k| {
        var x: Latency = .{ .lines = &.{.{ .value = 25, .label = "limit" }}, .scale = k };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Latency.view), .{ .width = 400, .height = 400 });
        defer t.deinit();
        t.settle(1);
        // Each label's box is 12 points tall at 1, and ends a point over
        // a line: the value line's, and a tick's.
        const color = ticks_mod.lineColor(&t.ctx);
        var value_y: ?f32 = null;
        var tick_ys: [8]f32 = undefined;
        var n: usize = 0;
        for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (node.style.height == .px and node.style.height.px == 1) {
            const y = t.ctx.rects.get(node.id).?.y;
            if (std.meta.eql(bg, color)) {
                tick_ys[n] = y;
                n += 1;
            } else value_y = y;
        };
        const limit = labelBox(&t, "limit");
        try std.testing.expectEqual(12 * k, limit.h);
        try std.testing.expectEqual(value_y.?, limit.y + 13 * k);
        const tick = labelBox(&t, "20 ms");
        try std.testing.expectEqual(12 * k, tick.h);
        try std.testing.expect(std.mem.indexOfScalar(f32, tick_ys[0..n], tick.y + 13 * k) != null);
    }
}

test "a trend returns its scale, grown to a step from its min, and draws its ticks there" {
    const T = struct {
        got: ?@import("trend.zig").Trend = null,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(200).p(10);
            defer root.end();
            x.got = trend(c, &.{ 30, 60, 90 }, .{ .capacity = 5, .min = 20, .max = 110, .ticks = 5, .tick_units = "°C", .height = .{ .px = 105 }, .baseline = 0 });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 125), x.got.?.top);
    try std.testing.expectEqual(@as(f32, 20), x.got.?.bottom);
    try std.testing.expect(t.hasText("125 °C") and t.hasText("25 °C"));
    // 25 is 5 of the 105 above the bottom.
    const color = ticks_mod.lineColor(&t.ctx);
    var lowest: f32 = 0;
    for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (std.meta.eql(bg, color)) {
        lowest = @max(lowest, t.ctx.rects.get(node.id).?.y - 10);
    };
    try std.testing.expectEqual(@as(f32, 100), lowest);
}

test "a line returns its scale: the top grown to a step, or kept" {
    const T = struct {
        fixed: bool = false,
        top: f32 = 0,
        bottom: f32 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            var l = line(c, &.{.{ .values = &.{ 10, 70, 30 } }}, .{ .capacity = 3, .min = 0, .max = if (x.fixed) 70 else 50, .fixed_max = x.fixed, .ticks = 5, .tick_units = "%", .label = "Load" });
            x.top = l.top;
            x.bottom = l.bottom;
            l.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.settle(1);
    // 70 in steps of 20 grows to 80.
    try std.testing.expectEqual(@as(f32, 80), x.top);
    try std.testing.expectEqual(@as(f32, 0), x.bottom);
    try std.testing.expect(t.hasText("80%") and t.hasText("0%"));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("0 to 80%", list.items[0].hint);
    x.fixed = true;
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 70), x.top);
    try std.testing.expect(t.hasText("60%") and !t.hasText("80%"));
}

test "a chart without ticks draws none and has no hint" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            var b = bars(c, .{ .count = 2, .units = true, .label = "Plain" });
            while (b.next()) |slot| slot.bar(&.{.{ .value = 1, .color = red }});
            b.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), tickLines(&t));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("", list.items[0].hint);
}

test "byte ticks take the unit of the rounded top and keep the step's precision" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(320);
            defer root.end();
            var l = line(c, &.{.{ .values = &.{ 200e6, 980e6 } }}, .{ .capacity = 2, .ticks = 5, .tick_figure = .size, .tick_units = "%", .axis = .start, .height = .{ .px = 120 }, .label = "Files" });
            l.end();
            var b = bars(c, .{ .count = 1, .units = true, .ticks = 4, .tick_figure = .size, .axis = .end, .height = .{ .px = 100 }, .label = "Disk" });
            while (b.next()) |slot| slot.bar(&.{.{ .value = 12.4e9, .color = red }});
            b.end();
            _ = trend(c, &.{ 1.25e9, 1.48e9 }, .{ .capacity = 3, .min = 1.1e9, .ticks = 3, .tick_figure = .size, .height = .{ .px = 100 }, .axis = .start, .label = "Memory" });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 350, .height = 360 });
    defer t.deinit();
    t.settle(1);
    for ([_][]const u8{ "0", "0.25 GB", "0.5 GB", "0.75 GB", "1 GB", "5 GB", "10 GB", "15 GB", "1.2 GB", "1.4 GB", "1.6 GB" }) |label| {
        errdefer std.debug.print("missing {s}\n", .{label});
        try std.testing.expect(t.hasText(label));
    }
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("0 to 1 GB", list.items[0].hint);
    try std.testing.expectEqualStrings("0 to 15 GB", list.items[1].hint);
    try std.testing.expectEqualStrings("1.1 to 1.6 GB", list.items[2].hint);
}
