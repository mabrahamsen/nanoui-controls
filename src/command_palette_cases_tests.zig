//! The command palette's tests at its edges: an input method composing
//! across a frame with no input, nothing to choose, two items alike, and
//! the lit item leaving the end of the list.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const palette_mod = @import("command_palette.zig");
const commandPalette = palette_mod.commandPalette;
const CommandPalette = palette_mod.CommandPalette;
const Item = palette_mod.Item;
const testing = std.testing;

/// The palette, open, over `items`; what it chose.
const App = struct {
    palette: CommandPalette = .{},
    items: []const Item,
    chosen: ?usize = null,

    fn view(x: *App, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull().p(10);
        defer root.end();
        if (commandPalette(c, &x.palette, x.items, .{})) |i| x.chosen = i;
    }
};

fn open(t: *ui.Tester, x: *App) !void {
    try t.init(testing.allocator, .init(x, App.view), .{ .width = 640, .height = 560 });
    x.palette.show();
    t.settle(1);
}

/// The options a screen reader hears, in order, joined by commas; the
/// lit one in brackets.
fn expectOptions(t: *ui.Tester, want: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var out: std.ArrayList(u8) = .empty;
    for (list.items) |e| if (e.role == .option) {
        if (out.items.len > 0) try out.appendSlice(arena.allocator(), ",");
        if (e.selected) try out.append(arena.allocator(), '[');
        try out.appendSlice(arena.allocator(), e.label);
        if (e.selected) try out.append(arena.allocator(), ']');
    };
    try testing.expectEqualStrings(want, out.items);
}

test "an input method keeps Return, Escape, Up and Down across a frame with no input, and Return chooses once it commits" {
    const items = [_]Item{ .{ .title = "日本語の資料" }, .{ .title = "日本の地図" } };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    t.textOps(&.{.{ .insert = "日本" }});
    try expectOptions(&t, "[日本語の資料],日本の地図");
    // "の", marked, is in both titles: both stay listed while it composes,
    // the nearer match first.
    t.textOps(&.{.{ .set_marked = .{ .text = "の", .sel_start = 3, .sel_len = 0 } }});
    t.frame();
    try testing.expect(x.palette.composition.active);
    try expectOptions(&t, "[日本の地図],日本語の資料");
    for ([_]u21{ ui.Shortcut.enter, ui.Shortcut.escape, ui.Shortcut.up, ui.Shortcut.down }) |key| {
        _ = t.shortcut(.{ .key = key });
        t.frame();
        try testing.expect(x.palette.open and x.chosen == null);
        try testing.expect(x.palette.composition.active);
        try expectOptions(&t, "[日本の地図],日本語の資料");
    }
    // Committed: the keys are the palette's again.
    t.textOps(&.{.{ .unmark = {} }});
    t.frame();
    try testing.expect(!x.palette.composition.active);
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 1), x.chosen);
}

test "with nothing to choose, the arrows, paging and Return choose nothing" {
    const all_off = [_]Item{ .{ .title = "Grid", .disabled = true }, .{ .title = "Form", .disabled = true } };
    for ([_][]const Item{ &.{}, &all_off }) |items| {
        var x: App = .{ .items = items };
        defer x.palette.deinit();
        var t: ui.Tester = undefined;
        try open(&t, &x);
        defer t.deinit();
        try testing.expect(x.palette.active == null);
        _ = t.shortcut(.{ .key = ui.Shortcut.down });
        _ = t.shortcut(.{ .key = ui.Shortcut.up });
        t.key(.page_down);
        t.key(.page_up);
        _ = t.shortcut(.{ .key = ui.Shortcut.enter });
        t.settle(1);
        try testing.expect(x.palette.active == null);
        try testing.expect(x.chosen == null);
    }
}

test "of two items alike, the second lit is the one chosen, by its own index" {
    const items = [_]Item{
        .{ .title = "Reload", .group = "Actions", .detail = "From the server" },
        .{ .title = "Reload", .group = "Actions", .detail = "From the server" },
        .{ .title = "Quit", .group = "Actions" },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    t.frame();
    try expectOptions(&t, "Reload,[Reload],Quit");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 1), x.chosen);
}

test "the lit item leaving the end of the list lights the last that can be chosen, and Return chooses it" {
    var items = [_]Item{
        .{ .title = "Grid" },
        .{ .title = "Form" },
        .{ .title = "Charts" },
        .{ .title = "Delete everything", .disabled = true },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    try expectOptions(&t, "Grid,Form,[Charts],Delete everything");
    // Charts goes, the query as it was; a disabled item is where it was.
    items[2] = items[3];
    x.items = items[0..3];
    t.frame();
    try expectOptions(&t, "Grid,[Form],Delete everything");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 1), x.chosen);
}
