//! Actions in grid cells through changes of row and column, and the
//! selection when the caller reorders the rows in the frame of a sort.
const std = @import("std");
const ui = @import("nanoui").ui;
const grid_mod = @import("grid.zig");
const button = @import("buttons.zig").button;

const Actions = struct {
    names: [2][]const u8 = .{ "A", "B" },
    count: usize = 2,
    max_rows: ?usize = null,
    selected: ?usize = 0,
    selects: bool = true,
    hide: bool = false,
    skip: bool = false,
    second: bool = false,
    clicked: ?[]const u8 = null,
    row_clicks: usize = 0,
    row_menus: usize = 0,
    button_menus: usize = 0,

    fn view(x: *Actions, c: *ui.Context) void {
        const columns = [_]grid_mod.Column{ .{ .title = "Action" }, .{ .title = "Other" } };
        var g = grid_mod.grid(c, &columns, .{
            .count = x.count,
            .max_rows = x.max_rows,
            .keys = x.names[0..x.count],
            .selected = if (x.selects) &x.selected else null,
            .hidden = &.{ x.hide, false },
        });
        while (g.next()) |row| {
            if (row.clicked) x.row_clicks += 1;
            if (row.secondary_clicked) x.row_menus += 1;
            const name = x.names[row.index];
            if (!x.skip) g.cell();
            if (!x.skip or g.cellAt(0)) {
                const it = button(c, name, .{});
                if (it.clicked) x.clicked = name;
                if (it.secondary_clicked) x.button_menus += 1;
            }
            g.cell();
            if (x.second) {
                if (button(c, "Other action", .{}).clicked) x.clicked = "Other action";
            } else ui.text(c, "Details", .{});
        }
        g.end();
    }

    fn start(x: *Actions, t: *ui.Tester) !void {
        try t.init(std.testing.allocator, .init(x, view), .{ .width = 400, .height = 300 });
        t.settle(2);
    }
};

test "a button follows its row's key through a swap, and a release over the replacement does nothing" {
    for ([_]?usize{ null, 2 }) |limit| {
        var x: Actions = .{ .max_rows = limit };
        var t: ui.Tester = undefined;
        try x.start(&t);
        defer t.deinit();
        const a = t.findText("A").?;
        t.down(a.x + 2, a.y + 4);
        const focus = t.ctx.focusedId();
        x.names = .{ "B", "A" };
        t.frame();
        t.up();
        try std.testing.expectEqual(@as(?usize, 1), x.selected);
        try std.testing.expect(x.clicked == null);
        try std.testing.expectEqual(@as(usize, 0), x.row_clicks);
        try std.testing.expectEqual(focus, t.ctx.focusedId());
        t.key(.enter);
        try std.testing.expectEqualStrings("A", x.clicked.?);
    }
}

test "a row or its button removed during a press leaves the replacement alone" {
    for ([_][]const u8{ "A", "Details" }) |name| {
        var x: Actions = .{};
        var t: ui.Tester = undefined;
        try x.start(&t);
        defer t.deinit();
        const r = t.findText(name).?;
        t.down(r.x + 2, r.y + 4);
        x.names[0] = "B";
        x.count = 1;
        t.frame();
        t.up();
        t.key(.enter);
        try std.testing.expect(x.clicked == null);
        try std.testing.expectEqual(@as(usize, 0), x.row_clicks);
        try std.testing.expect(x.selected == null);
    }
}

test "a hidden cell's button takes neither Tab nor Enter, even when just hidden at the keyboard" {
    var x: Actions = .{ .selects = false, .hide = true };
    var t: ui.Tester = undefined;
    try x.start(&t);
    defer t.deinit();
    t.key(.tab);
    t.key(.enter);
    try std.testing.expect(x.clicked == null);
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
    x.hide = false;
    t.settle(1);
    t.key(.tab);
    const id = t.ctx.focusedId();
    try std.testing.expect(id != 0);
    x.hide = true;
    t.key(.enter);
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
    t.ctx.input.a11y_press = id;
    t.frame();
    try std.testing.expect(x.clicked == null);
}

test "skipping a column leaves the next button on its own keys" {
    var x: Actions = .{ .selects = false, .skip = true, .second = true };
    var t: ui.Tester = undefined;
    try x.start(&t);
    defer t.deinit();
    t.key(.tab);
    t.key(.tab);
    x.hide = true;
    t.key(.enter);
    try std.testing.expectEqualStrings("Other action", x.clicked orelse "");
}

