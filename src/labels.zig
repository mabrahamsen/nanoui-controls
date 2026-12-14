//! Small labels the controls draw, in their look: a tag (a stat's
//! change, "+8%") and key caps (a command's shortcut, "⌘⇧P"). Not a
//! control of its own.
//!
//!     labels.tag(c, "+8%", .{ .status = .success, .size = .xs, .pill = true });
//!     labels.keys(c, "⌘⇧P");
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const parts = @import("parts.zig");
const design = @import("design.zig");
const shape_mod = @import("shape.zig");

pub const TagOptions = struct {
    /// Its color; neutral is the theme's text.
    status: theme.Status = .neutral,
    size: theme.Size = .sm,
    /// Round at the ends.
    pill: bool = false,
};

/// `label` on a wash of its color, in a shade of it that reads there.
pub fn tag(c: *ui.Context, label: []const u8, opts: TagOptions) void {
    const t = theme.tokens(c);
    const neutral = opts.status == .neutral;
    const col = if (neutral) t.foreground else theme.statusColor(t, opts.status);
    const wash: f32 = if (neutral) 0.08 else 0.14;
    // The words in a shade of the color that reads on its wash, as a
    // pill's; the wash keeps the color.
    const ink = if (neutral) col else parts.readable(t, col, wash);
    const size = design.text(opts.size) - 1;
    const box = ui.div(c).row().gap(4).itemsCenter().px(size * 0.6).py(size * 0.18).rounded(if (opts.pill and shape_mod.shape().capsule == .round) 99 else shape_mod.corner(5)).bg(col.alpha(wash));
    defer box.end();
    ui.text(c, label, .{ .size = size, .weight = .medium, .color = ink });
}

/// The modifiers' glyphs, each a cap of its own, and their names.
const modifiers = [_][2][]const u8{ .{ "Cmd", "⌘" }, .{ "Shift", "⇧" }, .{ "Alt", "⌥" }, .{ "Ctrl", "⌃" } };

/// One cap a key, small: chords apart by spaces ("G G"), a chord's keys
/// by `+` ("Ctrl+Shift+K"; "Ctrl++" ends in the plus key) or each
/// modifier's glyph ("⌘⇧K"); the rest of a chord is one key ("Esc", "F5").
pub fn keys(c: *ui.Context, text: []const u8) void {
    const row = ui.div(c).row().itemsCenter().gap(5);
    defer row.end();
    var chords = std.mem.tokenizeScalar(u8, text, ' ');
    while (chords.next()) |chord| {
        const group = ui.div(c).row().itemsCenter().gap(2);
        defer group.end();
        var rest = chord;
        while (rest.len > 0) cap(c, takeKey(&rest));
    }
}

/// The first key of `rest`, taken off it.
pub fn takeKey(rest: *[]const u8) []const u8 {
    const s = rest.*;
    for (modifiers) |m| if (std.mem.startsWith(u8, s, m[1])) {
        rest.* = s[m[1].len..];
        return m[1];
    };
    // A plus with no key before it is the plus key.
    if (std.mem.indexOfScalar(u8, s, '+')) |i| if (i > 0) {
        rest.* = s[i + 1 ..];
        return s[0..i];
    };
    rest.* = "";
    return s;
}

/// What a cap reads: the arrows as arrows everywhere, and where shortcuts
/// are written with symbols (`mac`), a modifier spelled out as its glyph
/// and Backspace and Return as ⌫ and ↩.
pub fn legend(key: []const u8, mac: bool) []const u8 {
    const arrows = [_][2][]const u8{ .{ "Left", "←" }, .{ "Right", "→" }, .{ "Up", "↑" }, .{ "Down", "↓" } };
    for (arrows) |a| if (std.ascii.eqlIgnoreCase(key, a[0])) return a[1];
    if (!mac) return key;
    const names = [_][2][]const u8{
        .{ "Backspace", "⌫" },
        .{ "Return", "↩" },
        .{ "Enter", "↩" },
        .{ "Cmd", "⌘" },
        .{ "Command", "⌘" },
        .{ "Shift", "⇧" },
        .{ "Opt", "⌥" },
        .{ "Option", "⌥" },
        .{ "Alt", "⌥" },
        .{ "Ctrl", "⌃" },
        .{ "Control", "⌃" },
    };
    for (names) |a| if (std.ascii.eqlIgnoreCase(key, a[0])) return a[1];
    return key;
}

fn isModifier(key: []const u8) bool {
    for (modifiers) |m| if (std.mem.eql(u8, key, m[1])) return true;
    return std.mem.eql(u8, key, "Ctrl") or std.mem.eql(u8, key, "Shift") or std.mem.eql(u8, key, "Alt");
}

/// One cap, 16 points high: square for a lone character, a symbol (⌘, ⌫,
/// ←) a little larger than a letter or a word, a modifier in the muted
/// text, over a hard edge under it.
fn cap(c: *ui.Context, key: []const u8) void {
    const t = theme.tokens(c);
    const word = legend(key, ui.keys.mac);
    const side: f32 = 16;
    const single = (std.unicode.utf8CountCodepoints(word) catch word.len) == 1;
    const symbol = single and word[0] >= 0x80;
    const dark = c.theme.dark;
    const pad: f32 = if (single) 0 else 4;
    _ = c.open(.{
        .height = .{ .px = side },
        .width = if (single) .{ .px = side } else .auto,
        .min_width = side,
        .padding = .{ .left = pad, .right = pad, .bottom = 1 },
        .align_items = .center,
        .justify = .center,
        .radius = shape_mod.corner(4),
        .background = if (dark) t.surface_hover else t.surface,
        .gradient = if (dark) t.surface else t.background,
        .border = t.border.alpha(if (dark) 0.6 else 0.9),
        .shadow = .{ .color = if (dark) ui.Color.black.alpha(0.6) else t.border, .blur = 0, .y = 1 },
    }, null);
    defer c.end();
    ui.text(c, word, .{ .size = if (symbol) 10.5 else 10, .weight = .medium, .color = if (isModifier(word)) t.muted else t.foreground.alpha(0.82) });
}

test {
    _ = @import("labels_tests.zig");
}
