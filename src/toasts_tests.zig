//! The toasts' tests: the list they are kept in, where and how they show,
//! their action and close buttons, their time, and what a screen reader
//! hears.

const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const toast_mod = @import("toasts.zig");
const max = toast_mod.max;
const Toasts = toast_mod.Toasts;
const Corner = toast_mod.Corner;
const Hit = toast_mod.Hit;
const toasts = toast_mod.toasts;

test "toasts keep the newest, copy their text, and close" {
    var list: Toasts = .{};
    var buf: [16]u8 = undefined;
    const msg = std.fmt.bufPrint(&buf, "saved {d}", .{3}) catch unreachable;
    const first = list.show(msg, .{ .status = .success });
    @memset(&buf, 'x');
    try std.testing.expectEqualStrings("saved 3", list.items()[0].text());
    for (0..max) |i| _ = list.show(std.fmt.bufPrint(&buf, "more {d}", .{i}) catch unreachable, .{ .tag = @intCast(i) });
    // The same again: shown once.
    _ = list.show("more 0", .{});
    try std.testing.expectEqual(@as(usize, max), list.n);
    // The first pushed out by the last.
    for (list.items()) |x| try std.testing.expect(x.id != first);
    list.dismiss(list.items()[0].id);
    try std.testing.expectEqual(@as(usize, max - 1), list.n);
    // A long text is cut at a character.
    var long: [300]u8 = undefined;
    for (0..150) |i| @memcpy(long[i * 2 ..][0..2], "é");
    _ = list.show(&long, .{});
    try std.testing.expect(std.unicode.utf8ValidateSlice(list.items()[list.n - 1].text()));
}

test "a toast shows, its action is clicked, and one times out" {
    const T = struct {
        list: Toasts = .{},
        hit: ?Hit = null,
        fn view(x: *@This(), c: *ui.Context) void {
            const page = ui.div(c).sizeFull();
            page.end();
            if (toasts(c, &x.list, .{})) |h| x.hit = h;
        }
    };
    var x: T = .{};
    _ = x.list.show("Restored 120 files", .{ .status = .success, .action = "Show", .tag = 7, .payload = 42 });
    _ = x.list.show("Gone soon", .{ .seconds = 0.05 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    for (0..2) |_| t.frame();
    try std.testing.expect(t.hasText("Restored 120 files"));
    // In the bottom right corner.
    const r = t.findText("Restored 120 files").?;
    try std.testing.expect(r.x > 600 - 340 - 16 and r.y > 200);
    // Time passes: the short one slides out, the other stays.
    for (0..10) |_| t.frame();
    t.settle(1);
    try std.testing.expect(!t.hasText("Gone soon"));
    try std.testing.expect(t.hasText("Restored 120 files"));
    try t.clickText("Show");
    t.frame();
    try std.testing.expectEqual(@as(u32, 7), x.hit.?.tag);
    try std.testing.expectEqual(@as(u64, 42), x.hit.?.payload);
    // Clicked, it slides out, and is gone once it has.
    try std.testing.expect(x.list.items()[0].leaving);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.list.n);
}

test "a toast slides in, its title and text heard as one" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    _ = x.list.show("The repository is locked by another client.", .{ .status = .danger, .title = "Backup failed" });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.frame();
    const a = &t.ctx.access;
    try std.testing.expectEqualStrings("Backup failed. The repository is locked by another client.", a.announcement[0..a.announcement_len]);
    const first = t.findText("Backup failed").?.x;
    t.settle(1);
    const settled = t.findText("Backup failed").?;
    // From the right, to its place.
    try std.testing.expect(first > settled.x);
    try std.testing.expect(settled.y < t.findText("The repository is locked by another client.").?.y);
}

test "with reduced motion a toast comes and goes at once" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            c.reduced_motion = true;
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    const id = x.list.show("Saved", .{});
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.frame();
    const at = t.findText("Saved").?.x;
    t.frame();
    try std.testing.expectEqual(at, t.findText("Saved").?.x);
    x.list.close(id);
    t.frame();
    t.frame();
    try std.testing.expectEqual(@as(usize, 0), x.list.n);
}

