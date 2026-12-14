//! The command palette's tests at its edges: an input method composing
//! across a frame with no input, nothing to choose, two items alike, the
//! lit item leaving the end of the list, items known by their ids, the
//! lit item gone as Return is pressed, text zoomed with a scale, and the
//! lit row kept in view.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const palette_mod = @import("command_palette.zig");
const commandPalette = palette_mod.commandPalette;
const CommandPalette = palette_mod.CommandPalette;
const Item = palette_mod.Item;
const design = @import("design.zig");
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

test "of two items alike known by their ids, the lit one is followed as the list is ordered again, and chosen" {
    var items = [_]Item{
        .{ .title = "Inspect", .detail = "Lamp", .group = "Actions", .id = 1 },
        .{ .title = "Inspect", .detail = "Lamp", .group = "Actions", .id = 2 },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    try expectOptions(&t, "Inspect,[Inspect]");
    std.mem.swap(Item, &items[0], &items[1]);
    t.frame();
    try expectOptions(&t, "[Inspect],Inspect");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 0), x.chosen);
    try testing.expectEqual(@as(?u64, 2), items[x.chosen.?].id);
}

test "without ids, two items alike are told apart by their order" {
    var items = [_]Item{
        .{ .title = "Inspect", .detail = "Lamp", .group = "Actions", .keywords = "first" },
        .{ .title = "Inspect", .detail = "Lamp", .group = "Actions", .keywords = "second" },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    std.mem.swap(Item, &items[0], &items[1]);
    t.frame();
    try expectOptions(&t, "Inspect,[Inspect]");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqualStrings("first", items[x.chosen.?].keywords);
}

test "an item known by its id stays lit as its detail changes and it moves" {
    var items = [_]Item{
        .{ .title = "Lights", .detail = "3 on", .id = 10 },
        .{ .title = "Heating", .detail = "21°", .id = 20 },
        .{ .title = "Locks", .detail = "All locked", .id = 30 },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    try expectOptions(&t, "[Lights],Heating,Locks");
    items[0].detail = "4 on";
    std.mem.swap(Item, &items[0], &items[2]);
    t.frame();
    try expectOptions(&t, "Locks,Heating,[Lights]");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 2), x.chosen);
}

test "the lit item gone, disabled or meaning something else as Return is pressed: Return chooses nothing, and the next chooses what is lit" {
    const Change = enum { gone, disabled, other_id };
    for ([_]Change{ .gone, .disabled, .other_id }) |change| {
        var items = [_]Item{
            .{ .title = "Grid", .id = 1 },
            .{ .title = "Turn on", .detail = "Lamp", .id = 2 },
            .{ .title = "Charts", .id = 3 },
        };
        var x: App = .{ .items = &items };
        defer x.palette.deinit();
        var t: ui.Tester = undefined;
        try open(&t, &x);
        defer t.deinit();
        _ = t.shortcut(.{ .key = ui.Shortcut.down });
        try expectOptions(&t, "Grid,[Turn on],Charts");
        switch (change) {
            .gone => {
                items[1] = items[2];
                x.items = items[0..2];
            },
            .disabled => items[1].disabled = true,
            .other_id => items[1] = .{ .title = "Turn off", .detail = "Lamp", .id = 4 },
        }
        // In the frame Return comes in.
        try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
        try testing.expect(x.chosen == null);
        try testing.expect(x.palette.open);
        try expectOptions(&t, switch (change) {
            .gone => "Grid,[Charts]",
            .disabled => "Grid,Turn on,[Charts]",
            .other_id => "Grid,[Turn off],Charts",
        });
        try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
        try testing.expectEqual(@as(?usize, if (change == .gone or change == .other_id) 1 else 2), x.chosen);
    }
}

/// The palette over 40 items, in an app zoomed by `zoom` that passes
/// `scale`.
const Zoomed = struct {
    palette: CommandPalette = .{},
    items: [40]Item = undefined,
    names: [40][12]u8 = undefined,
    zoom: f32,
    scale: f32,

    fn view(x: *Zoomed, c: *ui.Context) void {
        c.setZoom(x.zoom);
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        _ = commandPalette(c, &x.palette, &x.items, .{ .scale = x.scale, .placeholder = "Go to" });
    }
};

/// What a text node `text` asks for, and where it is drawn.
fn textAt(t: *ui.Tester, text: []const u8) ?struct { size: f32, rect: ui.Rect } {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |x| if (std.mem.eql(u8, x.str, text)) return .{ .size = x.style.size, .rect = t.findText(text).? },
        else => {},
    };
    return null;
}

