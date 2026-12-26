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

test "horizontal wheel ownership follows the clipped box" {
    const T = struct {
        over: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const parent = ui.div(c).w(60).h(60);
            c.node(parent.index).style.clip = true;
            defer parent.end();
            const box = ui.div(c).absolute().w(100).h(100);
            c.node(box.index).style.scroll_x = true;
            x.over = core.horizontalWheel(c, c.node(box.index).id);
            box.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 120, .height = 120 });
    defer t.deinit();
    t.settle(1);
    t.hscroll(20, 20, -10);
    try std.testing.expect(x.over);
    t.hscroll(80, 20, -10);
    try std.testing.expect(!x.over);
}

test "a box can read its previous rectangle or ask to follow its size" {
    const T = struct {
        rect: ?ui.Rect = null,
        watched: ?ui.Rect = null,
        watching: bool = false,
        last_is_text: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = ui.div(c).w(80).h(30);
            defer box.end();
            x.rect = core.lastRect(c, box.id());
            const passive = !c.node(box.index).layout_dependent;
            x.watched = core.watchSize(c, box.index);
            x.watching = passive and c.node(box.index).layout_dependent;
            ui.text(c, "words", .{});
            x.last_is_text = c.node(core.lastIndex(c)).content == .text;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(x.last_is_text);
    try std.testing.expect(x.watching);
    try std.testing.expectEqual(x.rect, x.watched);
    try std.testing.expectEqual(@as(f32, 80), x.rect.?.w);
    try std.testing.expectEqual(@as(f32, 30), x.rect.?.h);
}

test "taking a screen reader's press for the palette clears actions on the previous tree" {
    const T = struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.ctx.a11yPress(12);
    t.ctx.a11yStep(10, 1);
    t.ctx.input.a11y_reveal = .{ .id = 13, .range = .{ .start = 0, .end = 2 } };
    t.ctx.input.a11y_select = .{ .id = 13, .anchor_paragraph = 1, .anchor = 0, .caret_paragraph = 1, .caret = 2 };
    try std.testing.expectEqual(@as(u64, 12), core.takePalettePress(&t.ctx));
    try std.testing.expectEqual(@as(u64, 0), core.takePalettePress(&t.ctx));
    try std.testing.expect(t.ctx.input.a11y_step == null);
    try std.testing.expect(t.ctx.input.a11y_reveal == null);
    try std.testing.expect(t.ctx.input.a11y_select == null);
}

test "a box described as another id is found there" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            _ = ui.textField(c, &x.buf, .{ .placeholder = "Type here", .width = .{ .px = 100 } });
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
    var moved = false;
    for (list) |e| moved = moved or (std.mem.eql(u8, e.label, "Other") and e.id == 42);
    try std.testing.expect(moved);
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
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 100 } });
            x.field = @import("editor.zig").id(&x.buf);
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

