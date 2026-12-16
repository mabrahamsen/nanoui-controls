//! Tests of what the controls take from nanoui beyond its public calls:
//! each against nanoui as it is, so a release that changes one fails here.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");

fn elements(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    return list.items;
}

test "the next index is the box a call makes, and the last the box it made" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        at: u32 = 0,
        made: bool = false,
        last_is_text: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            x.at = core.nextIndex(c);
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 100 } });
            x.made = core.made(c, x.at);
            ui.text(c, "words", .{});
            x.last_is_text = c.node(core.lastIndex(c)).content == .text;
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(x.made and x.last_is_text);
    try std.testing.expect(t.ctx.nodes.items[x.at].text_input);
}

test "a text field renamed is heard by its new name, and a box described as another id is found there" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const at = core.nextIndex(c);
            _ = ui.textField(c, &x.buf, .{ .placeholder = "Type here", .width = .{ .px = 100 } });
            core.rename(c, at, "Server name");
            const d = ui.div(c).w(20).h(20);
            ui.access.describe(c, d.index, .{ .role = .button, .label = "Other" });
            core.describeAs(c, d.index, 42);
            d.end();
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, &arena);
    var named = false;
    var moved = false;
    for (list) |e| {
        named = named or std.mem.eql(u8, e.label, "Server name");
        moved = moved or (std.mem.eql(u8, e.label, "Other") and e.id == 42);
    }
    try std.testing.expect(named and moved);
    try std.testing.expect(core.described(&t.ctx).len >= 2);
}

test "the stops for Tab are the last frame's, in order" {
    const T = struct {
        a: u64 = 0,
        b: u64 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const one = ui.div(c).w(20).h(20);
            x.a = c.interact(one.index, .{ .focusable = true }).id;
            one.end();
            const two = ui.div(c).w(20).h(20);
            x.b = c.interact(two.index, .{ .focusable = true }).id;
            two.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(core.wasStop(&t.ctx, x.a) and core.wasStop(&t.ctx, x.b));
    try std.testing.expect(!core.wasStop(&t.ctx, 0) and !core.wasStop(&t.ctx, 12345));
    const ids = core.stops(&t.ctx);
    const ia = std.mem.indexOfScalar(u64, ids, x.a).?;
    const ib = std.mem.indexOfScalar(u64, ids, x.b).?;
    try std.testing.expect(ia < ib);
}

test "an input method's text taken from a field doesn't reach it" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        field: u64 = 0,
        take: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            // The field's id from the last frame, as `editableText` keeps it.
            if (x.take) core.takeTyping(c, x.field);
            const at = core.nextIndex(c);
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 100 } });
            if (core.made(c, at)) x.field = c.node(at).id;
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    t.click(50, 10);
    t.settle(1);
    t.textOps(&.{.{ .insert = "ab" }});
    t.settle(1);
    try std.testing.expectEqualStrings("ab", x.buf.text());
    x.take = true;
    t.textOps(&.{.{ .insert = "cd" }});
    t.settle(1);
    try std.testing.expectEqualStrings("ab", x.buf.text());
}

test "a field composing is told, and an op taken from the typing reaches no field" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        drop: ?usize = null,
        composing: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            if (x.drop) |i| if (i < c.input.ops.len) core.dropOp(c, i);
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 100 } });
            x.composing = core.composing(c, x.buf.last_id);
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    t.click(50, 10);
    t.settle(1);
    t.textOps(&.{.{ .set_marked = .{ .text = "に", .sel_start = 3, .sel_len = 0 } }});
    try std.testing.expect(x.composing);
    t.textOps(&.{.{ .insert = "日" }});
    try std.testing.expect(!x.composing);
    x.drop = 1;
    t.textOps(&.{ .{ .insert = "a" }, .{ .insert = "b" }, .{ .insert = "c" } });
    try std.testing.expectEqualStrings("日ac", x.buf.text());
    x.drop = 0;
    t.textOps(&.{ .{ .insert = "d" }, .{ .insert = "e" } });
    try std.testing.expectEqualStrings("日ace", x.buf.text());
}

test "a symbol's width is nanoui's, and a name it doesn't know has none" {
    var t: ui.Tester = undefined;
    const T = struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    };
    var x: T = .{};
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 40 });
    defer t.deinit();
    t.settle(1);
    const w = core.iconWidth(&t.ctx, "magnifyingglass", 14, .regular);
    if (w) |v| try std.testing.expect(v > 0 and v < 40);
    try std.testing.expect(core.iconWidth(&t.ctx, "no.such.symbol.here", 14, .regular) == null);
}

test "the hand shows over what asks for it" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const d = ui.div(c).w(40).h(40);
            const it = d.interaction();
            d.end();
            if (it.hovered) core.hand(c, true);
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    t.ctx.hand_cursor = true;
    t.moveTo(20, 20);
    t.settle(1);
    try std.testing.expect(t.ctx.cursor_hand);
}