test "toasts sit in their corner, and narrow to a narrow window" {
    const T = struct {
        list: Toasts = .{},
        corner: Corner = .top_left,
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{ .corner = x.corner });
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    const r = t.findText("Saved").?;
    try std.testing.expect(r.x < 60 and r.y < 60);
    x.corner = .bottom_center;
    t.settle(1);
    const b = t.findText("Saved").?;
    // Centered: (600 - 340) / 2, and 12 points of padding.
    try std.testing.expectApproxEqAbs(@as(f32, 142), b.x, 0.5);
    try std.testing.expect(b.y > 300);
    // A window narrower than a toast: it fits, inside its margins.
    t.resize(240, 400);
    t.settle(1);
    for (t.ctx.nodes.items) |node| if (node.style.background != null and node.style.shadow != null) {
        try std.testing.expect(node.rect.x >= 16 - 0.5 and node.rect.x + node.rect.w <= 240 - 16 + 0.5);
    };
}

test "a toast's close button is named, and closes it" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{ .close_text = "Dismiss" });
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var tree: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &tree);
    var id: ?u64 = null;
    for (tree.items) |e| if (std.mem.eql(u8, e.label, "Dismiss")) {
        id = e.id;
    };
    t.ctx.a11yPress(id orelse return error.TestExpectedEqual);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.list.n);
}

test "a toast's seconds are the clock's, however few frames the window draws" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const page = ui.div(c).sizeFull();
            page.end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 4 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(!x.list.items()[0].leaving);
    // Nothing else draws: the window wakes once, when the toast asked,
    // its frame one refresh after the last.
    t.time += 5;
    t.frame();
    try std.testing.expect(x.list.n == 0 or x.list.items()[0].leaving);
}

test "a toast's time stops while the pointer rests on it" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const page = ui.div(c).sizeFull();
            page.end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 4 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    const r = t.findText("Saved").?;
    t.moveTo(r.x + 2, r.y + 2);
    t.frame();
    t.time += 10;
    t.frame();
    try std.testing.expect(!x.list.items()[0].leaving);
    t.moveTo(2, 2);
    t.frame();
    t.time += 2;
    t.frame();
    try std.testing.expect(!x.list.items()[0].leaving);
    t.time += 3;
    t.frame();
    try std.testing.expect(x.list.n == 0 or x.list.items()[0].leaving);
}

test "a click on a toast's button leaves the keyboard in the field, and Tab reaches its buttons" {
    const T = struct {
        list: Toasts = .{},
        field: ui.TextBuffer = .{},
        undone: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const page = ui.div(c).sizeFull().p(8);
            _ = ui.textField(c, &x.field, .{ .width = .{ .px = 160 } });
            page.end();
            if (toasts(c, &x.list, .{})) |_| x.undone += 1;
        }
    };
    var x: T = .{};
    defer x.field.deinit();
    _ = x.list.show("Moved to the Trash", .{ .action = "Undo", .seconds = 0 });
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    const field = t.ctx.focusedId();
    try std.testing.expect(field != 0);
    try t.clickText("Undo");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.undone);
    try std.testing.expectEqual(field, t.ctx.focusedId());
    // Tab goes on from the field to the other toast's close button, and
    // Enter presses it.
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.list.n);
}

test "shown again, a toast takes its new seconds and is said again" {
    var list: Toasts = .{};
    const id = list.show("Couldn't reach the server.", .{ .seconds = 4 });
    list.list[0].announced = true;
    list.close(id);
    try std.testing.expectEqual(id, list.show("Couldn't reach the server.", .{ .seconds = 0 }));
    const x = list.items()[0];
    try std.testing.expectEqual(@as(f32, 0), x.seconds);
    try std.testing.expect(!x.leaving and !x.announced);
}

