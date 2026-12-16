//! Tests of what the controls say to a screen reader in a frame: joined,
//! cut at a character's edge, and what doesn't fit said in the next.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const callout = @import("callout.zig").callout;
const toast_mod = @import("toasts.zig");

/// A backup that fails: a callout, and with it a toast or a second
/// callout, as one event raises them.
const Backup = struct {
    failed: bool = false,
    second: []const u8 = "",
    toast: bool = false,
    list: toast_mod.Toasts = .{},
    /// An announcement of the app's own, after the controls'.
    own: []const u8 = "",

    fn view(x: *Backup, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8).gap(8);
        if (x.failed) {
            _ = callout(c, "The repository is locked.", .{ .status = .danger, .title = "Backup failed" });
            if (x.second.len > 0) _ = callout(c, x.second, .{ .status = .warning });
        }
        root.end();
        if (x.toast and x.failed and x.list.n == 0) _ = x.list.show("Disk almost full", .{ .seconds = 0 });
        _ = toast_mod.toasts(c, &x.list, .{});
        if (x.own.len > 0) ui.access.announce(c, x.own);
    }
};

fn said(t: *ui.Tester) []const u8 {
    return t.ctx.access.announcement[0..t.ctx.access.announcement_len];
}

test "a callout and a toast raised in one frame are both said, in the order they were made" {
    var x: Backup = .{ .toast = true };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Backup.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    x.failed = true;
    t.frame();
    try std.testing.expectEqualStrings("Backup failed. The repository is locked. Disk almost full", said(&t));
}

test "two callouts that appear together are both said, and an app's own announcement after them replaces them" {
    var x: Backup = .{ .second = "Disk almost full." };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Backup.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    x.failed = true;
    t.frame();
    try std.testing.expectEqualStrings("Backup failed. The repository is locked. Disk almost full.", said(&t));
    x.failed = false;
    t.settle(1);
    x.failed = true;
    x.own = "Saved";
    t.frame();
    try std.testing.expectEqualStrings("Saved", said(&t));
}

test "a long message is cut at a character's edge, and one that doesn't fit after another is said in the next frame" {
    // 300 bytes of "é", two bytes each, after a byte that puts the edge of
    // nanoui's 256 in the middle of one.
    var long: [301]u8 = undefined;
    long[0] = 'a';
    for (0..150) |i| @memcpy(long[1 + i * 2 ..][0..2], "é");
    var x: Backup = .{ .second = &long };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Backup.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    x.failed = true;
    t.frame();
    // The first callout, whole: the second doesn't fit after it.
    try std.testing.expectEqualStrings("Backup failed. The repository is locked.", said(&t));
    t.frame();
    // The second in the next, cut where a character ends.
    const second = said(&t);
    try std.testing.expectEqual(@as(usize, 255), second.len);
    try std.testing.expect(std.unicode.utf8ValidateSlice(second));
    try std.testing.expect(std.mem.startsWith(u8, &long, second));
    // Said, it isn't said again.
    t.ctx.access.announcement_len = 0;
    t.frame();
    try std.testing.expectEqualStrings("", said(&t));
}

test "an announcement that has to wait asks an idle window for the next frame" {
    const long: [300]u8 = @splat(97);
    var x: Backup = .{ .second = &long };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Backup.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    x.failed = true;
    t.settle(1);
    try std.testing.expectEqualStrings(long[0..256], said(&t));
}

test "a window shown between two callouts has an announcement of its own" {
    const Window = struct {
        other: ?*ui.Tester = null,
        ready: bool = false,
        fn view(w: *@This(), c: *ui.Context) void {
            if (!w.ready) return;
            if (w.other) |other| {
                _ = callout(c, "First.", .{ .announce = true });
                other.frame();
                _ = callout(c, "Second.", .{ .announce = true });
            } else _ = callout(c, "Other.", .{ .announce = true });
        }
    };
    var a: ui.Tester = undefined;
    var b: ui.Tester = undefined;
    var first: Window = .{ .other = &b };
    var second: Window = .{};
    try b.init(std.testing.allocator, .init(&second, Window.view), .{ .width = 300, .height = 180 });
    defer b.deinit();
    try a.init(std.testing.allocator, .init(&first, Window.view), .{ .width = 300, .height = 180 });
    defer a.deinit();
    first.ready = true;
    second.ready = true;
    a.frame();
    try std.testing.expectEqualStrings("First. Second.", said(&a));
    try std.testing.expectEqualStrings("Other.", said(&b));
}
