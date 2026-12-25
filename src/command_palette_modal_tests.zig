//! Opening and closing the palette over other controls in the same view.
const std = @import("std");
const ui = @import("nanoui").ui;
const palette = @import("command_palette.zig");
const inputBox = @import("input_box.zig").inputBox;
const button = @import("buttons.zig").button;
const testing = std.testing;

const items = [_]palette.Item{ .{ .title = "New" }, .{ .title = "Save" } };

test "Return that submits a field opens the palette without choosing, then letters and Return choose" {
    const T = struct {
        p: palette.CommandPalette = .{},
        buf: ui.TextBuffer = .{},
        submitted: usize = 0,
        chosen: ?usize = null,
        fn view(x: *@This(), c: *ui.Context) void {
            if (inputBox(c, &x.buf, .{}).field.submitted) {
                x.submitted += 1;
                x.p.show();
            }
            if (palette.commandPalette(c, &x.p, &items, .{})) |i| x.chosen = i;
        }
    };
    var x: T = .{};
    defer x.p.deinit();
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    try testing.expectEqual(@as(usize, 1), x.submitted);
    try testing.expect(x.p.open and x.chosen == null);
    try testing.expectEqual(x.p.query.last_id, t.ctx.focusedId());
    t.ctx.input.chars = "sa";
    t.key(.enter);
    try testing.expectEqual(@as(?usize, 1), x.chosen);
    try testing.expectEqual(@as(usize, 1), x.submitted);
}

test "a palette before its opener gives the keyboard back to a button or field still there" {
    const Kind = enum { button, field, removed };
    const T = struct {
        kind: Kind,
        p: palette.CommandPalette = .{},
        buf: ui.TextBuffer = .{},
        id: u64 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            _ = palette.commandPalette(c, &x.p, &items, .{});
            if (x.kind == .removed and x.id != 0 and x.p.open) return;
            if (x.kind == .field) {
                _ = inputBox(c, &x.buf, .{});
                x.id = x.buf.last_id;
            } else x.id = button(c, "Behind", .{}).id;
        }
    };
    for ([_]bool{ false, true }) |reduced| for ([_]Kind{ .button, .field, .removed }) |kind| {
        var x: T = .{ .kind = kind };
        defer x.p.deinit();
        defer x.buf.deinit();
        var t: ui.Tester = undefined;
        try t.init(testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
        defer t.deinit();
        t.ctx.reduced_motion = reduced;
        t.settle(1);
        t.key(.tab);
        const before = t.ctx.focusedId();
        try testing.expect(before != 0 and before == x.id);
        if (kind == .field) t.typeText("a");
        x.p.show();
        t.settle(1);
        try testing.expectEqual(before, x.id);
        try testing.expectEqual(x.p.query.last_id, t.ctx.focusedId());
        t.key(.escape);
        t.settle(1);
        try testing.expectEqual(if (kind == .removed) @as(u64, 0) else before, t.ctx.focusedId());
        if (kind == .field) {
            t.typeText("b");
            try testing.expectEqualStrings("ab", x.buf.text());
        }
    };
}

test "a modal palette hides the background and only its enabled rows can be pressed in either order" {
    const T = struct {
        p: palette.CommandPalette = .{},
        first: bool,
        behind: u64 = 0,
        clicks: usize = 0,
        chosen: ?usize = null,

        fn view(x: *@This(), c: *ui.Context) void {
            const modal = x.p.modal(c);
            defer modal.end();
            ui.text(c, "Outside", .{});
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            if (x.first) x.draw(c);
            const it = button(c, "Behind", .{});
            x.behind = it.id;
            if (it.clicked) x.clicks += 1;
            if (!x.first) x.draw(c);
        }
        fn draw(x: *@This(), c: *ui.Context) void {
            if (palette.commandPalette(c, &x.p, &.{ .{ .title = "No", .disabled = true }, .{ .title = "Yes" } }, .{ .label = "Query" })) |i| x.chosen = i;
        }
    };
    for ([_]bool{ false, true }) |first| {
        var x: T = .{ .first = first };
        defer x.p.deinit();
        var t: ui.Tester = undefined;
        try t.init(testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
        defer t.deinit();
        t.settle(1);
        t.key(.tab);
        const behind = x.behind;
        try testing.expectEqual(behind, t.ctx.focusedId());
        x.p.show();
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        var no: ?u64 = null;
        var yes: ?u64 = null;
        var query: ?u64 = null;
        for (list.items) |e| {
            try testing.expect(!std.mem.eql(u8, e.label, "Behind"));
            try testing.expect(!std.mem.eql(u8, e.label, "Outside"));
            if (std.mem.eql(u8, e.label, "No")) no = e.id;
            if (std.mem.eql(u8, e.label, "Yes")) yes = e.id;
            if (std.mem.eql(u8, e.label, "Query")) query = e.id;
        }
        try testing.expect(query != null and yes != null and no != null);
        for ([_]u64{ behind, no.? }) |id| {
            t.ctx.a11yPress(id);
            t.frame();
            try testing.expect(x.p.open and x.chosen == null and x.clicks == 0);
            try testing.expectEqual(query.?, t.ctx.focusedId());
        }
        t.ctx.a11yPress(yes.?);
        t.frame();
        try testing.expectEqual(@as(?usize, 1), x.chosen);
        try testing.expect(!x.p.open);
        try testing.expectEqual(behind, t.ctx.focusedId());
        list.clearRetainingCapacity();
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        var restored = false;
        for (list.items) |e| {
            if (e.id == behind) restored = true;
            try testing.expect(e.id != query.? and e.id != yes.?);
        }
        try testing.expect(restored);
        t.ctx.a11yPress(behind);
        t.frame();
        try testing.expectEqual(@as(usize, 1), x.clicks);
    }
}