test "a toast's time stops while one of its buttons has the keyboard" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    _ = x.list.show("Moved to the Trash.", .{ .action = "Undo", .seconds = 4 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.frame();
    t.time += 10;
    t.frame();
    try std.testing.expect(!x.list.items()[0].leaving);
    // The keyboard elsewhere, its time runs out.
    t.ctx.focusId(0);
    t.frame();
    t.time += 5;
    t.frame();
    try std.testing.expect(x.list.n == 0 or x.list.items()[0].leaving);
}

test "in a short window, toasts that don't fit wait, their time not running, and show as room is made" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    const long = "A message long enough to take two lines in a toast, or more than that";
    var ids: [4]u32 = undefined;
    for (&ids, 0..) |*id, i| id.* = x.list.show(long, .{ .title = "Backup", .action = "Show", .seconds = 2, .tag = @intCast(i) });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 260 });
    defer t.deinit();
    t.settle(1);
    // Those shown are within the window; the rest wait, unseen.
    var shown: usize = 0;
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    for (list.items) |e| if (std.mem.startsWith(u8, e.label, "Backup.")) {
        shown += 1;
        try std.testing.expect(e.rect.y >= 0 and e.rect.y + e.rect.h <= 260);
    };
    try std.testing.expect(shown >= 1 and shown < 4);
    const waiting = x.list.items()[shown];
    try std.testing.expect(!waiting.announced and waiting.ends == null);
    // The shown ones' time runs out; the waiting ones' doesn't start until
    // they show, and then they are said.
    t.advance(2.5);
    t.settle(1);
    try std.testing.expect(x.list.n > 0);
    try std.testing.expectEqual(ids[shown], x.list.items()[0].id);
    try std.testing.expect(x.list.items()[0].announced);
}

test "the wheel over a toast leaves the page beneath it where it was" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            ui.column(c, .{ .width = .fill, .height = .fill, .scroll = true });
            for (0..60) |i| ui.text(c, c.print("Row {d}", .{i}), .{});
            ui.end(c);
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    const top = t.findText("Row 0").?.y;
    const on = t.findText("Saved").?;
    t.scroll(on.x + 4, on.y + on.h / 2, -60);
    t.settle(1);
    try std.testing.expectEqual(top, t.findText("Row 0").?.y);
    // Beside it, the page scrolls.
    t.scroll(40, on.y + on.h / 2, -60);
    t.settle(1);
    try std.testing.expect(t.findText("Row 0") == null or t.findText("Row 0").?.y < top);
}

/// The time bar's rect and the toast's, as drawn: the bar is the one box
/// in the primary color, the toast the one in the popover's.
fn timeBar(t: *ui.Tester) struct { bar: ?ui.Rect, box: ui.Rect } {
    const tk = theme.tokens(&t.ctx);
    var bar: ?ui.Rect = null;
    var box: ui.Rect = undefined;
    for (t.ctx.nodes.items) |node| if (node.style.background) |b| {
        if (std.meta.eql(b, tk.primary)) bar = t.ctx.rects.get(node.id).?;
        if (std.meta.eql(b, tk.popover)) box = t.ctx.rects.get(node.id).?;
    };
    return .{ .bar = bar, .box = box };
}

/// One toast of 4 seconds with a time bar, on a plain page.
const Timed = struct {
    list: Toasts = .{},
    still: bool = false,
    fn view(x: *@This(), c: *ui.Context) void {
        c.reduced_motion = x.still;
        ui.div(c).sizeFull().end();
        _ = toasts(c, &x.list, .{});
    }
};

test "a toast's time bar runs along its foot, empties as its time passes, and stands still while it is stopped" {
    var x: Timed = .{};
    _ = x.list.show("Saved", .{ .seconds = 4, .time_bar = true });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Timed.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    var at = timeBar(&t);
    const first = at.bar.?;
    // From the toast's left edge, at its foot, nearly full.
    try std.testing.expectApproxEqAbs(at.box.x, first.x, 0.5);
    try std.testing.expectApproxEqAbs(at.box.y + at.box.h, first.y + first.h, 0.5);
    try std.testing.expect(first.w < at.box.w and first.w > at.box.w / 2);
    // While its time runs, the window draws on.
    try std.testing.expect(t.ctx.animating);
    t.time += 1;
    t.frame();
    const later = timeBar(&t).bar.?;
    try std.testing.expectApproxEqAbs(first.w - at.box.w / 4, later.w, 2);
    // The pointer on it: the bar stands still.
    const r = t.findText("Saved").?;
    t.moveTo(r.x + 2, r.y + 2);
    t.frame();
    const held = timeBar(&t).bar.?.w;
    t.time += 2;
    t.frame();
    at = timeBar(&t);
    try std.testing.expectEqual(held, at.bar.?.w);
}

