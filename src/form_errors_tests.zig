//! Tests of a form row's error as a screen reader hears it: in its
//! control's hint, and said once as it appears while the control has the
//! keyboard.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const form = @import("form.zig").form;

/// A row whose toggle may have an error, an ⓘ and a name of its own, and
/// a row after it without an error.
const Checked = struct {
    on: bool = true,
    err: []const u8 = "",
    name: []const u8 = "",
    fn view(x: *Checked, c: *ui.Context) void {
        const root = ui.div(c).column().w(400);
        defer root.end();
        var f = form(c, .{});
        {
            const r = f.row("Notify", .{ .err = x.err, .info = "When a backup ends." });
            _ = ui.toggle(c, x.name, &x.on);
            r.end();
        }
        {
            const r = f.row("Sound", .{});
            _ = ui.toggle(c, "", &x.on);
            r.end();
        }
        f.end();
    }
};

/// Two rows of text fields, the first of which may have an error.
const Typed = struct {
    email: ui.TextBuffer = .{},
    name: ui.TextBuffer = .{},
    err: []const u8 = "",
    fn view(x: *Typed, c: *ui.Context) void {
        const root = ui.div(c).column().w(400);
        defer root.end();
        var f = form(c, .{});
        {
            const r = f.row("Email", .{ .err = x.err });
            _ = ui.textField(c, &x.email, .{ .width = .fill });
            r.end();
        }
        {
            const r = f.row("Name", .{});
            _ = ui.textField(c, &x.name, .{ .width = .fill });
            r.end();
        }
        f.end();
    }
};

fn elements(t: *ui.Tester, arena: std.mem.Allocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    return list.items;
}

fn announced(t: *ui.Tester) []const u8 {
    return t.ctx.access.announcement[0..t.ctx.access.announcement_len];
}

test "a row's error comes first in its control's hint, before the ⓘ's text, and goes with it" {
    var x: Checked = .{ .err = "Needs an email address first." };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Checked.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("Needs an email address first., When a backup ends.", (try toggle(&t, arena.allocator(), "Notify")).hint);
    // The row without one keeps its hint empty.
    try std.testing.expectEqualStrings("", (try toggle(&t, arena.allocator(), "Sound")).hint);
    x.err = "";
    t.settle(1);
    try std.testing.expectEqualStrings("When a backup ends.", (try toggle(&t, arena.allocator(), "Notify")).hint);
}

/// The toggle a screen reader hears as `label`.
fn toggle(t: *ui.Tester, arena: std.mem.Allocator, label: []const u8) !ui.access.Element {
    for (try elements(t, arena)) |e| if (e.role == .switch_toggle and std.mem.eql(u8, e.label, label)) return e;
    return error.NotFound;
}

test "a control with a name of its own still hears its row's error" {
    var x: Checked = .{ .err = "Needs an email address first.", .name = "Email me" };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Checked.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    var heard = false;
    for (list) |e| heard = heard or (std.mem.eql(u8, e.label, "Email me") and std.mem.startsWith(u8, e.hint, "Needs an email address first."));
    try std.testing.expect(heard);
}

test "an error is said once as it appears or changes on the control with the keyboard, and not on another" {
    var x: Typed = .{};
    defer x.email.deinit();
    defer x.name.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Typed.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    // The keyboard in the other field: it isn't said, but heard when the
    // field with it is reached.
    const name = t.findText("Name").?;
    t.click(300, name.y + name.h / 2);
    t.settle(1);
    x.err = "Needs an @.";
    t.settle(1);
    try std.testing.expectEqualStrings("", announced(&t));
    // In its own field: said as it appears.
    x.err = "";
    const email = t.findText("Email").?;
    t.click(300, email.y + email.h / 2);
    t.settle(1);
    x.err = "Needs an @.";
    t.frame();
    try std.testing.expectEqualStrings("Needs an @.", announced(&t));
    // Said once, not each frame.
    t.ctx.access.announcement_len = 0;
    t.settle(2);
    try std.testing.expectEqualStrings("", announced(&t));
    // A new error is said.
    x.err = "Not while a backup runs.";
    t.frame();
    try std.testing.expectEqualStrings("Not while a backup runs.", announced(&t));
}

