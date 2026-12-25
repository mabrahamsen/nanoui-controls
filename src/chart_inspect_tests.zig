//! Inspecting live histories and sharing the chosen reading.
const std = @import("std");
const ui = @import("nanoui").ui;
const expect = std.testing.expect;
const equal = std.testing.expectEqual;
const line = @import("line.zig").line;
const bars = @import("bars.zig").bars;
const trend = @import("trend.zig").trend;
const red = @import("chart_tests.zig").red;
const blue = @import("chart_tests.zig").blue;

const History = struct {
    values: [5]f32 = .{ 0, 1, 2, 3, 4 },
    keys: [5]i64 = .{ 0, 1, 2, 3, 4 },
    capacity: usize = 5,
    head: usize = 0,
    chosen: ?i64 = null,
    slot: ?usize = null,
    reading: ?f32 = null,
    escapes: usize = 0,

    fn view(x: *History, c: *ui.Context) void {
        var l = line(c, &.{.{ .values = &x.values, .head = x.head }}, .{ .capacity = x.capacity, .interactive = true, .keys = &x.keys, .chosen = &x.chosen });
        x.slot = l.current_slot;
        x.reading = if (x.slot) |i| l.reading(0, i) else null;
        l.end();
        if (c.input.key == .escape) x.escapes += 1;
    }
};

test "a point follows its key through a full, short or ring history until it rolls off" {
    for (0..3) |kind| {
        var x: History = .{ .capacity = if (kind == 1) 8 else 5 };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, History.view), .{ .width = 300, .height = 100 });
        defer t.deinit();
        t.key(.tab);
        t.key(.end);
        t.key(.left);
        t.key(.left);
        try equal(2, x.chosen.?);
        try equal(x.capacity - 3, x.slot.?);
        x.keys = .{ 1, 2, 3, 4, 5 };
        if (kind == 2) {
            x.values[0] = 5;
            x.head = 1;
        } else x.values = .{ 1, 2, 3, 4, 5 };
        t.frame();
        try equal(x.capacity - 4, x.slot.?);
        try equal(2, x.reading.?);
        x.keys = .{ 3, 4, 5, 6, 7 };
        t.settle(1);
        try expect(x.chosen == null and x.slot == null);
    }
}

test "from no point, Left lands on the newest reading, as Right and End do, and so after Escape" {
    for (0..3) |i| {
        var x: History = .{};
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, History.view), .{ .width = 300, .height = 100 });
        defer t.deinit();
        t.key(.tab);
        try expect(x.chosen == null);
        for (0..2) |_| {
            if (i == 0) t.key(.left) else if (i == 1) t.key(.right) else t.key(.end);
            try equal(4, x.chosen.?);
            t.key(.left);
            try equal(3, x.chosen.?);
            t.key(.escape);
            try expect(x.chosen == null);
        }
    }
}

test "Escape releases a point once and the next Escape reaches the dialog" {
    var x: History = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, History.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.key(.tab);
    t.key(.home);
    try equal(0, x.chosen.?);
    t.key(.escape);
    t.settle(1);
    try expect(x.chosen == null and x.slot == null);
    try equal(0, x.escapes);
    t.key(.escape);
    try equal(1, x.escapes);
    t.key(.end);
    try expect(t.shortcut(.{ .key = ui.Shortcut.escape }));
    try expect(!t.shortcut(.{ .key = ui.Shortcut.escape }));
}

const Pair = struct {
    chosen: ?i64 = null,
    keys: []const i64 = &.{ 20, 30, 40 },
    first: ?usize = null,
    second: ?usize = null,
    id: u64 = 0,
    border: ?ui.Color = null,

    fn view(x: *Pair, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).gap(10);
        defer root.end();
        var b = bars(c, .{ .count = 5, .height = .{ .px = 50 }, .interactive = true, .keys = &.{ 10, 20, 30, 40 }, .chosen = &x.chosen, .label = "A", .value_text = "Total A" });
        _ = b.plot.border(red).rounded(4).clip();
        x.first = b.current_slot;
        while (b.next()) |s| s.bar(&.{.{ .value = 0.5, .color = blue }});
        b.tooltip("Reading A");
        b.end();
        x.border = c.node(b.plot.index).style.border;
        var l = line(c, &.{.{ .values = &.{ 1, 2, 3 } }}, .{ .capacity = 3, .interactive = true, .keys = x.keys, .chosen = &x.chosen, .label = "B", .value_text = "Total B" });
        x.id = c.node(l.plot.index).id;
        x.second = l.current_slot;
        l.tooltip("Reading B");
        l.end();
    }
};

