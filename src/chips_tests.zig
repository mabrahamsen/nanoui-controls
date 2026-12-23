//! The chips' tests: typing chips, separators, pasting, Enter, Backspace,
//! a × clicked and pressed, chips that don't read and inherited ones,
//! wrapping, a disabled input, a key that brings the keyboard, and a chip
//! turned on and off.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const chips_mod = @import("chips.zig");
const chipInput = chips_mod.chipInput;
const chip = chips_mod.chip;
const parts = @import("parts.zig");

/// Times of day, kept as the caller keeps them, one not a time.
const Times = struct {
    chips: std.ArrayList([]const u8) = .empty,
    invalid: std.ArrayList(bool) = .empty,
    buf: ui.TextBuffer = .{},
    focused: bool = false,

    fn view(x: *Times, c: *ui.Context) void {
        const r = chipInput(c, x.chips.items, &x.buf, .{ .placeholder = "times of day", .invalid = x.invalid.items, .inherited = &.{"3:00"} });
        x.focused = r.focused;
        const a = std.testing.allocator;
        for (r.added) |v| {
            x.chips.append(a, a.dupe(u8, v) catch return) catch return;
            x.invalid.append(a, std.mem.indexOfScalar(u8, v, ':') == null) catch return;
        }
        if (r.removed) |i| {
            a.free(x.chips.orderedRemove(i));
            _ = x.invalid.orderedRemove(i);
        }
    }

    fn deinit(x: *Times) void {
        for (x.chips.items) |v| std.testing.allocator.free(v);
        x.chips.deinit(std.testing.allocator);
        x.invalid.deinit(std.testing.allocator);
        x.buf.deinit();
    }
};

fn start(x: anytype, t: *ui.Tester, view: anytype) !void {
    try t.init(std.testing.allocator, .init(x, view), .{ .width = 400, .height = 160 });
    t.settle(1);
}

fn elements(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    return list.items;
}

test "chips are typed, ended by a separator or Enter, pasted several at once, and Backspace takes the last back" {
    var x: Times = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    x.buf.focus();
    t.frame();
    t.typeText("9:00, 21:30,");
    t.frame();
    try std.testing.expectEqual(@as(usize, 2), x.chips.items.len);
    try std.testing.expectEqualStrings("21:30", x.chips.items[1]);
    // Pasted text with separators, the last ended by Enter.
    t.typeText("6:00,7:00, noon");
    t.frame();
    t.key(.enter);
    t.frame();
    try std.testing.expectEqual(@as(usize, 5), x.chips.items.len);
    try std.testing.expectEqualStrings("noon", x.chips.items[4]);
    try std.testing.expectEqual(@as(usize, 0), x.buf.text().len);
    try std.testing.expect(t.hasText("noon") and t.hasText("3:00"));
    t.key(.backspace);
    t.frame();
    try std.testing.expectEqual(@as(usize, 4), x.chips.items.len);
}

test "a chip that doesn't read is the danger color and says so; an inherited one is muted, without a ×" {
    var x: Times = .{};
    defer x.deinit();
    try x.chips.append(std.testing.allocator, try std.testing.allocator.dupe(u8, "noon"));
    try x.invalid.append(std.testing.allocator, true);
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    // Their labels in a shade of the color that reads at 4.5:1 on its
    // tint over the field, in the light theme and the dark.
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        t.theme = th;
        t.settle(1);
        const tk = theme.tokens(&t.ctx);
        for (t.ctx.nodes.items) |n| switch (n.content) {
            .text => |s| for ([_][]const u8{ "noon", "3:00" }, [_]ui.Color{ tk.danger, tk.muted }) |label, col| {
                if (!std.mem.eql(u8, s.str, label)) continue;
                try std.testing.expectEqual(parts.readable(tk, col, 0.12), s.style.color.?);
                try std.testing.expect(parts.contrast(s.style.color.?, tk.surface.mix(col, 0.12)) >= parts.text_contrast);
            },
            else => {},
        };
    }
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var removes: usize = 0;
    var flagged = false;
    for (try elements(&t, &arena)) |e| {
        if (std.mem.startsWith(u8, e.label, "Remove")) removes += 1;
        flagged = flagged or (std.mem.eql(u8, e.label, "noon") and std.mem.eql(u8, e.hint, "doesn't read"));
    }
    try std.testing.expectEqual(@as(usize, 1), removes);
    try std.testing.expect(flagged);
}

test "a chip's × is named, removes the chip on a click, and with Tab and Enter gives the field the keyboard" {
    var x: Times = .{};
    defer x.deinit();
    for ([_][]const u8{ "9:00", "21:30" }) |v| {
        try x.chips.append(std.testing.allocator, try std.testing.allocator.dupe(u8, v));
        try x.invalid.append(std.testing.allocator, false);
    }
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var named = false;
    for (try elements(&t, &arena)) |e| named = named or std.mem.eql(u8, e.label, "Remove 21:30");
    try std.testing.expect(named);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expectEqualStrings("21:30", x.chips.items[0]);
    try std.testing.expect(x.focused);
}