test "a tooltip asked for is drawn once the view is built" {
    const T = struct {
        fn draw(_: *const anyopaque, c: *ui.Context) void {
            ui.text(c, "drawn after", .{});
        }
        fn view(_: *@This(), c: *ui.Context) void {
            core.tooltip(c, @ptrCast(&draw), draw);
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(t.hasText("drawn after"));
}

test "state kept in a box is found again after boxes are made in it, and after nanoui's store moves" {
    const T = struct {
        before: u32 = 0,
        after: u32 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).column();
            defer box.end();
            const s = core.stateIn(c, struct { n: u32 = 0 }, "count");
            s.n += 1;
            x.before = s.n;
            // Boxes and state made in the box since.
            for (0..40) |i| {
                ui.text(c, "Row", .{});
                _ = c.state(struct { x: u8 = 0 }, c.print("other-{d}", .{i}));
            }
            x.after = core.stateIn(c, struct { n: u32 = 0 }, "count").n;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    t.frame();
    t.frame();
    try std.testing.expect(x.before >= 2);
    try std.testing.expectEqual(x.before, x.after);
}

test "the keyboard given to a box is nanoui's, and none with 0" {
    const T = struct {
        id: u64 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const d = ui.div(c).w(40).h(40);
            x.id = c.interact(d.index, .{ .focusable = true }).id;
            d.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    t.settle(1);
    core.focusOn(&t.ctx, x.id);
    t.settle(1);
    try std.testing.expectEqual(x.id, core.focused(&t.ctx));
    core.focusOn(&t.ctx, 0);
    try std.testing.expectEqual(@as(u64, 0), core.focused(&t.ctx));
}

test "a box's children are the boxes made in it, in order" {
    const T = struct {
        got: [4]u32 = undefined,
        n: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).row();
            const first = core.nextIndex(c);
            ui.text(c, "A", .{});
            const inner = ui.div(c);
            ui.text(c, "B", .{});
            inner.end();
            ui.text(c, "C", .{});
            box.end();
            x.n = 0;
            var kids = core.children(c, box.index);
            while (kids.next()) |i| : (x.n += 1) x.got[x.n] = i;
            std.debug.assert(x.got[0] == first);
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    t.frame();
    try std.testing.expectEqual(@as(usize, 3), x.n);
    try std.testing.expect(t.ctx.nodes.items[x.got[2]].content == .text);
}

test "reduced motion is either of nanoui's flags" {
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 10, .height = 10 });
    defer t.deinit();
    try std.testing.expect(!core.reducedMotion(&t.ctx));
    t.ctx.reduce_motion = true;
    try std.testing.expect(core.reducedMotion(&t.ctx));
    t.ctx.reduce_motion = false;
    t.ctx.reduced_motion = true;
    try std.testing.expect(core.reducedMotion(&t.ctx));
}

test "text is measured as nanoui lays it out, and wraps to its lines" {
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 10, .height = 10 });
    defer t.deinit();
    const style: ui.TextStyle = .{ .size = 13 };
    const w = core.textWidth(&t.ctx, "Backup finished", style);
    try std.testing.expect(w > core.textWidth(&t.ctx, "Backup", style));
    try std.testing.expect(core.lineHeight(&t.ctx, style) > 0);
    try std.testing.expectEqual(@as(usize, 1), core.lineCount(&t.ctx, "Backup finished", style, w + 1));
    try std.testing.expect(core.lineCount(&t.ctx, "Backup finished", style, w / 2) >= 2);
}

test "the hand for one box is set and put back, and the keyboard's use is nanoui's" {
    var x: struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    } = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, @TypeOf(x).view), .{ .width = 10, .height = 10 });
    defer t.deinit();
    t.ctx.hand_cursor = true;
    const was = core.handOnClick(&t.ctx, false);
    try std.testing.expect(was and !t.ctx.hand_cursor);
    _ = core.handOnClick(&t.ctx, was);
    try std.testing.expect(t.ctx.hand_cursor);
    t.ctx.keyboard_modality = true;
    t.ctx.focus_indicated = true;
    try std.testing.expect(core.keyboardInUse(&t.ctx) and core.focusShown(&t.ctx));
}

test "window state is shared across boxes and leaves the next box's key alone" {
    const T = struct {
        ok: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const Count = struct { n: usize = 0 };
            core.windowState(c, Count, "total").n = 4;
            const box = ui.div(c);
            defer box.end();
            ui.key(c, "next");
            const id = c.peekId(null);
            const n = core.windowState(c, Count, "total").n;
            const child = ui.div(c);
            defer child.end();
            x.ok = n == 4 and c.node(child.index).id == id;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 80, .height = 80 });
    defer t.deinit();
    t.frame();
    try std.testing.expect(x.ok);
}
