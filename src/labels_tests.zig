const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const labels = @import("labels.zig");

fn split(text: []const u8, want: []const []const u8) !void {
    var rest = text;
    var n: usize = 0;
    while (rest.len > 0) : (n += 1) {
        try std.testing.expect(n < want.len);
        try std.testing.expectEqualStrings(want[n], labels.takeKey(&rest));
    }
    try std.testing.expectEqual(want.len, n);
}

test "a chord is a cap a key: by its modifiers' glyphs, or by plus signs" {
    try split("⌘K", &.{ "⌘", "K" });
    try split("⇧⌘P", &.{ "⇧", "⌘", "P" });
    try split("Ctrl+Shift+K", &.{ "Ctrl", "Shift", "K" });
    try split("Ctrl++", &.{ "Ctrl", "+" });
    try split("+", &.{"+"});
    try split("Esc", &.{"Esc"});
    try split("↑↓", &.{"↑↓"});
}

test "a key spelled out reads as its symbol only where shortcuts use symbols, an arrow everywhere" {
    try std.testing.expectEqualStrings("⌘", labels.legend("Cmd", true));
    try std.testing.expectEqualStrings("Cmd", labels.legend("Cmd", false));
    try std.testing.expectEqualStrings("↩", labels.legend("enter", true));
    try std.testing.expectEqualStrings("←", labels.legend("left", false));
    try std.testing.expectEqualStrings("K", labels.legend("K", true));
}
