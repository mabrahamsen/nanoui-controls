//! The sidebar's tests of keys that would collide: a row keyed as the
//! sidebar keys its own boxes, and a group and a row keyed the same.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const sidebar = @import("sidebar.zig").sidebar;

/// Rows keyed as the sidebar's own boxes are, and a group keyed as a row.
const Keys = struct {
    selected: ?[]const u8 = "marker",
    open: bool = true,

    fn view(x: *Keys, c: *ui.Context) void {
        const root = ui.div(c).column().w(220).h(400);
        defer root.end();
        var sb = sidebar(c, "nav", x.selected, .{});
        for ([_][]const u8{ "marker", "sidebar-state", "sidebar-typing", "archive" }) |key| sb.item(key, key, .{});
        if (sb.group("archive", "Archive", &x.open)) |g| {
            sb.item("old", "Old", .{});
            g.end();
        }
        if (sb.end()) |key| x.selected = key;
    }
};

/// No two boxes in the frame share an id.
fn expectIdsApart(t: *ui.Tester) !void {
    var seen: std.AutoHashMapUnmanaged(u64, void) = .empty;
    defer seen.deinit(std.testing.allocator);
    for (t.ctx.nodes.items) |n| {
        const got = try seen.getOrPut(std.testing.allocator, n.id);
        try std.testing.expect(!got.found_existing);
    }
}

test "no key a caller gives a row or a group collides with the sidebar's own boxes or with each other" {
    var x: Keys = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Keys.view), .{ .width = 300, .height = 400 });
    defer t.deinit();
    t.settle(1);
    try expectIdsApart(&t);
    // The row "archive" and the group "Archive" each take their own click.
    try t.clickText("Archive");
    t.settle(1);
    try std.testing.expect(!x.open);
    try std.testing.expectEqualStrings("marker", x.selected.?);
    try t.clickText("archive");
    t.settle(1);
    try std.testing.expectEqualStrings("archive", x.selected.?);
    try std.testing.expect(!x.open);
    try expectIdsApart(&t);
}