test "a chip's × takes a click anywhere from the gap before it to the chip's end, top to bottom" {
    var x: Times = .{};
    defer x.deinit();
    for ([_][]const u8{ "9:00", "21:30" }) |v| {
        try x.chips.append(std.testing.allocator, try std.testing.allocator.dupe(u8, v));
        try x.invalid.append(std.testing.allocator, false);
    }
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var hit: ?ui.Rect = null;
    for (try elements(&t, &arena)) |e| if (std.mem.eql(u8, e.label, "Remove 9:00")) {
        hit = e.rect;
    };
    const r = hit.?;
    // The gap, the × and the padding after it: 3 + 14 + 8 points, and
    // taller than the × itself.
    try std.testing.expectApproxEqAbs(@as(f32, 25), r.w, 0.5);
    try std.testing.expect(r.h > 14);
    // Its far corner, outside the × drawn in the middle of it.
    t.click(r.x + r.w - 1, r.y + 1);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expectEqualStrings("21:30", x.chips.items[0]);
}

test "chips wrap onto new lines in a narrow box, the field on a line of its own when little is left" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            _ = chipInput(c, &.{ "node_modules/", "*.tmp", "/Downloads", "build/", "*.iso" }, &x.buf, .{ .width = .{ .px = 260 }, .placeholder = "add a rule" });
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    const a = t.findText("node_modules/").?;
    const b = t.findText("*.iso").?;
    try std.testing.expect(b.y > a.y);
    try std.testing.expect(b.x + b.w < 260);
}

test "in its first frame, a chip input wraps at its own width, not the window's" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            _ = chipInput(c, &.{ "node_modules/", "*.tmp", "/Downloads", "build/", "*.iso" }, &x.buf, .{ .width = .{ .px = 260 } });
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 900, .height = 160 });
    defer t.deinit();
    const b = t.findText("*.iso").?;
    try std.testing.expect(b.y > t.findText("node_modules/").?.y);
    try std.testing.expect(b.x + b.w < 260);
}

test "a chip's × keeps the keyboard as the box narrows and the chip moves to another line" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        width: f32 = 380,
        removed: ?usize = null,
        fn view(x: *@This(), c: *ui.Context) void {
            const r = chipInput(c, &.{ "9:00", "21:30", "noon" }, &x.buf, .{ .width = .{ .px = x.width } });
            if (r.removed) |i| x.removed = i;
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    for (0..3) |_| t.key(.tab);
    t.settle(1);
    const focused = t.ctx.focusedId();
    try std.testing.expect(focused != 0);
    try std.testing.expectEqual(t.findText("9:00").?.y, t.findText("noon").?.y);
    x.width = 150;
    t.frame();
    try std.testing.expect(t.findText("noon").?.y > t.findText("9:00").?.y);
    try std.testing.expectEqual(focused, t.ctx.focusedId());
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 2), x.removed);
}

test "a disabled chip input shows its chips without a × or a field" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            _ = chipInput(c, &.{ "9:00", "21:30" }, &x.buf, .{ .placeholder = "add a time", .disabled = true });
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    try std.testing.expect(t.hasText("9:00") and t.hasText("21:30"));
    try std.testing.expect(!t.hasText("add a time"));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for (try elements(&t, &arena)) |e| try std.testing.expect(!std.mem.startsWith(u8, e.label, "Remove"));
}

