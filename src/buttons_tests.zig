//! The buttons' tests of where the keyboard goes on a press, how a button
//! explains itself, and their variants.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const custom = @import("custom.zig");
const focus = @import("focus.zig");
const tips = @import("tooltip.zig");
const theme = @import("theme.zig");

/// A text field, and beside it a button of the kind `kind`.
const Beside = struct {
    buf: ui.TextBuffer = .{},
    kind: enum { disabled, disabled_custom, kept } = .disabled,
    disabled: bool = true,
    clicks: usize = 0,
    fn view(x: *Beside, c: *ui.Context) void {
        const root = ui.div(c).column().p(8).gap(8).w(300);
        defer root.end();
        _ = ui.textField(c, &x.buf, .{ .width = .{ .px = 200 } });
        const it = switch (x.kind) {
            .disabled => buttons.button(c, "Other", .{ .disabled = x.disabled }),
            .disabled_custom => blk: {
                const d = ui.div(c).w(80).h(30);
                ui.text(c, "Other", .{});
                const i = custom.button(c, d.index, .{ .disabled = x.disabled });
                d.end();
                break :blk i;
            },
            .kept => buttons.button(c, "Other", .{ .tab_stop = false, .keep_keyboard = true }),
        };
        if (it.clicked) x.clicks += 1;
    }
};

test "a press on a button beside a field leaves the field typing: disabled, either kind, or kept, with either ring" {
    defer focus.setRingShows(.focused);
    for ([_]focus.RingShows{ .focused, .keyboard }) |shows| {
        focus.setRingShows(shows);
        for ([_]@FieldType(Beside, "kind"){ .disabled, .disabled_custom, .kept }) |kind| {
            var x: Beside = .{ .kind = kind };
            defer x.buf.deinit();
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, Beside.view), .{ .width = 400, .height = 200 });
            defer t.deinit();
            t.ctx.hand_cursor = true;
            t.settle(1);
            t.key(.tab);
            t.settle(1);
            t.typeText("a");
            t.settle(1);
            const r = t.findText("Other").?;
            t.moveTo(r.x + 2, r.y + r.h / 2);
            t.settle(1);
            errdefer std.debug.print("{t}, rings {t}\n", .{ kind, shows });
            // No hand over what can't be pressed.
            if (kind != .kept) try std.testing.expect(!t.ctx.cursor_hand);
            t.click(r.x + 2, r.y + r.h / 2);
            t.settle(1);
            t.typeText("b");
            t.settle(1);
            try std.testing.expectEqualStrings("ab", x.buf.text());
            try std.testing.expectEqual(@as(usize, if (kind == .kept) 1 else 0), x.clicks);
        }
    }
}

test "a button disabled at any point in a press needs a fresh click, including a custom button" {
    for ([_]@FieldType(Beside, "kind"){ .disabled, .disabled_custom }) |kind| {
        for ([_]bool{ true, false }) |initially_disabled| {
            var x: Beside = .{ .kind = kind, .disabled = initially_disabled };
            defer x.buf.deinit();
            var t: ui.Tester = undefined;
            try t.init(std.testing.allocator, .init(&x, Beside.view), .{ .width = 400, .height = 200 });
            defer t.deinit();
            t.settle(1);
            const r = t.findText("Other").?;
            t.down(r.x + 2, r.y + r.h / 2);
            x.disabled = true;
            t.frame();
            x.disabled = false;
            t.frame();
            t.up();
            try std.testing.expectEqual(@as(usize, 0), x.clicks);
            try t.clickText("Other");
            try std.testing.expectEqual(@as(usize, 1), x.clicks);
        }
    }
}

test "a button reached by Tab still presses with Space or Enter when it keeps the keyboard" {
    const T = struct {
        clicks: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            if (buttons.button(c, "Clear", .{ .keep_keyboard = true }).clicked) x.clicks += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.typeText(" ");
    t.settle(1);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 2), x.clicks);
}