test "a shared reading marks matching slots, and only the focused chart says it" {
    var x: Pair = .{ .chosen = 20 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Pair.view), .{ .width = 330, .height = 180 });
    defer t.deinit();
    t.settle(1);
    try equal(2, x.first.?);
    try equal(0, x.second.?);
    try equal(red, x.border.?);
    t.ctx.focus_ring = .{ .color = blue, .width = 2 };
    t.key(.tab);
    t.key(.right);
    try equal(blue, x.border.?);
    try equal(30, x.chosen.?);
    try equal(3, x.first.?);
    try equal(1, x.second.?);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("Reading A", list.items[0].value);
    try std.testing.expectEqualStrings("Total B", list.items[1].value);
    try expect(t.hasText("Reading A") and !t.hasText("Reading B"));
    x.keys = &.{ 20, 40 };
    t.frame();
    try expect(x.second == null);
    try equal(30, x.chosen.?);
    t.key(.home);
    try equal(1, x.first.?);
    try equal(10, x.chosen.?);
    try expect(x.second == null);
}

test "the pointer lets go on leaving, unless the keyboard chose the point since" {
    var x: Pair = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Pair.view), .{ .width = 330, .height = 180 });
    defer t.deinit();
    t.settle(1);
    t.moveTo(20, 20);
    try expect(x.chosen == null);
    t.moveTo(150, 20);
    try equal(20, x.chosen.?);
    t.moveTo(310, 20);
    try expect(x.chosen == null);
    t.click(150, 20);
    t.key(.right);
    t.moveTo(310, 20);
    try equal(30, x.chosen.?);
    t.key(.tab);
    t.moveTo(150, 20);
    try equal(20, x.chosen.?);
    // B chooses the same key with Home while A still has the pointer.
    t.key(.home);
    t.moveTo(310, 20);
    try equal(20, x.chosen.?);
    try equal(0, x.second.?);
    t.ctx.a11yStep(x.id, 1);
    t.settle(1);
    try equal(30, x.chosen.?);
    try equal(3, x.first.?);
    try equal(1, x.second.?);
}

