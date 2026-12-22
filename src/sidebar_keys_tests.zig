//! The sidebar's tests of where its keys start, where they go back to,
//! and typing to move to a row.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const helpers = @import("sidebar_tests.zig");
const Mail = helpers.Mail;
const start = helpers.start;

test "with nothing selected, the keys start at the first row, and the keys they take are their own" {
    var m: Mail = .{ .selected = null };
    var t: ui.Tester = undefined;
    try start(&m, &t);
    defer t.deinit();
    t.key(.tab);
    t.settle(1);
    // The first row shows the keys are on it.
    var ringed = false;
    for (t.ctx.nodes.items) |node| if (node.style.border != null) {
        ringed = true;
    };
    try std.testing.expect(ringed);
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualStrings("inbox", m.selected.?);
    t.key(.end);
    t.key(.home);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), m.leaked);
    // Offered first as shortcuts, as the Mac offers them, they are its own
    // too.
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.end }));
    t.settle(1);
    try std.testing.expect(!std.mem.eql(u8, "inbox", m.selected.?));
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.home }));
    t.settle(1);
    try std.testing.expectEqualStrings("inbox", m.selected.?);
}

test "when the keys' row is folded away, they go back to the selected row" {
    var m: Mail = .{ .selected = "sent", .start_focused = true, .choose_on_enter = true };
    var t: ui.Tester = undefined;
    try start(&m, &t);
    defer t.deinit();
    // To "travel", then fold its group from outside: the keys go back to
    // the selected row, "sent", and Down from there is the group's
    // heading, which Enter opens.
    t.key(.end);
    t.settle(1);
    m.folders_open = false;
    t.settle(1);
    t.key(.down);
    t.key(.enter);
    t.settle(1);
    try std.testing.expect(m.folders_open);
    try std.testing.expectEqualStrings("sent", m.selected.?);
}

test "typing a row's first letters moves the keys to it, and a letter again to the next" {
    var m: Mail = .{ .start_focused = true };
    var t: ui.Tester = undefined;
    try start(&m, &t);
    defer t.deinit();
    t.typeText("se");
    t.settle(1);
    try std.testing.expectEqualStrings("sent", m.selected.?);
    // After a pause, a new start.
    t.advance(1.5);
    t.typeText("w");
    t.settle(1);
    try std.testing.expectEqualStrings("work", m.selected.?);
    // "f", then "f" again: "family", then on past it to the next row that
    // begins with "f", the folders' heading, which isn't chosen.
    t.advance(1.5);
    t.typeText("f");
    t.settle(1);
    try std.testing.expectEqualStrings("family", m.selected.?);
    t.typeText("f");
    t.settle(1);
    try std.testing.expectEqualStrings("family", m.selected.?);
    // Down from the heading: its first row.
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualStrings("work", m.selected.?);
}

test "the keys' row takes the app's focus ring, when it sets one" {
    var m: Mail = .{ .selected = null };
    var t: ui.Tester = undefined;
    try start(&m, &t);
    defer t.deinit();
    t.key(.tab);
    const red = ui.Color.hex(0xff0000);
    t.ctx.focus_ring = .{ .color = red, .width = 3 };
    t.frame();
    var ringed: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, red) and node.style.border_width == 3) {
        ringed += 1;
    };
    try std.testing.expectEqual(@as(usize, 1), ringed);
}

test "typing finds a row by a letter outside ASCII, in either case, and the next as it is typed again" {
    const Screen = struct {
        selected: ?[]const u8 = "oslo",
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).column().w(220).h(400);
            defer box.end();
            var sb = @import("sidebar.zig").sidebar(c, "places", x.selected, .{});
            sb.item("archive", "Archive", .{});
            sb.item("oslo", "Oslo", .{});
            sb.item("alesund", "Ålesund", .{});
            sb.item("as", "Ås", .{});
            if (sb.end()) |key| x.selected = key;
        }
    };
    var x: Screen = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Screen.view), .{ .width = 300, .height = 420 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    for ([_][]const u8{ "alesund", "as", "alesund" }) |want| {
        t.typeText("å");
        try std.testing.expectEqualStrings(want, x.selected.?);
    }
    // After a pause, a name: "Ås" from its two letters.
    t.advance(2);
    t.typeText("Å");
    t.typeText("s");
    try std.testing.expectEqualStrings("as", x.selected.?);
}