test "the text grows with zoom, once, and its size isn't scaled; the lit row stays in view" {
    const Case = struct { zoom: f32, scale: f32 };
    const cases = [_]Case{ .{ .zoom = 1, .scale = 1 }, .{ .zoom = 1.5, .scale = 1 }, .{ .zoom = 1, .scale = 1.5 }, .{ .zoom = 1.5, .scale = 1.5 } };
    var heights: [cases.len]f32 = undefined;
    for (cases, &heights) |case, *height| {
        var x: Zoomed = .{ .zoom = case.zoom, .scale = case.scale };
        for (&x.items, &x.names, 0..) |*item, *name, i| item.* = .{ .title = std.fmt.bufPrint(name, "Item {d}", .{i}) catch unreachable, .group = "Items", .detail = "Detail" };
        defer x.palette.deinit();
        var t: ui.Tester = undefined;
        try t.init(testing.allocator, .init(&x, Zoomed.view), .{ .width = 900, .height = 900 });
        defer t.deinit();
        x.palette.show();
        t.settle(1);
        const title = textAt(&t, "Item 0").?;
        try testing.expectEqual(design.text(.md), title.size);
        try testing.expectEqual(design.text(.md) - 2.5, textAt(&t, "Items").?.size);
        try testing.expectEqual(design.text(.md) - 1.5, textAt(&t, "Detail").?.size);
        try testing.expectEqual(design.text(.md) - 2.5, textAt(&t, "to choose").?.size);
        height.* = title.rect.h;
        // Paged to the end of the list, the lit row is inside the list.
        for (0..8) |_| _ = t.shortcut(.{ .key = ui.Shortcut.down });
        _ = t.key(.page_down);
        _ = t.key(.page_down);
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        var box: ?ui.Rect = null;
        var lit: ?ui.Rect = null;
        for (list.items) |e| {
            if (e.role == .listbox) box = e.rect;
            if (e.role == .option and e.selected) lit = e.rect;
        }
        try testing.expect(lit.?.y >= box.?.y and lit.?.y + lit.?.h <= box.?.y + box.?.h + 0.5);
    }
    // Zoomed by 1.5, the text is half as tall again; the scale doesn't add to it.
    try testing.expectApproxEqAbs(heights[0] * 1.5, heights[1], 1.5);
    try testing.expectApproxEqAbs(heights[0], heights[2], 0.5);
    try testing.expectApproxEqAbs(heights[1], heights[3], 0.5);
}

test "the lit item, followed by its id as the list is ordered again, is scrolled into view and chosen by Return" {
    try checkActiveCommand(false);
}

test "on opening, the first item that can be chosen is lit and scrolled into view, however far down" {
    try checkActiveCommand(true);
}

fn checkActiveCommand(disabled_prefix: bool) !void {
    var names: [16][16]u8 = undefined;
    var items: [16]Item = undefined;
    for (&items, &names, 0..) |*it, *name, i| it.* = .{ .title = try std.fmt.bufPrint(name, "Item {d}", .{i}), .id = i, .disabled = disabled_prefix and i < 12 };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    if (!disabled_prefix) std.mem.swap(Item, &items[0], &items[15]);
    t.settle(1);
    const want = if (disabled_prefix) "Item 12" else "Item 0";
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var box: ?ui.Rect = null;
    var selected = false;
    for (list.items) |e| {
        if (e.role == .listbox) box = e.rect;
        if (e.role == .option and e.selected and std.mem.eql(u8, e.label, want)) selected = true;
    }
    const r = t.findText(want) orelse return error.MissingTitle;
    const view = box orelse return error.MissingList;
    try testing.expect(r.y >= view.y and r.y + r.h <= view.y + view.h + 0.5);
    try testing.expect(selected);
    t.key(.enter);
    try testing.expectEqualStrings(want, items[x.chosen orelse return error.NoChoice].title);
}

test "the wheel scrolls the list away from the lit row, which it isn't scrolled back to" {
    var names: [16][16]u8 = undefined;
    var items: [16]Item = undefined;
    for (&items, &names, 0..) |*it, *name, i| it.* = .{ .title = try std.fmt.bufPrint(name, "Item {d}", .{i}), .id = i };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try open(&t, &x);
    defer t.deinit();
    // The pointer lights the second row, and stays where it is as the
    // wheel scrolls the list under it.
    const first = t.findText("Item 0").?;
    const second = t.findText("Item 1").?;
    const px = second.x + 4;
    const py = second.y + second.h / 2;
    t.move(px, py);
    t.settle(1);
    t.scroll(px, py, -200);
    t.settle(1);
    // A key in the query builds the frame again.
    t.key(.left);
    t.settle(1);
    // Above the list's first row, out of view.
    const lit = t.findText("Item 1").?;
    try testing.expect(lit.y + lit.h < first.y);
    t.key(.enter);
    try testing.expectEqualStrings("Item 1", items[x.chosen orelse return error.NoChoice].title);
}