test "cancelling a press leaves another box's press alone" {
    const T = struct {
        clicks: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row();
            defer row.end();
            for (0..2) |i| {
                const d = ui.div(c).w(40).h(40);
                const it = d.interaction();
                d.end();
                if (i == 1) core.cancelPress(c, it.id);
                if (it.clicked) x.clicks += 1;
            }
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    t.settle(1);
    t.click(60, 20);
    try std.testing.expectEqual(@as(usize, 0), x.clicks);
    t.click(20, 20);
    try std.testing.expectEqual(@as(usize, 1), x.clicks);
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

test "a tooltip asked for is told from another's, the app's own too" {
    const T = struct {
        a: u8 = 0,
        b: u8 = 0,
        none: bool = true,
        own: bool = true,
        other: bool = false,
        apps: bool = false,
        fn draw(_: *const anyopaque, _: *ui.Context) void {}
        fn view(x: *@This(), c: *ui.Context) void {
            x.none = core.otherTooltip(c, null);
            core.tooltip(c, &x.a, draw);
            x.own = core.otherTooltip(c, &x.a);
            x.other = core.otherTooltip(c, &x.b);
            c.tooltip.request.?.draw = null;
            x.apps = core.otherTooltip(c, &x.a);
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(!x.none and !x.own and x.other and x.apps);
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

test "the keyboard moved to a box is there, and on none with 0" {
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
    core.moveFocus(&t.ctx, x.id);
    t.settle(1);
    try std.testing.expectEqual(x.id, t.ctx.focusedId());
    core.moveFocus(&t.ctx, 0);
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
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

test "a key and characters taken reach nothing built after, and a key set does" {
    const T = struct {
        take: bool = false,
        set: ?core.Key = null,
        key: ?core.Key = null,
        chars: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            if (x.take) {
                core.takeKey(c);
                core.takeChars(c);
            }
            if (x.set) |key| core.setKey(c, key);
            // What a control built after them sees, in the frame it comes.
            if (c.input.key) |key| x.key = key;
            x.chars += c.input.chars.len;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    t.key(.down);
    t.typeText("ab");
    try std.testing.expectEqual(core.Key.down, x.key.?);
    try std.testing.expect(x.chars > 0);
    x = .{ .take = true };
    t.key(.down);
    t.typeText("ab");
    try std.testing.expect(x.key == null);
    try std.testing.expectEqual(@as(usize, 0), x.chars);
    x = .{ .set = .home };
    t.key(.down);
    try std.testing.expectEqual(core.Key.home, x.key.?);
}

test "a command dropped from the typing reaches no field, each time it comes" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        drop: bool = false,
        field: ?u64 = null,
        fn view(x: *@This(), c: *ui.Context) void {
            if (x.drop) core.dropCommand(c, x.field orelse x.buf.last_id, .delete_backward);
            _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 100 } });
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
    const ops: []const ui.TextOp = &.{ .{ .insert = "a" }, .{ .command = .delete_backward }, .{ .insert = "b" }, .{ .command = .delete_backward }, .{ .insert = "c" } };
    t.textOps(ops);
    try std.testing.expectEqualStrings("c", x.buf.text());
    x.drop = true;
    t.textOps(ops);
    try std.testing.expectEqualStrings("cabc", x.buf.text());
    // Typing for this field isn't another's to take from.
    x.field = x.buf.last_id ^ 1;
    t.ctx.input.ops_field = x.buf.last_id;
    t.textOps(&.{ .{ .insert = "d" }, .{ .command = .delete_backward } });
    try std.testing.expectEqualStrings("cabc", x.buf.text());
}

test "what is to be announced is what was given last, cut to the room nanoui has" {
    const T = struct {
        first: bool = false,
        last: bool = false,
        cut: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            ui.access.announce(c, "Saved");
            x.first = std.mem.eql(u8, core.announced(c), "Saved");
            ui.access.announce(c, "Backup failed");
            x.last = std.mem.eql(u8, core.announced(c), "Backup failed");
            ui.access.announce(c, &@as([core.announcement_room + 1]u8, @splat('a')));
            x.cut = core.announced(c).len;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(x.first and x.last);
    try std.testing.expectEqual(@as(usize, core.announcement_room), x.cut);
}

test "a shortcut taken leaves the typing that came with it, and takes its key" {
    const T = struct {
        want: ui.Shortcut = .{ .key = ui.Shortcut.enter },
        taken: bool = false,
        key: ?core.Key = null,
        chars: [8]u8 = undefined,
        len: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            if (c.input.shortcut == null) return;
            x.taken = core.takeShortcut(c, x.want);
            x.key = c.input.key;
            x.len = c.input.chars.len;
            @memcpy(x.chars[0..x.len], c.input.chars);
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.ctx.input.chars = "rel";
    t.ctx.input.key = .enter;
    try std.testing.expect(t.shortcut(x.want));
    try std.testing.expect(x.taken and x.key == null);
    try std.testing.expectEqualStrings("rel", x.chars[0..x.len]);
    // Another's is left as it came.
    t.ctx.input.chars = "a";
    t.ctx.input.key = .down;
    try std.testing.expect(!t.shortcut(.{ .key = ui.Shortcut.down }));
    try std.testing.expect(!x.taken and x.key == .down);
    try std.testing.expectEqualStrings("a", x.chars[0..x.len]);
}

test "stops in a hidden box can be dropped without losing the stops around it" {
    const T = struct {
        ids: [3]u64 = undefined,
        fn view(x: *@This(), c: *ui.Context) void {
            for (&x.ids, 0..) |*id, i| {
                const before = core.stopCount(c);
                const d = ui.div(c).w(20).h(20);
                id.* = c.interact(d.index, .{ .focusable = true }).id;
                d.end();
                if (i == 1) core.trimStops(c, before);
            }
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqualSlices(u64, &.{ x.ids[0], x.ids[2] }, core.stops(&t.ctx));
}

test "a press on a child is held inside its parent but only the child is directly under the pointer" {
    const T = struct {
        child: u64 = 0,
        held: u64 = 0,
        outside: u64 = 0,
        directly: [2]bool = .{ false, false },
        fn view(x: *@This(), c: *ui.Context) void {
            const outer = ui.div(c).w(100).h(60);
            defer outer.end();
            const parent = outer.interaction();
            const inner = ui.div(c).w(40).h(40);
            x.child = inner.interaction().id;
            inner.end();
            x.directly = .{ core.underPointer(c, parent.id), core.underPointer(c, x.child) };
            x.held = core.heldIn(c, outer.index);
            x.outside = core.heldIn(c, core.nextIndex(c));
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    t.down(20, 20);
    try std.testing.expectEqual([2]bool{ false, true }, x.directly);
    try std.testing.expectEqual(x.child, x.held);
    try std.testing.expectEqual(@as(u64, 0), x.outside);
    t.up();
}