test "a chip turns on and off by a click and by the keys, and is a checkbox to a screen reader" {
    const T = struct {
        on: bool = false,
        disabled: bool = false,
        turns: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().p(8);
            defer row.end();
            if (chip(c, "Grouped", &x.on, .{ .swatch = .hex(0x22c55e), .disabled = x.disabled })) x.turns += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    try t.clickText("Grouped");
    t.settle(1);
    try std.testing.expect(x.on);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list = try elements(&t, &arena);
    try std.testing.expectEqual(ui.access.Role.checkbox, list[0].role);
    try std.testing.expect(list[0].selected);
    try std.testing.expectEqualStrings("on", list[0].value);
    t.ctx.focusId(0);
    t.key(.tab);
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(!x.on);
    try std.testing.expectEqual(@as(usize, 2), x.turns);
    // Disabled, it doesn't turn and is said to be unavailable.
    x.disabled = true;
    t.settle(1);
    try t.clickText("Grouped");
    t.settle(1);
    try std.testing.expect(!x.on);
    list = try elements(&t, &arena);
    try std.testing.expect(!list[0].enabled);
}

test "a separator outside ASCII ends a chip whole, and other characters stay whole" {
    const T = struct {
        added: [4][16]u8 = undefined,
        lens: [4]usize = undefined,
        n: usize = 0,
        buf: ui.TextBuffer = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const r = chipInput(c, &.{}, &x.buf, .{ .separators = "·," });
            for (r.added) |v| if (x.n < 4) {
                @memcpy(x.added[x.n][0..v.len], v);
                x.lens[x.n] = v.len;
                x.n += 1;
            };
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 100 });
    defer t.deinit();
    t.settle(1);
    x.buf.focus();
    t.frame();
    // "°" (0xC2 0xB0) and "÷" (0xC3 0xB7) each share a byte with "·"
    // (0xC2 0xB7), and stay whole.
    t.typeText("21°C·÷2,");
    t.frame();
    try std.testing.expectEqual(@as(usize, 2), x.n);
    try std.testing.expectEqualStrings("21°C", x.added[0][0..x.lens[0]]);
    try std.testing.expectEqualStrings("÷2", x.added[1][0..x.lens[1]]);
}

test "removing a chip with a click gives the field the keyboard, in either ring mode" {
    const focus = @import("focus.zig");
    focus.setRingShows(.keyboard);
    defer focus.setRingShows(.focused);
    var x: Times = .{};
    defer x.deinit();
    for ([_][]const u8{ "9:00", "21:30" }) |v| {
        try x.chips.append(std.testing.allocator, try std.testing.allocator.dupe(u8, v));
        try x.invalid.append(std.testing.allocator, false);
    }
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    for (try elements(&t, &arena)) |e| if (std.mem.eql(u8, e.label, "Remove 9:00")) t.click(e.rect.x + e.rect.w / 2, e.rect.y + e.rect.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expect(x.focused);
}

test "a chip input's width in points follows scale" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        box: u32 = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            x.box = @intCast(c.nodes.items.len);
            _ = chipInput(c, &.{"9:00"}, &x.buf, .{ .width = .{ .px = 150 }, .scale = 2 });
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    try std.testing.expectEqual(@as(f32, 300), t.ctx.rects.get(t.ctx.nodes.items[x.box].id).?.w);
}

test "a chip longer than its field is cut short within it, keeps its ×, shows whole in a tooltip and is said whole" {
    const long = "a value far too long to fit in a field this narrow, however it is put";
    const T = struct {
        buf: ui.TextBuffer = .{},
        removed: ?usize = null,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(200).p(10);
            defer root.end();
            const r = chipInput(c, &.{long}, &x.buf, .{});
            if (r.removed) |i| x.removed = i;
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    for (0..2) |_| t.frame();
    // The chip and its × within the field's 200 points.
    var close: ?ui.Rect = null;
    var label: ?ui.Rect = null;
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .icon => |i| if (std.mem.eql(u8, i.name, "xmark")) {
            close = t.ctx.rects.get(n.id);
        },
        .text => |tx| if (std.mem.startsWith(u8, tx.str, "a value")) {
            label = t.ctx.rects.get(n.id);
        },
        else => {},
    };
    try std.testing.expect(close.?.x + close.?.w <= 210);
    try std.testing.expect(label.?.w < t.ctx.text.width(long, .{}));
    // Said whole, its × too.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var said = false;
    for (try elements(&t, &arena)) |e| said = said or std.mem.eql(u8, e.label, long);
    try std.testing.expect(said);
    // Whole in a tooltip under the pointer.
    t.moveTo(label.?.x + 4, label.?.y + 2);
    t.advance(2);
    try std.testing.expect(t.hasText(long));
    // Its × still removes it.
    t.click(close.?.x + close.?.w / 2, close.?.y + close.?.h / 2);
    t.advance(1);
    try std.testing.expectEqual(@as(?usize, 0), x.removed);
}

test "a chip input's label names its field before the first chip and after, and in a form's row goes in its hint until a chip comes first" {
    const form = @import("form.zig").form;
    const T = struct {
        buf: ui.TextBuffer = .{},
        chips: []const []const u8 = &.{},
        in_form: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(380);
            defer root.end();
            const opts: chips_mod.InputOptions = .{ .label = "Times", .placeholder = "9:00", .add_placeholder = "another" };
            if (x.in_form) {
                var f = form(c, .{});
                const r = f.row("Backups", .{});
                _ = chipInput(c, x.chips, &x.buf, opts);
                r.end();
                f.end();
            } else _ = chipInput(c, x.chips, &x.buf, opts);
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, T.view);
    defer t.deinit();
    for ([_][]const []const u8{ &.{}, &.{"9:00"} }) |chips| {
        x.chips = chips;
        x.in_form = false;
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var field: ?ui.access.Element = null;
        for (try elements(&t, &arena)) |e| if (e.role == .text_field) {
            field = e;
        };
        try std.testing.expectEqualStrings("Times", field.?.label);
        x.in_form = true;
        t.settle(1);
        field = null;
        for (try elements(&t, &arena)) |e| if (e.role == .text_field) {
            field = e;
        };
        if (chips.len == 0) {
            try std.testing.expectEqualStrings("Backups", field.?.label);
            try std.testing.expectEqualStrings("Times", field.?.hint);
        } else {
            // A chip's × comes first in the row and has a name of its
            // own: the row's label is heard on its own, before the chips,
            // and the field keeps its label.
            try std.testing.expectEqualStrings("Times", field.?.label);
        }
    }
}