test "a toast without time or without the option has no time bar" {
    for ([_]toast_mod.Show{ .{ .seconds = 0, .time_bar = true }, .{ .seconds = 4 } }) |opts| {
        var x: Timed = .{};
        _ = x.list.show("Saved", opts);
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Timed.view), .{ .width = 600, .height = 400 });
        defer t.deinit();
        t.settle(1);
        try std.testing.expect(t.hasText("Saved"));
        try std.testing.expect(timeBar(&t).bar == null);
    }
}

test "with reduced motion a toast's time bar empties a second at a time" {
    var x: Timed = .{ .still = true };
    _ = x.list.show("Saved", .{ .seconds = 4, .time_bar = true });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Timed.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.frame();
    t.frame();
    var at = timeBar(&t);
    try std.testing.expectApproxEqAbs(at.box.w, at.bar.?.w, 0.5);
    // Half a second on, still the whole of it; a second and a half on,
    // three quarters.
    t.time += 0.5;
    t.frame();
    at = timeBar(&t);
    try std.testing.expectApproxEqAbs(at.box.w, at.bar.?.w, 0.5);
    t.time += 1;
    t.frame();
    at = timeBar(&t);
    try std.testing.expectApproxEqAbs(at.box.w * 3 / 4, at.bar.?.w, 0.5);
    // It wakes the window only as the next second passes.
    try std.testing.expect(!t.ctx.animating);
}

test "closed from the keys, a toast gives the keyboard to the next toast's button, and the last back to where it was" {
    const T = struct {
        list: Toasts = .{},
        field: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const page = ui.div(c).sizeFull().p(8);
            _ = ui.textField(c, &x.field, .{ .width = .{ .px = 160 }, .placeholder = "Name" });
            page.end();
            _ = toasts(c, &x.list, .{});
        }
    };
    var x: T = .{};
    defer x.field.deinit();
    _ = x.list.show("Moved to the Trash", .{ .action = "Undo", .seconds = 0 });
    _ = x.list.show("Saved", .{ .seconds = 0 });
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = 400 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    const field = t.ctx.focusedId();
    try std.testing.expect(field != 0);
    // To the first toast's Undo, which Enter presses: the keyboard goes on
    // to the next toast's ✕.
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.list.n);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var on: []const u8 = "";
    for (list.items) |e| if (e.id == t.ctx.focusedId()) {
        on = e.label;
    };
    try std.testing.expectEqualStrings("Close", on);
    // The last closed, back to the field.
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.list.n);
    try std.testing.expectEqual(field, t.ctx.focusedId());
}

test "toasts being measured, unseen, are not in the Tab order: only the buttons a screen reader is told of are, in a tall window and a short one" {
    const T = struct {
        list: Toasts = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            c.reduced_motion = true;
            ui.div(c).sizeFull().end();
            _ = toasts(c, &x.list, .{});
        }
    };
    const core = @import("core.zig");
    // In 400 points all four fit; in 100, only the first.
    for ([_]struct { f32, usize }{ .{ 400, 8 }, .{ 100, 2 } }) |case| {
        var x: T = .{};
        for (0..4) |i| _ = x.list.show("Test", .{ .tag = @intCast(i), .action = "Undo", .seconds = 0 });
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 600, .height = case[0] });
        defer t.deinit();
        t.frame();
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var elements: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &elements);
        var said: usize = 0;
        for (elements.items) |e| if (e.role == .button) {
            said += 1;
        };
        // The first toast's two, the others measured unseen.
        try std.testing.expectEqual(@as(usize, 2), said);
        try std.testing.expectEqual(said, core.stops(&t.ctx).len);
        t.settle(1);
        try std.testing.expectEqual(case[1], core.stops(&t.ctx).len);
    }
}
