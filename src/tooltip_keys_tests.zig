//! The tooltips' tests at the keyboard: what shows as Tab and the arrows
//! come to it, what puts it away, and whose comes first.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const tips = @import("tooltip.zig");
const buttons = @import("buttons.zig");
const custom = @import("custom.zig");
const editable = @import("editable_text.zig");
const focus = @import("focus.zig");
const sidebar_mod = @import("sidebar.zig");
const swatches_mod = @import("swatches.zig");
const expect = std.testing.expect;

fn start(t: *ui.Tester, x: anytype, w: f32) !void {
    try t.init(std.testing.allocator, .init(x, @TypeOf(x.*).view), .{ .width = w, .height = 260 });
    t.settle(1);
}

/// Two icon buttons, a row of the app's own with a hint, and a text
/// edited in place, down the page.
const Page = struct {
    deleted: usize = 0,
    escapes: usize = 0,
    described: bool = true,
    explain: bool = false,
    row_hint: []const u8 = "Opens the run",
    name: ui.TextBuffer = .{},

    fn view(x: *Page, c: *ui.Context) void {
        const col = ui.div(c).column().px(40).py(60).gap(20).wFull();
        defer col.end();
        const del = buttons.iconButton(c, "trash", .{ .tooltip = "Delete" });
        if (del.clicked) x.deleted += 1;
        if (x.explain) tips.hint(c, del, "Moves it to the Trash", .{});
        _ = buttons.iconButton(c, "arrow.clockwise", .{ .tooltip = "Refresh" });
        const row = ui.div(c).w(120).h(28);
        const it = custom.button(c, row.index, .{});
        if (x.described) ui.access.describe(c, row.index, .{ .role = .button, .label = "Run 12" });
        ui.text(c, "Run 12", .{});
        row.end();
        tips.hint(c, it, x.row_hint, .{});
        _ = editable.editableText(c, "Nightly", &x.name, .{});
        if (c.input.key == .escape) x.escapes += 1;
    }
};

test "a tooltip shows half a second after Tab comes to a button or a hinted row, goes as Tab goes on, and adds no stop" {
    var x: Page = .{};
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x, 400);
    defer t.deinit();
    t.key(.tab);
    try expect(!t.hasText("Delete"));
    // It asks for the frame it shows in, not every frame until then.
    try expect(t.ctx.frame_in != null and t.ctx.frame_in.? > 0.4);
    t.advance(0.6);
    try expect(t.hasText("Delete"));
    t.key(.tab);
    t.settle(1);
    try expect(!t.hasText("Delete") and !t.hasText("Refresh"));
    t.advance(0.6);
    try expect(t.hasText("Refresh"));
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Opens the run"));
    // The next stop is the text, whose "Rename" is the pointer's alone.
    t.key(.tab);
    t.advance(0.6);
    try expect(!t.hasText("Opens the run") and !t.hasText("Rename"));
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Delete"));
}

test "Escape puts the keyboard's tooltip away and reaches the dialog, and it comes back with the keyboard" {
    var x: Page = .{};
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x, 400);
    defer t.deinit();
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Delete"));
    t.key(.escape);
    try expect(x.escapes >= 1);
    t.settle(1);
    t.advance(1);
    try expect(!t.hasText("Delete"));
    t.key(.tab);
    t.advance(0.6);
    for (0..3) |_| t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Delete"));
}

test "a press from the keys puts the tooltip away, and acts" {
    var x: Page = .{};
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x, 400);
    defer t.deinit();
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Delete"));
    t.key(.enter);
    t.settle(1);
    t.advance(1);
    try std.testing.expectEqual(@as(usize, 1), x.deleted);
    try expect(!t.hasText("Delete"));
}

test "a click shows no tooltip for the keyboard it brings, and with .keyboard, moving the pointer puts one away" {
    defer focus.setRingShows(.focused);
    for ([_]focus.RingShows{ .focused, .keyboard }) |shows| {
        focus.setRingShows(shows);
        var x: Page = .{};
        defer x.name.deinit();
        var t: ui.Tester = undefined;
        try start(&t, &x, 400);
        defer t.deinit();
        t.click(50, 70);
        t.moveTo(390, 250);
        t.settle(1);
        t.advance(1);
        try std.testing.expectEqual(@as(usize, 1), x.deleted);
        try expect(!t.hasText("Delete"));
        if (shows == .focused) continue;
        t.key(.tab);
        t.advance(0.6);
        try expect(t.hasText("Delete"));
        t.moveTo(380, 250);
        t.settle(1);
        try expect(!t.hasText("Delete"));
    }
}

