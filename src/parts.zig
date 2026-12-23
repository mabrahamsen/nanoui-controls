//! What the pills, panels, captions, callouts and notices draw with: a
//! status's color and a shade of it that reads as text, a glowing dot, a box that listens only for its
//! tooltip, a message said once, one line cut short, and a paragraph
//! centered under a title. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const measure = @import("measure.zig");

/// What a neutral status is drawn in, which each control names: the
/// accent, for what is tinted in it (a pill, a callout, a notice); the
/// muted text, for a word that says how something stands; the text, for
/// a value; or the border, for a box's edge.
pub const Neutral = enum { accent, muted, text, border };

/// The color a control in `status` is drawn in: `color` if set, else the
/// status's, and for neutral the one the control names.
pub fn statusColor(t: theme.Tokens, status: theme.Status, color: ?ui.Color, neutral: Neutral) ui.Color {
    if (color) |col| return col;
    if (status != .neutral) return theme.statusColor(t, status);
    return switch (neutral) {
        .accent => t.primary,
        .muted => t.muted,
        .text => t.foreground,
        .border => t.border,
    };
}

/// The contrast text needs over what is behind it, as WCAG asks of text
/// at the controls' sizes.
pub const text_contrast: f32 = 4.5;

/// `fill` for a box filled with a color with `words` on it: as given
/// where the words read on it at `text_contrast`, else shaded away from
/// them, darker under light words and lighter under dark ones, until they
/// do. A theme's accent and its text, say, at 3.65 to 1 in nanoui's own
/// themes: the fill a primary button, a chosen segment or a count shows.
pub fn readableFill(fill: ui.Color, words: ui.Color) ui.Color {
    if (contrast(words, fill) >= text_contrast) return fill;
    const to: ui.Color = if (contrast(words, .black) > contrast(words, .white)) .black else .white;
    var step: f32 = 0.02;
    while (step <= 1) : (step += 0.02) {
        const shaded = fill.mix(to, step);
        if (contrast(words, shaded) >= text_contrast) return shaded;
    }
    return to;
}

/// `col` for text, or a shade of it toward the theme's text, enough to
/// read at `text_contrast` over the background, a surface and a hovered
/// one (a hovered card, `stat` or row), each tinted with `col` at
/// `tint`'s opacity: a status's color reads faint as text in the light
/// theme, a success's green above all. The dot, icon, tint and border
/// beside it keep `col`.
pub fn readable(t: theme.Tokens, col: ui.Color, tint: f32) ui.Color {
    return readableOn(t, col, &.{ t.background.mix(col, tint), t.surface.mix(col, tint), t.surface_hover.mix(col, tint) });
}

/// `col` for text, or a shade of it toward the theme's text, enough to
/// read at `text_contrast` over each of `unders`, opaque colors: muted
/// text on a selection's tint.
pub fn readableOn(t: theme.Tokens, col: ui.Color, unders: []const ui.Color) ui.Color {
    return shadeOn(t, col, unders, text_contrast);
}

/// `col`, or a shade of it toward the theme's text, enough to stand out
/// from each of `unders`, opaque colors, at `need` to 1: a control's edge.
pub fn shadeOn(t: theme.Tokens, col: ui.Color, unders: []const ui.Color, need: f32) ui.Color {
    var step: f32 = 0;
    while (step < 1) : (step += 0.05) {
        const ink = col.mix(t.foreground, step);
        var least: f32 = std.math.inf(f32);
        for (unders) |u| least = @min(least, contrast(ink, u));
        if (least >= need) return ink;
    }
    return t.foreground;
}

/// `col`, which may be translucent, as it shows over the opaque `under`.
pub fn over(under: ui.Color, col: ui.Color) ui.Color {
    return under.mix(.{ .r = col.r, .g = col.g, .b = col.b }, col.a);
}

/// The contrast of two opaque colors, from 1 to 21, as WCAG measures it.
pub fn contrast(a: ui.Color, b: ui.Color) f32 {
    const la = luminance(a);
    const lb = luminance(b);
    return (@max(la, lb) + 0.05) / (@min(la, lb) + 0.05);
}

