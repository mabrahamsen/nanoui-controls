//! A legend: what a chart's colors stand for, a swatch and a label each,
//! side by side, running on to a new line where the legend's width ends,
//! as text wraps. nanoui breaks the lines as it lays out the frame, at the
//! width the legend has in it.
//!
//!     var l = controls.legend(c, .{});
//!     l.item(t.primary, "App 12.0 GB");
//!     l.itemDetail(t.warning, "Wired 3.0 GB", "▲4.2");
//!     l.trailing("Free 7.0 GB");
//!     l.end();
//!
//! With `width = .fit`, it is only as wide as its items, for a legend
//! beside a chart's title. `swatch` (exported as `legendSwatch`) draws a legend's swatch on
//! its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const design = @import("design.zig");
const tips = @import("tooltip.zig");
const shape_mod = @import("shape.zig");
const parts = @import("parts.zig");
const measure = @import("measure.zig");

pub const Options = struct {
    /// Between the items on a line, in points before `scale`.
    gap: f32 = 14,
    /// Between the lines, in points before `scale`.
    row_gap: f32 = 4,
    /// The labels' size on the type scale; the swatches go with it.
    size: theme.Size = .xs,
    /// The labels' size in points, over `size`, for one between the scale's
    /// steps; the swatches go with it.
    text_size: ?f32 = null,
    /// Labels in the monospaced font, so figures line up.
    mono: bool = false,
    /// The labels' color; null takes the theme's muted text.
    color: ?ui.Color = null,
    /// The items' swatches: squares, dots, or lines for a line chart's
    /// series.
    shape: SwatchShape = .square,
    /// Multiplies the legend's lengths but not its text, as the charts'.
    scale: f32 = 1,
    /// As wide as its parent, or only as wide as its items: they still
    /// run on to a new line where the parent's width ends.
    width: Width = .fill,
    /// What the colors are the key to ("Memory"): a screen reader hears
    /// the items as a list by this name, each item in it.
    label: []const u8 = "",

    pub const Width = enum { fill, fit };
};

/// Opens a legend: add items with `item` or `itemDetail`, then `end`.
pub fn legend(c: *ui.Context, opts: Options) Legend {
    const k = opts.scale;
    // One row that nanoui wraps: as wide as the parent, or with `.fit` as
    // its widest line, which still breaks where the parent's width ends.
    var box = ui.div(c).row().itemsCenter().gap(opts.gap * k).wrapRows(opts.row_gap * k);
    if (opts.width == .fill) box = box.wFull();
    ui.access.describe(c, box.index, .{ .role = .list, .label = opts.label });
    return .{ .c = c, .box = box, .opts = opts };
}

/// A swatch's shape: a rounded square, as a legend's, a dot, or a short
/// line, for a line chart's series.
pub const SwatchShape = enum { square, dot, line };

pub const SwatchOptions = struct {
    /// Sized as a legend's labels at this size, or at `text_size` in
    /// points over it.
    size: theme.Size = .xs,
    text_size: ?f32 = null,
    shape: SwatchShape = .square,
    scale: f32 = 1,
};

/// A swatch of `color` on its own, as a legend draws it: in a chart's
/// title, a table's cell or a tooltip. A decoration to a screen reader.
pub fn swatch(c: *ui.Context, color: ui.Color, opts: SwatchOptions) void {
    const sw = swatchSide(opts);
    const d = switch (opts.shape) {
        .square => ui.div(c).w(sw).h(sw).rounded(shape_mod.corner(sw / 4)),
        .dot => ui.div(c).w(sw).h(sw).roundedFull(),
        .line => ui.div(c).w(swatchWidth(opts)).h(@max(2, @round(sw / 4))).roundedFull(),
    };
    d.bg(color).end();
}

/// A swatch's side, from its labels' size.
fn swatchSide(opts: SwatchOptions) f32 {
    return @round((opts.text_size orelse design.text(opts.size)) * 0.72) * opts.scale;
}

/// How wide a swatch is: a line is longer than it is tall.
fn swatchWidth(opts: SwatchOptions) f32 {
    const sw = swatchSide(opts);
    return if (opts.shape == .line) sw * 1.4 else sw;
}