test "a secondary click belongs to the button or the row once, with selection only on the row" {
    var x: Actions = .{ .selected = 1 };
    var t: ui.Tester = undefined;
    try x.start(&t);
    defer t.deinit();
    const a = t.findText("A").?;
    t.secondaryClick(a.x + 2, a.y + 4);
    try std.testing.expectEqual(@as(usize, 1), x.button_menus);
    try std.testing.expectEqual(@as(usize, 0), x.row_menus);
    try std.testing.expectEqual(@as(?usize, 1), x.selected);
    const d = t.findText("Details").?;
    t.secondaryClick(d.x + 2, d.y + 4);
    try std.testing.expectEqual(@as(usize, 1), x.button_menus);
    try std.testing.expectEqual(@as(usize, 1), x.row_menus);
    try std.testing.expectEqual(@as(?usize, 0), x.selected);
}

test "a secondary click on a pill with a tooltip or a disabled button is the row's" {
    const T = struct {
        selected: ?usize = null,
        menu: ?usize = null,
        fn view(x: *@This(), c: *ui.Context) void {
            var g = grid_mod.grid(c, &.{ .{ .title = "Status" }, .{ .title = "Action" } }, .{ .count = 2, .selected = &x.selected });
            while (g.next()) |row| {
                if (row.secondary_clicked) x.menu = row.index;
                g.cell();
                @import("pill.zig").pill(c, c.print("Pill {d}", .{row.index}), .{ .tooltip = "Runs every hour" });
                g.cell();
                _ = button(c, c.print("Stop {d}", .{row.index}), .{ .disabled = true, .tooltip = "Not running" });
            }
            g.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(2);
    for ([_][]const u8{ "Pill 1", "Stop 0" }, [_]usize{ 1, 0 }) |text, i| {
        x.menu = null;
        const r = t.findText(text).?;
        t.secondaryClick(r.x + 2, r.y + 4);
        try std.testing.expectEqual(@as(?usize, i), x.menu);
        try std.testing.expectEqual(@as(?usize, i), x.selected);
    }
}

const Sorted = struct {
    names: [3][]const u8 = .{ "A", "B", "C" },
    sort: grid_mod.Sort = .{},
    selected: ?usize = 0,
    key: ?[]const u8 = "A",
    by_key: bool = false,
    multi: bool = false,
    marked: [3]bool = .{ true, true, false },
    saw_a: bool = false,
    choices: usize = 0,

    fn view(x: *Sorted, c: *ui.Context) void {
        const columns = [_]grid_mod.Column{.{ .title = "Name", .sortable = true }};
        var g = grid_mod.grid(c, &columns, .{
            .count = x.names.len,
            .sort = &x.sort,
            .keys = &x.names,
            .selected = if (!x.by_key) &x.selected else null,
            .selected_key = if (x.by_key) &x.key else null,
            .selection = if (x.multi) &x.marked else null,
        });
        if (g.sorted) std.mem.reverse([]const u8, &x.names);
        while (g.next()) |row| {
            g.cell();
            const name = x.names[row.index];
            if (g.sorted and std.mem.eql(u8, name, "A")) x.saw_a = row.selected;
            ui.text(c, name, .{});
        }
        g.end();
        if (g.chosen) |key| {
            x.choices += 1;
            x.key = key;
        }
    }
};

test "sorting rows and keys in place before next follows the selection, marks and Shift anchor in that frame" {
    for ([_]bool{ false, true }) |by_key| {
        for ([_]bool{ false, true }) |multi| {
            var x: Sorted = .{ .by_key = by_key, .multi = multi };
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, Sorted.view), .{ .width = 400, .height = 300 });
            defer t.deinit();
            t.settle(1);
            try t.clickText("Name");
            try std.testing.expect(x.saw_a);
            try std.testing.expectEqual(@as(usize, 0), x.choices);
            if (!by_key) try std.testing.expectEqual(@as(?usize, 2), x.selected);
            if (multi) {
                try std.testing.expectEqual([3]bool{ false, true, true }, x.marked);
                t.setMods(.{ .shift = true });
                try t.clickText("C");
                t.setMods(.{});
                try std.testing.expectEqual([3]bool{ true, true, true }, x.marked);
            }
        }
    }
}

test "a press cancelled by a row move stays cancelled if the row returns before release" {
    for ([_]bool{ false, true }) |returns| {
        var x: Actions = .{};
        var t: ui.Tester = undefined;
        try x.start(&t);
        defer t.deinit();
        const a = t.findText("A").?;
        t.down(a.x + 2, a.y + 4);
        x.names = .{ "B", "A" };
        if (returns) {
            t.frame();
            x.names = .{ "A", "B" };
            t.frame();
        }
        t.up();
        try std.testing.expect(x.clicked == null);
    }
}