test "an error on the first row leaves the keyboard on the third toggle, even with repeated labels" {
    const T = struct {
        on: [3]bool = @splat(false),
        err: []const u8 = "",
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(400);
            defer root.end();
            var f = form(c, .{});
            for (&x.on, 0..) |*on, i| {
                const r = f.row("Notify", .{ .err = if (i == 0) x.err else "" });
                _ = @import("checkbox.zig").toggle(c, "", on, .{});
                r.end();
            }
            f.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    for (0..3) |_| t.key(.tab);
    x.err = "Needs an address.";
    t.settle(1);
    t.key(.enter);
    try std.testing.expectEqual([3]bool{ false, false, true }, x.on);
    x.err = "";
    t.settle(1);
    t.key(.enter);
    try std.testing.expectEqual([3]bool{ false, false, false }, x.on);
}

test "typing stays in the last field as a hint comes and goes above it" {
    const T = struct {
        fields: [3]ui.TextBuffer = @splat(.{}),
        hint: []const u8 = "",
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(400);
            defer root.end();
            var f = form(c, .{ .grouped = true, .row_lines = true });
            for (&x.fields, 0..) |*field, i| {
                const r = f.row("Address", .{ .hint = if (i == 0) x.hint else "" });
                _ = ui.textField(c, field, .{ .width = .fill });
                r.end();
            }
            f.end();
        }
    };
    var x: T = .{};
    defer for (&x.fields) |*field| field.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    for (0..3) |_| t.key(.tab);
    t.typeText("a");
    const id = x.fields[2].last_id;
    x.hint = "Include the domain.";
    t.settle(1);
    try std.testing.expectEqual(id, x.fields[2].last_id);
    t.typeText("b");
    x.hint = "";
    t.settle(1);
    t.typeText("c");
    try std.testing.expectEqualStrings("abc", x.fields[2].text());
    for (x.fields[0..2]) |*field| try std.testing.expectEqualStrings("", field.text());
}

test "a chip input's field keeps the keyboard and hears its row's error once as chips come and go" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        chips: []const []const u8 = &.{},
        err: []const u8 = "",
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(400);
            defer root.end();
            var f = form(c, .{});
            const r = f.row("Labels", .{ .err = x.err });
            _ = @import("chips.zig").chipInput(c, x.chips, &x.buf, .{});
            r.end();
            f.end();
        }
    };
    var x: T = .{};
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 420, .height = 300 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.typeText("a");
    const id = x.buf.last_id;
    x.err = "No duplicates";
    for ([_][]const []const u8{ &.{"One"}, &.{ "One", "Two" }, &.{} }, 0..) |chips, i| {
        x.chips = chips;
        t.settle(2);
        try std.testing.expectEqual(id, x.buf.last_id);
        try std.testing.expectEqualStrings(if (i == 0) x.err else "", announced(&t));
        t.ctx.access.announcement_len = 0;
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var field: ?ui.access.Element = null;
        var remove = false;
        for (try elements(&t, arena.allocator())) |e| {
            if (e.role == .text_field) field = e;
            if (std.mem.eql(u8, e.label, "Remove One")) {
                // The × is still read before the field.
                try std.testing.expect(field == null);
                remove = true;
                try std.testing.expectEqualStrings("", e.hint);
            }
        }
        try std.testing.expectEqual(chips.len > 0, remove);
        try std.testing.expectEqualStrings("Labels", field.?.label);
        try std.testing.expectEqualStrings(x.err, field.?.hint);
        t.typeText("b");
    }
    try std.testing.expectEqualStrings("abbb", x.buf.text());
}