test "a letter and Backspace in one frame delete the letter and keep the last chip; Backspace alone takes it back" {
    var x: Times = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    x.buf.focus();
    t.frame();
    t.typeText("9:00,");
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    t.textOps(&.{ .{ .insert = "x" }, .{ .command = .delete_backward } });
    t.frame();
    try std.testing.expectEqualStrings("", x.buf.text());
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    // The command on its own, as the Mac's text system sends Backspace,
    // reaches the empty field and takes the chip back.
    t.textOps(&.{.{ .command = .delete_backward }});
    t.frame();
    try std.testing.expectEqual(@as(usize, 0), x.chips.items.len);
}

test "a separator an input method is composing ends a chip once, when it commits" {
    var x: Times = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    x.buf.focus();
    t.frame();
    t.textOps(&.{.{ .set_marked = .{ .text = "ab,", .sel_start = 3, .sel_len = 0 } }});
    t.frame();
    try std.testing.expectEqual(@as(usize, 0), x.chips.items.len);
    t.textOps(&.{.{ .unmark = {} }});
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expectEqualStrings("ab", x.chips.items[0]);
    try std.testing.expectEqualStrings("", x.buf.text());
    t.frame();
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
}

test "a separator an input method replaces makes no chip, and one it cancels none" {
    var x: Times = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t, Times.view);
    defer t.deinit();
    x.buf.focus();
    t.frame();
    // Replaced: the composed text loses its separator before it commits.
    t.textOps(&.{.{ .set_marked = .{ .text = "ab,", .sel_start = 3, .sel_len = 0 } }});
    t.frame();
    t.textOps(&.{.{ .set_marked = .{ .text = "cd", .sel_start = 2, .sel_len = 0 } }});
    t.frame();
    t.textOps(&.{.{ .unmark = {} }});
    t.frame();
    try std.testing.expectEqual(@as(usize, 0), x.chips.items.len);
    try std.testing.expectEqualStrings("cd", x.buf.text());
    t.typeText(",");
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expectEqualStrings("cd", x.chips.items[0]);
    // Cancelled: the composed text is cleared before it commits, and the
    // chip before it stays.
    t.textOps(&.{.{ .set_marked = .{ .text = "ef,", .sel_start = 3, .sel_len = 0 } }});
    t.frame();
    t.textOps(&.{ .{ .set_marked = .{ .text = "", .sel_start = 0, .sel_len = 0 } }, .{ .unmark = {} } });
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.chips.items.len);
    try std.testing.expectEqualStrings("", x.buf.text());
}

test "a key that hands the keyboard from a field to a chip input is the field's alone" {
    // A code of two digits, and the times after it: a digit that fills it,
    // or Backspace that empties it, goes on to the times.
    const Pane = struct {
        code: ui.TextBuffer = .{},
        times: Times = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const col = ui.div(c).column().w(400).gap(8);
            defer col.end();
            const r = @import("input_box.zig").inputBox(c, &x.code, .{ .label = "Code" });
            if (r.field.changed or r.field.submitted) x.times.buf.focus();
            x.times.view(c);
        }
    };
    const a = std.testing.allocator;
    var x: Pane = .{};
    defer x.code.deinit();
    defer x.times.deinit();
    try x.times.chips.append(a, try a.dupe(u8, "9:00"));
    try x.times.invalid.append(a, false);
    var t: ui.Tester = undefined;
    try t.init(a, .init(&x, Pane.view), .{ .width = 420, .height = 160 });
    defer t.deinit();
    t.settle(1);
    x.code.focus();
    t.settle(1);
    t.typeText("1");
    try std.testing.expectEqualStrings("1", x.code.text());
    try std.testing.expectEqualStrings("", x.times.buf.text());
    try std.testing.expect(x.times.focused);
    x.code.focus();
    t.settle(1);
    t.key(.backspace);
    try std.testing.expectEqualStrings("", x.code.text());
    try std.testing.expectEqual(@as(usize, 1), x.times.chips.items.len);
}