test "Shift and an arrow step ten keys in a trend, held at either end" {
    const T = struct {
        chosen: ?i64 = null,
        fn view(x: *@This(), c: *ui.Context) void {
            const keys = [_]i64{ -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 };
            const values: [15]f32 = @splat(1);
            _ = trend(c, &values, .{ .capacity = 16, .interactive = true, .keys = &keys, .chosen = &x.chosen });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.key(.tab);
    t.key(.home);
    t.setMods(.{ .shift = true });
    try expect(t.shortcut(.{ .key = ui.Shortcut.right, .shift = true }));
    try equal(9, x.chosen.?);
    t.key(.right);
    try equal(11, x.chosen.?);
    t.key(.left);
    try equal(1, x.chosen.?);
    t.key(.left);
    try equal(-1, x.chosen.?);
}

test "a point a screen reader chose is let go once the keyboard, a click or a step goes elsewhere" {
    const T = struct {
        ids: [2]u64 = .{ 0, 0 },
        slots: [2]?usize = .{ null, null },
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(300).gap(10);
            defer root.end();
            for (&x.ids, &x.slots) |*id, *slot| {
                var l = line(c, &.{.{ .values = &.{ 1, 2, 3 } }}, .{ .capacity = 3, .interactive = true });
                id.* = c.node(l.plot.index).id;
                slot.* = l.current_slot;
                l.tooltip("Reading");
                l.end();
            }
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 330, .height = 400 });
    defer t.deinit();
    t.settle(1);
    // It stays while the person does.
    t.ctx.a11yStep(x.ids[0], 1);
    t.settle(3);
    try equal(0, x.slots[0].?);
    try expect(t.hasText("Reading"));
    // A click elsewhere.
    t.click(320, 390);
    t.settle(1);
    try expect(x.slots[0] == null and !t.hasText("Reading"));
    // The keyboard on the next chart, which marks its own.
    t.ctx.a11yStep(x.ids[0], 1);
    t.settle(1);
    try expect(x.slots[0] != null);
    t.ctx.focusId(x.ids[1]);
    t.settle(1);
    try expect(x.slots[0] == null and x.slots[1] != null);
    // The keyboard comes to the first, and goes back where it was.
    t.ctx.focusId(x.ids[1]);
    t.ctx.a11yStep(x.ids[0], 1);
    t.settle(1);
    try expect(x.slots[0] != null);
    t.ctx.focusId(x.ids[0]);
    t.settle(1);
    t.ctx.focusId(x.ids[1]);
    t.settle(1);
    try expect(x.slots[0] == null);
    // A step on the first, then on the second.
    t.ctx.focusId(0);
    t.settle(1);
    t.ctx.a11yStep(x.ids[0], 1);
    t.settle(1);
    try expect(x.slots[0] != null);
    t.ctx.a11yStep(x.ids[1], 1);
    t.settle(1);
    try expect(x.slots[0] == null and x.slots[1] != null);
}

const gap = std.math.nan(f32);
const Broken = struct {
    values: []const f32 = &.{ 1, gap, 3 },
    other: []const f32 = &.{},
    slot: ?usize = null,
    id: u64 = 0,
    focused: bool = false,

    fn view(x: *Broken, c: *ui.Context) void {
        const root = ui.div(c).column().w(300);
        defer root.end();
        var l = line(c, &.{ .{ .values = x.values }, .{ .values = x.other } }, .{ .capacity = 3, .interactive = true, .label = "Disk", .value_text = "No readings" });
        x.slot = l.current_slot;
        x.id = c.node(l.plot.index).id;
        x.focused = l.focused;
        if (x.slot) |i| l.tooltip(c.print("Slot {d}", .{i}));
        l.end();
        _ = @import("buttons.zig").button(c, "Next", .{});
    }
};

test "a gap with no reading on any line has no marker and is skipped by the keys and screen reader" {
    var x: Broken = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Broken.view), .{ .width = 330, .height = 180 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    try equal(2, x.slot.?);
    t.key(.left);
    try equal(0, x.slot.?);
    t.ctx.a11yStep(x.id, 1);
    t.settle(1);
    try equal(2, x.slot.?);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("Slot 2", list.items[0].value);
    t.moveTo(150, 30);
    t.settle(1);
    try expect(x.slot == null and !t.hasText("Slot 1"));
    x.other = &.{ 2, gap };
    t.key(.home);
    t.key(.right);
    try equal(1, x.slot.?);
    t.ctx.a11yStep(x.id, -1);
    t.settle(1);
    try equal(0, x.slot.?);
    x.values = &.{ gap, gap, std.math.inf(f32) };
    t.key(.end);
    try equal(1, x.slot.?);
    t.key(.home);
    try equal(1, x.slot.?);
}

test "a history of only gaps has no Tab stop or point to speak" {
    var x: Broken = .{ .values = &.{ gap, std.math.inf(f32) } };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Broken.view), .{ .width = 330, .height = 180 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    try expect(!x.focused and t.ctx.focusedId() != 0 and t.ctx.focusedId() != x.id);
    t.ctx.a11yStep(x.id, 1);
    t.settle(1);
    try expect(x.slot == null);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("No readings", list.items[0].value);
    try expect(!list.items[0].adjustable);
}

test "a key at a gap stays available to another chart unless this chart chose it" {
    var x: History = .{ .values = .{ 1, 2, gap, 4, 5 }, .chosen = 2 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, History.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try expect(x.slot == null);
    try equal(2, x.chosen.?);
    t.key(.tab);
    t.key(.home);
    t.key(.right);
    t.key(.right);
    try equal(3, x.chosen.?);
    x.values[3] = gap;
    t.settle(1);
    try expect(x.chosen == null and x.slot == null);
}

test "a trend skips gaps in its ring" {
    const T = struct {
        chosen: ?i64 = null,
        fn view(x: *@This(), c: *ui.Context) void {
            _ = trend(c, &.{ gap, 3, 1 }, .{ .head = 2, .capacity = 4, .interactive = true, .keys = &.{ 10, 20, 30 }, .chosen = &x.chosen });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.key(.tab);
    t.key(.end);
    t.key(.left);
    try equal(10, x.chosen.?);
}

test "a button's pointer tooltip wins over a marked chart in either order until the pointer leaves" {
    const T = struct {
        chart_first: bool,
        shared: bool,
        chosen: ?i64 = null,
        slot: ?usize = null,

        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(300).gap(12);
            defer root.end();
            if (x.chart_first) x.chart(c);
            _ = @import("buttons.zig").button(c, "Explain", .{ .tooltip = "Help" });
            if (!x.chart_first) x.chart(c);
        }

        fn chart(x: *@This(), c: *ui.Context) void {
            var l = line(c, &.{.{ .values = &.{ 1, 2 } }}, .{ .capacity = 2, .interactive = true, .keys = &.{ 10, 20 }, .chosen = if (x.shared) &x.chosen else null });
            x.slot = l.current_slot;
            l.tooltip("Value");
            l.end();
        }
    };
    for ([_]bool{ false, true }) |chart_first| {
        for ([_]bool{ false, true }) |shared| {
            var x: T = .{ .chart_first = chart_first, .shared = shared };
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 330, .height = 180 });
            defer t.deinit();
            t.settle(1);
            if (!chart_first) t.key(.tab);
            t.key(.tab);
            t.key(.home);
            try expect(t.hasText("Value"));
            const r = t.findText("Explain").?;
            t.moveTo(r.x + 2, r.y + r.h / 2);
            t.advance(1);
            t.settle(2);
            try expect(t.hasText("Help") and !t.hasText("Value"));
            try equal(0, x.slot.?);
            if (shared) try equal(10, x.chosen.?);
            t.moveTo(320, 170);
            t.settle(1);
            try expect(t.hasText("Value") and !t.hasText("Help"));
            t.key(.escape);
            t.settle(1);
            try expect(x.chosen == null and x.slot == null and !t.hasText("Value"));
        }
    }
}
