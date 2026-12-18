//! Measuring a box: its size as the last frame laid it out, for what is
//! drawn to fit it (a chart's lines, how far a flow's cells stretch,
//! a form's stacking), and text and symbols as nanoui's layout sizes them
//! (`ui.measureText`, `ui.measureIcon`), before they are drawn. Not a
//! control of its own.
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");

/// The size of box `index` as the last frame laid it out, or null in its
/// first frame. The box is marked as drawn from its last size, so nanoui
/// draws another frame whenever its size changes, whatever changed it (a
/// window resized, or the app's own state), and in its first frame.
pub fn lastSize(c: *ui.Context, index: u32) ?ui.Size {
    const n = c.node(index);
    n.layout_dependent = true;
    const r = c.rects.get(n.id) orelse return null;
    return .{ .w = r.w, .h = r.h };
}

/// The text just drawn, `text` in `style`, was cut short where the last
/// frame laid it out: for showing it whole in a tooltip. Call it right
/// after `ui.text`.
pub fn cutOff(c: *ui.Context, text: []const u8, style: ui.TextStyle) bool {
    const index = core.lastIndex(c);
    const r = c.rects.get(c.node(index).id) orelse return false;
    return textWidth(c, text, style) > r.w + 0.5;
}

/// How wide `text` in `style` lays out on one line in a box of its own:
/// rounded up, to the pixel when nanoui snaps text to pixels, to the
/// point when not.
pub fn textWidth(c: *ui.Context, text: []const u8, style: ui.TextStyle) f32 {
    var line = style;
    line.wrap = false;
    return ui.measureText(c, text, line, null).w;
}

/// The height of a line of text in `style`, unrounded.
pub fn lineHeight(c: *ui.Context, style: ui.TextStyle) f32 {
    return ui.measureText(c, "", style, null).line_height;
}

/// How many lines `text` in `style` wraps to in `room` points.
pub fn lineCount(c: *ui.Context, text: []const u8, style: ui.TextStyle, room: f32) usize {
    var wrapped = style;
    wrapped.wrap = true;
    wrapped.max_lines = 0;
    return ui.measureText(c, text, wrapped, room).lines;
}

/// How wide the symbol `name` lays out at `size` and `weight`: `size`
/// where there is no such symbol.
pub fn iconWidth(c: *ui.Context, name: []const u8, size: f32, weight: ui.Weight) f32 {
    return ui.measureIcon(c, name, size, weight).w;
}

test "text is measured as nanoui lays it out, rounded up, and wraps to its lines" {
    const std = @import("std");
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 10, .height = 10 });
    defer t.deinit();
    const style: ui.TextStyle = .{ .size = 13 };
    const w = textWidth(&t.ctx, "Backup finished", style);
    try std.testing.expect(w > textWidth(&t.ctx, "Backup", style));
    try std.testing.expectEqual(@ceil(w), w);
    try std.testing.expect(lineHeight(&t.ctx, style) > 0);
    try std.testing.expectEqual(@as(usize, 1), lineCount(&t.ctx, "Backup finished", style, w + 1));
    try std.testing.expect(lineCount(&t.ctx, "Backup finished", style, w / 2) >= 2);
}

test "a symbol's width is nanoui's, and a name it doesn't know is as wide as its size" {
    const std = @import("std");
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 100, .height = 40 });
    defer t.deinit();
    t.settle(1);
    const w = iconWidth(&t.ctx, "magnifyingglass", 14, .regular);
    try std.testing.expect(w > 0 and w < 40);
    try std.testing.expectEqual(@as(f32, 14), iconWidth(&t.ctx, "no.such.symbol.here", 14, .regular));
}