/// A disabled Retry explained by its `tooltip`, by `hint`, or by both.
const Explained = struct {
    how: enum { tooltip, hint, both } = .tooltip,
    fn view(x: *Explained, c: *ui.Context) void {
        const root = ui.div(c).column().p(40);
        defer root.end();
        const why = "Waiting for a connection";
        const it = buttons.button(c, "Retry", .{ .disabled = true, .tooltip = if (x.how != .hint) why else "" });
        if (x.how != .tooltip) tips.hint(c, it, why, .{});
    }
};

test "an explanation is heard once as the hint, before hover, and goes on a press, however it is given" {
    for ([_]@FieldType(Explained, "how"){ .tooltip, .hint, .both }) |how| {
        var x: Explained = .{ .how = how };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Explained.view), .{ .width = 400, .height = 200 });
        defer t.deinit();
        t.settle(1);
        errdefer std.debug.print("{t}\n", .{how});
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        try std.testing.expectEqualStrings("Retry", list.items[0].label);
        try std.testing.expectEqualStrings("Waiting for a connection", list.items[0].hint);
        const r = t.findText("Retry").?;
        t.moveTo(r.x + 2, r.y + r.h / 2);
        t.advance(0.8);
        t.settle(1);
        try std.testing.expect(t.hasText("Waiting for a connection"));
        t.down(r.x + 2, r.y + r.h / 2);
        t.settle(1);
        try std.testing.expect(!t.hasText("Waiting for a connection"));
    }
}

test "a tooltip that is a button's name isn't heard again as its hint" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const remove = buttons.iconButton(c, "trash", .{ .tooltip = "Delete" });
            tips.hint(c, remove, "Delete", .{});
            const retry = buttons.button(c, "Retry", .{ .tooltip = "Waiting for a connection" });
            tips.hint(c, retry, "Waiting", .{});
            tips.hint(c, retry, "Offline", .{});
            tips.hint(c, retry, "Waiting", .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("Delete", list.items[0].label);
    try std.testing.expectEqualStrings("", list.items[0].hint);
    try std.testing.expectEqualStrings("Waiting for a connection, Waiting, Offline", list.items[1].hint);
}

test "a variant given is drawn as given, an icon button's too, and one left out is default for words and ghost for an icon" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().gap(4).p(4);
            defer row.end();
            _ = buttons.iconButton(c, "trash", .{ .tooltip = "Delete", .variant = .default });
            _ = buttons.iconButton(c, "trash", .{ .tooltip = "Remove" });
            _ = buttons.button(c, "Save", .{});
            _ = buttons.button(c, "Delete", .{ .variant = .danger });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 80 });
    defer t.deinit();
    t.settle(1);
    const tk = theme.Tokens.fromTheme(t.ctx.theme);
    var boxes: [4]ui.Style = undefined;
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.interactive and n < 4) {
        boxes[n] = node.style;
        n += 1;
    };
    try std.testing.expect(boxes[0].border != null);
    try std.testing.expect(boxes[1].border == null);
    try std.testing.expect(boxes[2].border != null);
    try std.testing.expectEqual(@import("parts.zig").readableFill(tk.danger, tk.danger_foreground), boxes[3].background.?);
}

test "a progress bar takes a color of its own, known or not" {
    const T = struct {
        value: ?f32 = 0.5,
        fn view(x: *@This(), c: *ui.Context) void {
            @import("loading.zig").progress(c, x.value, .{ .width = .{ .px = 100 }, .color = .hex(0x22aa66) });
        }
    };
    for ([_]?f32{ 0.5, null }) |v| {
        var x: T = .{ .value = v };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 40 });
        defer t.deinit();
        t.settle(1);
        var found = false;
        for (t.ctx.nodes.items) |node| if (node.style.background) |bg| {
            if (std.meta.eql(bg, ui.Color.hex(0x22aa66))) found = true;
        };
        try std.testing.expect(found);
    }
}