test "the pointer's tooltip comes before the keyboard's, whichever is built first" {
    // The pointer on the first of the two with the keyboard on the second,
    // and the other way round.
    for ([_]struct { y: f32, tabs: usize, pointed: []const u8, keyed: []const u8 }{
        .{ .y = 70, .tabs = 2, .pointed = "Delete", .keyed = "Refresh" },
        .{ .y = 118, .tabs = 1, .pointed = "Refresh", .keyed = "Delete" },
    }) |k| {
        var x: Page = .{};
        defer x.name.deinit();
        var t: ui.Tester = undefined;
        try start(&t, &x, 400);
        defer t.deinit();
        for (0..k.tabs) |_| t.key(.tab);
        t.advance(0.6);
        try expect(t.hasText(k.keyed));
        t.moveTo(50, k.y);
        t.frame();
        t.advance(0.6);
        try expect(t.hasText(k.pointed) and !t.hasText(k.keyed));
        t.moveTo(390, 250);
        t.settle(1);
        try expect(t.hasText(k.keyed) and !t.hasText(k.pointed));
    }
}

test "a hint on a button with a tooltip of its own shows in its place at the keyboard, as under the pointer" {
    var x: Page = .{ .explain = true };
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x, 400);
    defer t.deinit();
    t.key(.tab);
    // In each frame it is shown, not only the first.
    for (0..3) |_| {
        t.advance(0.6);
        try expect(t.hasText("Moves it to the Trash") and !t.hasText("Delete"));
    }
}

test "a row of the app's own is heard with its name and its hint apart, once, and not at all undescribed" {
    for ([_]bool{ true, false }) |described| {
        var x: Page = .{ .described = described };
        defer x.name.deinit();
        var t: ui.Tester = undefined;
        try start(&t, &x, 400);
        defer t.deinit();
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        var heard: usize = 0;
        for (list.items) |e| if (std.mem.eql(u8, e.hint, "Opens the run")) {
            try std.testing.expectEqualStrings("Run 12", e.label);
            heard += 1;
        };
        try std.testing.expectEqual(@as(usize, if (described) 1 else 0), heard);
    }
}

test "a long hint at the keyboard wraps inside a narrow window" {
    var x: Page = .{ .row_hint = "Opens the run, with the files it copied, the ones it left out and why, and what it said on the way" };
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x, 200);
    defer t.deinit();
    for (0..3) |_| t.key(.tab);
    t.advance(0.6);
    const r = t.findText(x.row_hint).?;
    try expect(r.x >= 6 and r.x + r.w <= 200 - 6);
    try expect(r.y >= 6 and r.y + r.h <= 260 - 6);
    try expect(r.h > 2 * t.ctx.text.lineHeight(.{ .size = 11.5 }));
}

test "the swatch at the keys says its name, and the next as the keys move" {
    const T = struct {
        chosen: ?usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).p(60);
            defer box.end();
            _ = swatches_mod.swatches(c, &.{ .{ .color = .hex(0xef4444), .label = "Red" }, .{ .color = .hex(0x3b82f6), .label = "Blue" } }, &x.chosen, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try start(&t, &x, 300);
    defer t.deinit();
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Red"));
    t.key(.right);
    t.settle(1);
    try expect(!t.hasText("Red"));
    t.advance(0.6);
    try expect(t.hasText("Blue") and !t.hasText("Red"));
}

test "in a sidebar narrowed to its icons, the row or heading at the keys says its name; in a wide one, whose names show, no tooltip does" {
    const T = struct {
        selected: ?[]const u8 = "inbox",
        icons_only: bool = true,
        open: bool = true,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(if (x.icons_only) 48 else 220).h(240);
            defer root.end();
            var sb = sidebar_mod.sidebar(c, "narrow", x.selected, .{ .icons_only = x.icons_only });
            sb.item("inbox", "Inbox", .{ .icon = "doc.text" });
            sb.item("sent", "Sent", .{ .icon = "arrow.up" });
            if (sb.group("folders", "Folders", &x.open)) |g| {
                sb.item("work", "Work", .{ .icon = "folder" });
                g.end();
            }
            if (sb.end()) |key| x.selected = key;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try start(&t, &x, 300);
    defer t.deinit();
    t.key(.tab);
    t.advance(0.6);
    try expect(t.hasText("Inbox"));
    t.key(.down);
    t.advance(0.6);
    t.advance(0.6);
    try expect(t.hasText("Sent") and !t.hasText("Inbox"));
    t.key(.down);
    t.advance(0.6);
    t.advance(0.6);
    try expect(t.hasText("Folders") and !t.hasText("Sent"));
    x.icons_only = false;
    t.settle(1);
    t.advance(0.6);
    for (t.ctx.nodes.items) |n| try expect(n.style.layer != @import("design.zig").layer.tooltip);
}