pub const Legend = struct {
    /// How many lines the items took, so far, as the last frame laid them
    /// out: none in the legend's first frame.
    lines: usize = 0,

    // The rest is the legend's own.
    c: *ui.Context,
    box: ui.Div,
    opts: Options,
    /// The bottom of the last item, as the last frame laid it out.
    bottom: ?f32 = null,

    /// Adds a swatch of `color` and `label`.
    pub fn item(l: *Legend, color: ui.Color, label: []const u8) void {
        l.itemDetail(color, label, "");
    }

    /// As `item`, with `detail` after the label, a point smaller in the
    /// labels' color, such as a peak ("▲4.2").
    pub fn itemDetail(l: *Legend, color: ui.Color, label: []const u8, detail: []const u8) void {
        const c = l.c;
        const k = l.opts.scale;
        const style = l.labelStyle();
        const detail_style = l.detailStyle();
        const inner = @round(style.size * 0.55) * k;
        // Wider than the legend, it has a line of its own, as nanoui
        // shrinks it to the line, its label cut short to keep the detail,
        // and shows whole in a tooltip.
        const it = ui.div(c).row().itemsCenter().gap(inner);
        defer it.end();
        l.count(it);
        swatch(c, color, l.swatchOptions());
        var cut_style = style;
        cut_style.truncate = .ellipsis;
        ui.text(c, label, cut_style);
        const cut = measure.cutOff(c, label, cut_style);
        if (detail.len > 0) ui.text(c, detail, detail_style);
        if (cut) {
            // Said whole too, not as it is cut.
            ui.access.describe(c, it.index, .{ .role = .static_text, .label = label, .value = detail });
            tips.show(c, parts.still(c, it), if (detail.len > 0) c.print("{s} {s}", .{ label, detail }) else label, .{});
        }
    }

    /// `text` at the end of the last line, or of a line of its own when
    /// it doesn't fit there: a total, or what the items leave ("Free 7.0
    /// GB").
    pub fn trailing(l: *Legend, text: []const u8) void {
        // A box that grows to the line's end, the text at its end.
        const end_box = ui.div(l.c).row().itemsCenter().grow();
        defer end_box.end();
        l.count(end_box);
        ui.spacer(l.c);
        ui.text(l.c, text, l.labelStyle());
    }

    /// Ends the legend.
    pub fn end(l: *Legend) void {
        l.box.end();
    }

    /// Counts the line `d`, an item, was on in the last frame, if it
    /// starts one.
    fn count(l: *Legend, d: ui.Div) void {
        const r = l.c.rects.get(l.c.node(d.index).id) orelse return;
        // Centered on one line, items of other heights overlap; one on the
        // next line starts below the last.
        const new_line = if (l.bottom) |b| r.y >= b - 0.01 else true;
        l.bottom = r.y + r.h;
        if (new_line) l.lines += 1;
    }

    fn swatchOptions(l: *const Legend) SwatchOptions {
        return .{ .size = l.opts.size, .text_size = l.opts.text_size, .shape = l.opts.shape, .scale = l.opts.scale };
    }

    fn labelStyle(l: *const Legend) ui.TextStyle {
        return .{ .size = l.opts.text_size orelse design.text(l.opts.size), .mono = l.opts.mono, .color = l.opts.color orelse theme.tokens(l.c).muted };
    }

    fn detailStyle(l: *const Legend) ui.TextStyle {
        const s = l.labelStyle();
        return .{ .size = s.size - 1, .mono = s.mono, .color = s.color };
    }
};

const Memory = struct {
    lines: usize = 0,
    fn view(m: *Memory, c: *ui.Context) void {
        const root = ui.div(c).column().wFull().p(10);
        defer root.end();
        var l = legend(c, .{});
        l.item(.hex(0x22d3ee), "App 12.0 GB");
        l.itemDetail(.hex(0xa78bfa), "Wired 3.0 GB", "▲4.2");
        l.item(.hex(0xfbbf24), "Compressed 1.0 GB");
        l.trailing("Free 7.0 GB");
        m.lines = l.lines;
        l.end();
    }
};

test "a legend's items sit on one line when they fit, what trails at its end" {
    var m: Memory = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&m, Memory.view), .{ .width = 700, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), m.lines);
    const app = t.findText("App 12.0 GB").?;
    const wired = t.findText("Wired 3.0 GB").?;
    try std.testing.expectEqual(app.y, wired.y);
    try std.testing.expect(wired.x > app.x);
    // The detail follows its label, and the trailing text ends the line.
    try std.testing.expect(t.findText("▲4.2").?.x > wired.x);
    const free = t.findText("Free 7.0 GB").?;
    try std.testing.expectApproxEqAbs(@as(f32, 690), free.x + free.w, 1);
}

test "a legend's items run on to new lines in a narrow legend" {
    var m: Memory = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&m, Memory.view), .{ .width = 260, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(m.lines > 1);
    const app = t.findText("App 12.0 GB").?;
    const compressed = t.findText("Compressed 1.0 GB").?;
    try std.testing.expect(compressed.y > app.y);
    // Every item stays inside the legend.
    for ([_][]const u8{ "App 12.0 GB", "Wired 3.0 GB", "▲4.2", "Compressed 1.0 GB", "Free 7.0 GB" }) |s| {
        const r = t.findText(s).?;
        try std.testing.expect(r.x + r.w <= 250.5);
    }
}

test "a legend follows its width as the window changes" {
    var m: Memory = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&m, Memory.view), .{ .width = 700, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), m.lines);
    t.resize(260, 200);
    // The frame that lays the legend out at its new width wraps its items;
    // `lines` says so from the next.
    try std.testing.expect(t.findText("Compressed 1.0 GB").?.y > t.findText("App 12.0 GB").?.y);
    t.frame();
    try std.testing.expect(m.lines > 1);
    t.resize(700, 200);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), m.lines);
}

test "a legend keeps everything inside it at any width" {
    var m: Memory = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&m, Memory.view), .{ .width = 800, .height = 300 });
    defer t.deinit();
    var w: f32 = 250;
    while (w <= 800) : (w += 6) {
        t.resize(w, 300);
        t.settle(1);
        // The legend ends at the root's padding.
        for ([_][]const u8{ "App 12.0 GB", "Wired 3.0 GB", "▲4.2", "Compressed 1.0 GB", "Free 7.0 GB" }) |s| {
            const r = t.findText(s).?;
            try std.testing.expect(r.x + r.w <= w - 10 + 0.5);
        }
    }
}

test {
    _ = @import("legend_tests.zig");
}
