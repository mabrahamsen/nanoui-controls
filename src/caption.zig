//! A caption: a small heading in muted capitals, heard as a heading, with
//! a muted aside by it if wanted. `captionOpen` leaves its line open, for
//! a pill right after it and, after `trailing()`, a count or a button at
//! the line's end. A panel's title is one.
//!
//!     controls.caption(c, "RETENTION", .{});
//!
//!     const h = controls.captionOpen(c, "LIGHTS", .{});
//!     controls.pill(c, "3 ON", .{});
//!     h.trailing();
//!     ui.text(c, "80%", .{});
//!     h.end();
const std = @import("std");
const ui = @import("ui.zig");
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const parts = @import("parts.zig");
const measure = @import("measure.zig");
const tips = @import("tooltip.zig");

pub const Options = struct {
    /// A point under the type scale's text at that size.
    size: theme.Size = .xs,
    /// The size in points, over `size`'s.
    text_size: ?f32 = null,
    /// Null takes the theme's muted text.
    color: ?ui.Color = null,
    /// An SF Symbol before it, in its color.
    icon: []const u8 = "",
    mono: bool = false,
    /// Heard as a heading by a screen reader, so it can move from section
    /// to section; false for a caption that only labels a value beside it.
    heading: bool = true,
    /// Its level as a heading, 1 to 6: 2 heads a section, the level a
    /// reader assumes; 3 heads a part of one, as a panel's title in a
    /// section. Ignored with `heading` false.
    heading_level: u8 = 2,
    /// A muted note after it, at its size but plain ("16 GB"), heard after
    /// it. Where the line is too narrow for both it is cut short, and
    /// shows whole in a tooltip.
    aside: []const u8 = "",
    /// Cut short with an ellipsis where the room its line leaves ends, so
    /// what is beside it keeps its room: a caption holding a path, before
    /// buttons.
    cut: bool = false,
    /// Multiplies the gaps on its line and its icon, not its text, for an
    /// app that zooms its layout along with `c.setZoom`. A panel's caption
    /// takes the panel's.
    scale: f32 = 1,
};

/// `text` as a small heading: semibold and muted. Write it in capitals.
pub fn caption(c: *ui.Context, text: []const u8, opts: Options) void {
    const drawn = draw(c, text, opts);
    defer drawn.box.end();
    if (drawn.cut.len > 0) tips.show(c, parts.still(c, drawn.box), drawn.cut, .{});
}

/// A caption drawn, its box still open, and its aside when it was cut
/// short, to show whole in a tooltip; empty when it wasn't.
pub const Drawn = struct { box: ui.Div, cut: []const u8 };

/// Draws the caption without its tooltip, for a control that has one
/// button of its line (a folding panel's head) to show.
pub fn draw(c: *ui.Context, text: []const u8, opts: Options) Drawn {
    const t = theme.tokens(c);
    const k = opts.scale;
    const size = opts.text_size orelse design.text(opts.size) - 1;
    const col = opts.color orelse t.muted;
    // Beside an aside, the line goes in a row that wraps, which nanoui
    // holds to its parent's width: a plain row in a column is as wide as
    // its texts, and would leave the aside nothing to give way to.
    const held: ?ui.Div = if (opts.aside.len > 0 and !opts.cut) ui.div(c).row().wrapRows(0) else null;
    var box = ui.div(c).row().itemsCenter().gap(6 * k);
    if (opts.cut) box = box.w(0).grow();
    if (opts.icon.len > 0) ui.icon(c, opts.icon, .{ .size = (size + 1) * k, .color = col });
    const style: ui.TextStyle = .{ .size = size, .weight = .semibold, .mono = opts.mono, .color = col };
    if (opts.cut) {
        const room = parts.oneLine(c, text, style);
        // Beside an aside, room for a word or two of it, so a long aside
        // is cut short before the caption is gone.
        if (opts.aside.len > 0) c.node(room).style.min_width = @min(@ceil(measure.textWidth(c, text, style)), size * cut_least);
    } else ui.text(c, text, style);
    var cut = false;
    if (opts.aside.len > 0) {
        const plain: ui.TextStyle = .{ .size = size, .mono = opts.mono, .color = t.muted, .truncate = .ellipsis };
        ui.text(c, opts.aside, plain);
        cut = measure.cutOff(c, opts.aside, plain);
    }
    if (held) |outer| {
        box.end();
        box = outer;
    }
    const said = if (opts.aside.len > 0) c.print("{s}, {s}", .{ text, opts.aside }) else text;
    ui.access.describe(c, box.index, .{ .role = .static_text, .label = said, .header = opts.heading, .level = if (opts.heading) opts.heading_level else 0 });
    return .{ .box = box, .cut = if (cut) opts.aside else "" };
}