/// A color's relative luminance, its channels taken out of sRGB.
fn luminance(col: ui.Color) f32 {
    const ch = struct {
        fn lin(v: f32) f32 {
            return if (v <= 0.04045) v / 12.92 else std.math.pow(f32, (v + 0.055) / 1.055, 2.4);
        }
    };
    return 0.2126 * ch.lin(col.r) + 0.7152 * ch.lin(col.g) + 0.0722 * ch.lin(col.b);
}

/// A status's icon, named as nanoui draws it everywhere: its own icons,
/// where there are no SF Symbols, have no filled info or danger symbol,
/// so those two are outlined.
pub fn statusIcon(status: theme.Status) []const u8 {
    return switch (status) {
        .neutral, .info => "info.circle",
        .success => "checkmark.circle.fill",
        .warning => "exclamationmark.triangle.fill",
        .danger => "xmark.octagon",
    };
}

/// A round dot `diameter` points wide in `color`, glowing at `glow`'s
/// opacity (0 for none).
pub fn dot(c: *ui.Context, color: ui.Color, diameter: f32, glow: f32) void {
    var d = ui.div(c).w(diameter).h(diameter).roundedFull().bg(color);
    if (glow > 0) d = d.shadow(.{ .color = color.alpha(glow), .blur = diameter + 1, .y = 0 });
    d.end();
}

/// A dot for each character of `text`, at most 32, for a secret shown
/// hidden.
pub fn dots(c: *ui.Context, text: []const u8) []const u8 {
    const n = @min(std.unicode.utf8CountCodepoints(text) catch text.len, 32);
    const out = c.alloc().alloc(u8, n * 3) catch return "";
    for (0..n) |i| @memcpy(out[i * 3 ..][0..3], "•");
    return out;
}

/// `box`'s interaction without the pointing hand, and without a click on
/// it taking the keyboard from where it was: for a box that listens only
/// for its tooltip, or is disabled.
pub fn still(c: *ui.Context, box: ui.Div) ui.Interaction {
    const was = c.focusedId();
    const hand = core.handOnClick(c, false);
    defer _ = core.handOnClick(c, hand);
    const it = box.interaction();
    core.moveFocus(c, was);
    return it;
}

/// Says `text` to a screen reader once, when it appears or changes, rather
/// than every frame: for a message that comes and goes in place. Gone for
/// a frame and back, it is said again. Call it just before the message's
/// box is made.
pub fn announceOnce(c: *ui.Context, text: []const u8) void {
    const Said = struct { hash: u64 = 0, frame: u64 = 0 };
    const said = c.state(Said, "announced");
    const h = std.hash.Wyhash.hash(0, text);
    // nanoui remembers a box's state a while after it goes: drawn in the
    // last frame, or this one again, it is still there.
    const there = said.frame + 1 >= c.frame;
    said.frame = c.frame;
    if (said.hash == h and there) return;
    // Not said yet when it didn't fit: the next frame tries again.
    const ok = say(c, text);
    c.state(Said, "announced").hash = if (ok) h else 0;
}

/// The last announcement the controls made in this window.
const Joined = struct { frame: u64 = 0, hash: u64 = 0 };

/// Says `text` to a screen reader after this frame, after what the
/// controls said before it in the frame: nanoui speaks one announcement a
/// frame, so they are joined ("Backup failed. Disk almost full.") within
/// its 256 bytes. Said first, it is cut at a character's edge to fit;
/// after others, it is said whole or not at all. False when it didn't
/// fit: the caller says it again in the next frame. An app's own
/// `ui.access.announce` after it replaces what the controls said, as
/// nanoui has it.
pub fn say(c: *ui.Context, text: []const u8) bool {
    if (text.len == 0) return true;
    const room = core.announcement_room;
    const before = core.announced(c);
    const joined = core.windowState(c, Joined, "nanoui-controls-announcement");
    const ours = joined.frame == c.frame and joined.hash == std.hash.Wyhash.hash(0, before);
    var buf: [room]u8 = undefined;
    var n: usize = 0;
    if (ours and before.len > 0) {
        var ended = false;
        for ([_][]const u8{ ".", "!", "?", "…" }) |end| ended = ended or std.mem.endsWith(u8, before, end);
        const sep = if (ended) " " else ". ";
        if (before.len + sep.len + text.len > room) {
            c.frameIn(0);
            return false;
        }
        @memcpy(buf[0..before.len], before);
        @memcpy(buf[before.len..][0..sep.len], sep);
        n = before.len + sep.len;
    }
    const whole = cutAt(text, room - n);
    @memcpy(buf[n..][0..whole.len], whole);
    n += whole.len;
    ui.access.announce(c, buf[0..n]);
    joined.* = .{ .frame = c.frame, .hash = std.hash.Wyhash.hash(0, buf[0..n]) };
    return true;
}