/// The least room a cut caption keeps beside its aside, in its text's
/// size: a dozen letters or so.
const cut_least: f32 = 10;

/// A caption's line, left open: what is drawn in it goes right after the
/// caption, and after `trailing` at the line's end. End it.
pub const CaptionLine = struct {
    // The line's own: callers use the methods.
    c: *ui.Context,
    line: ui.Div,
    cut: bool,

    /// Moves what follows to the line's end. A cut caption takes the room
    /// between, so what follows it is at the end already.
    pub fn trailing(l: CaptionLine) void {
        if (!l.cut) ui.spacer(l.c);
    }

    pub fn end(l: CaptionLine) void {
        l.line.end();
    }
};

/// A caption on a line as wide as its parent, left open for what goes
/// beside it: right after the caption, then, after `trailing`, at the
/// line's end. With `cut`, the caption takes the room between, cut short
/// where what follows begins.
pub fn captionOpen(c: *ui.Context, text: []const u8, opts: Options) CaptionLine {
    const line = ui.div(c).row().wFull().itemsCenter().gap(8 * opts.scale);
    caption(c, text, opts);
    return .{ .c = c, .line = line, .cut = opts.cut };
}

test "a caption is muted and heard as a heading at its level, with its aside after it" {
    const T = struct {
        heading: bool = true,
        level: u8 = 2,
        fn view(x: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().gap(8).p(8);
            defer col.end();
            caption(c, "MEMORY", .{ .aside = "16 GB", .heading = x.heading, .heading_level = x.level });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 60 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(t.findText("16 GB").?.x > t.findText("MEMORY").?.x);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 1), list.items.len);
    try std.testing.expectEqualStrings("MEMORY, 16 GB", list.items[0].label);
    try std.testing.expect(list.items[0].header);
    try std.testing.expectEqual(@as(u8, 2), list.items[0].level);
    x.level = 3;
    t.settle(1);
    list = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(u8, 3), list.items[0].level);
    x.heading = false;
    t.settle(1);
    list = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expect(!list.items[0].header);
    try std.testing.expectEqual(@as(u8, 0), list.items[0].level);
}

test "an open caption line holds a pill by the caption and a figure at its end" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().w(300).p(8);
            defer col.end();
            const h = captionOpen(c, "LIGHTS", .{ .heading_level = 3 });
            ui.text(c, "3 ON", .{});
            h.trailing();
            ui.text(c, "80%", .{});
            h.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 60 });
    defer t.deinit();
    t.settle(1);
    const by = t.findText("3 ON").?;
    const pct = t.findText("80%").?;
    try std.testing.expect(by.x < 120);
    try std.testing.expectApproxEqAbs(@as(f32, 292), pct.x + pct.w, 1);
    // The caption is heard at its level; what follows it, after it.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("LIGHTS", list.items[0].label);
    try std.testing.expectEqual(@as(u8, 3), list.items[0].level);
}

test "a cut caption gives way to what follows it, cut short with an ellipsis" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().w(160).p(8);
            defer col.end();
            const h = captionOpen(c, "/Users/someone/Documents/Projects/a-long-folder", .{ .cut = true });
            h.trailing();
            ui.text(c, "Open", .{});
            h.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 60 });
    defer t.deinit();
    t.settle(1);
    const open = t.findText("Open").?;
    try std.testing.expectApproxEqAbs(@as(f32, 152), open.x + open.w, 1);
}

test "an aside too long for its line is cut short beside the whole caption, whole in a tooltip and to a screen reader" {
    const aside = "video codecs and camera";
    const T = struct {
        cut: bool = false,
        open: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().w(150);
            defer col.end();
            const opts: Options = .{ .aside = aside, .cut = x.cut };
            if (!x.open) return caption(c, "MEDIA ENGINES", opts);
            const h = captionOpen(c, "MEDIA ENGINES", opts);
            h.trailing();
            ui.text(c, "2", .{});
            h.end();
        }
    };
    // Cut, a caption is in a line it shares.
    for ([_]T{ .{}, .{ .open = true }, .{ .open = true, .cut = true } }) |case| {
        var x = case;
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 100 });
        defer t.deinit();
        t.settle(1);
        // The words are drawn whole, and nothing passes the line's end.
        const words = t.findText("MEDIA ENGINES").?;
        try std.testing.expect(!t.hasText(aside));
        for (t.ctx.nodes.items[2..]) |n| if (n.content == .text) {
            const r = t.ctx.rects.get(n.id).?;
            try std.testing.expect(r.w > 0 and r.x + r.w <= 150.5);
        };
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        try std.testing.expectEqualStrings("MEDIA ENGINES, " ++ aside, list.items[0].label);
        t.moveTo(words.x + 4, words.y + words.h / 2);
        t.advance(2);
        try std.testing.expect(t.hasText(aside));
    }
}