/// `first` then `then`, as a screen reader says them: a comma between
/// them ("3, alert"), or either alone when the other is empty.
pub fn both(c: *ui.Context, first: []const u8, then: []const u8) []const u8 {
    if (then.len == 0) return first;
    if (first.len == 0) return then;
    return c.print("{s}, {s}", .{ first, then });
}

/// `s` cut to at most `n` bytes, at a character's start.
pub fn cutAt(s: []const u8, n: usize) []const u8 {
    if (s.len <= n) return s;
    var at = n;
    while (at > 0 and s[at] & 0xC0 == 0x80) at -= 1;
    return s[0..at];
}

/// `text` on one line in the room its row leaves, cut short with an
/// ellipsis where the room ends, so it gives way to what is beside it.
/// Returns the box it is in, to describe it.
pub fn oneLine(c: *ui.Context, text: []const u8, style: ui.TextStyle) u32 {
    const room = ui.div(c).column().w(0).grow();
    defer room.end();
    const line = ui.div(c).row().wFull();
    defer line.end();
    var cut = style;
    cut.truncate = .ellipsis;
    ui.text(c, text, cut);
    return room.index;
}

/// `text` centered: on one line when it fits its parent, else wrapped
/// into as few lines as it needs, of about one length, so a paragraph
/// under a centered title neither sits at the left nor leaves its last
/// word alone on a line.
pub fn centeredText(c: *ui.Context, text: []const u8, style: ui.TextStyle) void {
    const outer = ui.div(c).column().wFull().itemsCenter();
    defer outer.end();
    const full = @ceil(measure.textWidth(c, text, style)) + 1;
    // The room as the last frame laid it out; in the first, the text's own.
    const space = if (measure.lastSize(c, outer.index)) |s| s.w else full;
    const lines = @max(1, @ceil(full / @max(space, 1)));
    // Words don't break evenly: a little over an even share each.
    const width = if (lines == 1) full else @min(space, full / lines * 1.12 + 1);
    var wrapped = style;
    wrapped.wrap = true;
    const box = ui.div(c).column().w(width);
    defer box.end();
    ui.text(c, text, wrapped);
}

test "status text reads at 4.5:1 on its tint, on a surface hovered too, in the light and dark themes, a success's green darkened in the light" {
    const T = struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        t.ctx.theme = th;
        const tk = theme.tokens(&t.ctx);
        for ([_]theme.Status{ .neutral, .info, .success, .warning, .danger }) |s| {
            const col = statusColor(tk, s, null, .accent);
            const ink = readable(tk, col, 0.08);
            try std.testing.expect(contrast(ink, tk.background.mix(col, 0.08)) >= text_contrast);
            try std.testing.expect(contrast(ink, tk.surface.mix(col, 0.08)) >= text_contrast);
            try std.testing.expect(contrast(ink, tk.surface_hover.mix(col, 0.08)) >= text_contrast);
            // A figure in the status's color, untinted, on a hovered box.
            const figure = statusColor(tk, s, null, .text);
            try std.testing.expect(contrast(readable(tk, figure, 0), tk.surface_hover) >= text_contrast);
        }
        // Where it reads already, it is as it is.
        try std.testing.expectEqual(tk.foreground, readable(tk, tk.foreground, 0));
    }
    t.ctx.theme = ui.Theme.light;
    const tk = theme.tokens(&t.ctx);
    // About 2:1 on white, as nanoui's light theme has it.
    try std.testing.expect(contrast(tk.success, tk.surface) < 3);
    try std.testing.expect(!std.meta.eql(tk.success, readable(tk, tk.success, 0.08)));
}

test {
    _ = @import("parts_say_tests.zig");
}
