//! The sidebar's tests of where the keyboard is: the row at the keys as
//! a screen reader hears it, a row's level in a branch, Space where it
//! comes as a character, the keyboard kept as a box before the sidebar
//! comes and goes, the selected row's count, and a heading with no title.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const sidebar = @import("sidebar.zig").sidebar;
const mail = @import("sidebar_tests.zig");
const parts = @import("parts.zig");
const atFocus = @import("grid_access_tests.zig").atFocus;

test "a screen reader hears the row at the keys as Tab arrives and as the arrows move, with its place" {
    var m: mail.Mail = .{};
    var t: ui.Tester = undefined;
    try mail.start(&m, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.settle(1);
    const inbox = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqual(ui.access.Role.option, inbox.role);
    try std.testing.expectEqualStrings("Inbox", inbox.label);
    try std.testing.expectEqualStrings("12", inbox.value);
    try std.testing.expect(inbox.selected);
    try std.testing.expectEqual(@as(u32, 1), inbox.position);
    try std.testing.expectEqual(@as(u32, 5), inbox.set_size);
    t.key(.down);
    t.settle(1);
    const sent = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("Sent", sent.label);
    try std.testing.expect(sent.selected);
    try std.testing.expectEqual(@as(u32, 2), sent.position);
    // A group's heading, which the keys reach, stays a heading.
    t.key(.down);
    t.settle(1);
    const folders = (try atFocus(&t, arena.allocator())).?;
    try std.testing.expectEqualStrings("Folders", folders.label);
    try std.testing.expect(folders.header);
}

/// Rows in two groups, a heading with no title, a gap, between them.
const Gapped = struct {
    fn view(_: *Gapped, c: *ui.Context) void {
        const root = ui.div(c).column().w(220).h(300);
        defer root.end();
        var sb = sidebar(c, "gapped", "inbox", .{});
        sb.heading("Mail");
        sb.item("inbox", "Inbox", .{});
        sb.heading("");
        sb.item("trash", "Trash", .{});
        _ = sb.end();
    }
};

test "a heading with no title is a gap a screen reader passes, not an empty heading" {
    var x: Gapped = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Gapped.view), .{ .width = 300, .height = 320 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var headings: usize = 0;
    for (list.items) |e| {
        if (e.header) headings += 1;
        if (e.role == .static_text) try std.testing.expect(e.label.len > 0);
    }
    try std.testing.expectEqual(@as(usize, 1), headings);
}

/// Places, some sharing a start, under a notice that comes and goes.
const Places = struct {
    selected: ?[]const u8 = "boston",
    notice: bool = false,
    started: bool = false,

    fn view(x: *Places, c: *ui.Context) void {
        const root = ui.div(c).column().w(220).h(300);
        defer root.end();
        if (x.notice) ui.text(c, "Offline", .{});
        if (!x.started) c.focusNext(false);
        x.started = true;
        var sb = sidebar(c, "places", x.selected, .{});
        sb.item("boston", "Boston", .{});
        sb.item("jersey", "New Jersey", .{});
        sb.item("newyork", "New York", .{});
        sb.item("york", "York", .{});
        if (sb.end()) |key| x.selected = key;
    }
};

test "a sidebar keeps the keyboard, where its keys are and what was typed as a box before it comes and goes" {
    var x: Places = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Places.view), .{ .width = 300, .height = 320 });
    defer t.deinit();
    t.settle(1);
    // A Space while a name is typed goes on with it.
    t.typeText("N");
    t.typeText("e");
    t.typeText("w");
    try std.testing.expect(!t.shortcut(.{ .key = ' ' }));
    t.typeText(" ");
    try std.testing.expectEqualStrings("jersey", x.selected.?);
    x.notice = true;
    t.frame();
    t.typeText("Y");
    try std.testing.expectEqualStrings("newyork", x.selected.?);
    x.notice = false;
    t.settle(1);
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualStrings("york", x.selected.?);
}

test "Space chooses and folds where it comes as a character, as on Linux and Windows" {
    var m: mail.Mail = .{ .start_focused = true, .choose_on_enter = true };
    var t: ui.Tester = undefined;
    try mail.start(&m, &t);
    defer t.deinit();
    t.key(.down);
    t.settle(1);
    try std.testing.expectEqualStrings("inbox", m.selected.?);
    t.typeText(" ");
    t.settle(1);
    try std.testing.expectEqualStrings("sent", m.selected.?);
    t.key(.down);
    t.settle(1);
    t.typeText(" ");
    t.settle(1);
    try std.testing.expect(!m.folders_open);
    // Offered first as a shortcut, as on the Mac, it does the same.
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(m.folders_open);
    try std.testing.expectEqual(@as(usize, 0), m.leaked);
}

test "a row in a branch says its level" {
    const T = struct {
        open: bool = true,
        fn view(x: *@This(), c: *ui.Context) void {
            var sb = sidebar(c, "tree", "camera", .{});
            sb.item("general", "General", .{});
            if (sb.branch("privacy", "Privacy", .{}, &x.open)) |g| {
                sb.item("camera", "Camera", .{});
                g.end();
            }
            _ = sb.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try mail.elements(&t, arena.allocator());
    try std.testing.expectEqualStrings("General", list[0].label);
    try std.testing.expectEqual(@as(u8, 0), list[0].level);
    try std.testing.expectEqualStrings("Camera", list[2].label);
    try std.testing.expectEqual(@as(u8, 2), list[2].level);
}

test "the selected row's count reads at 4.5:1 on its tint, in the light th and the dark" {
    var m: mail.Mail = .{};
    var t: ui.Tester = undefined;
    try mail.start(&m, &t);
    defer t.deinit();
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        t.theme = th;
        t.settle(1);
        const tk = theme.tokens(&t.ctx);
        const ink = for (t.ctx.nodes.items) |node| switch (node.content) {
            .text => |tx| if (std.mem.eql(u8, tx.str, "12")) break tx.style.color.?,
            else => {},
        } else return error.NoCount;
        for ([_]ui.Color{ tk.background, tk.surface }) |under| {
            try std.testing.expect(parts.contrast(ink, parts.over(under, tk.primary.alpha(0.12))) >= parts.text_contrast);
        }
    }
}

test "the first indicated sidebar entry takes Enter, Space and a screen reader press" {
    const T = struct {
        heading: bool,
        confirm: bool,
        open: bool = false,
        inbox: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(220).h(250);
            defer root.end();
            var sb = sidebar(c, "mail", null, .{ .choose_on_enter = x.confirm });
            if (x.heading) {
                if (sb.group("folders", "Folders", &x.open)) |g| {
                    sb.item("work", "Work", .{});
                    g.end();
                }
            }
            sb.item("inbox", "Inbox", .{});
            sb.item("sent", "Sent", .{});
            if (sb.end()) |key| if (std.mem.eql(u8, key, "inbox")) {
                x.inbox += 1;
            };
        }
    };
    for ([_]bool{ false, true }) |heading| {
        for ([_]bool{ false, true }) |confirm| {
            for (0..3) |how| {
                var x: T = .{ .heading = heading, .confirm = confirm };
                var t: ui.Tester = undefined;
                try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 260, .height = 300 });
                defer t.deinit();
                t.settle(1);
                t.key(.tab);
                t.settle(1);
                var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
                defer arena.deinit();
                const at = (try atFocus(&t, arena.allocator())).?;
                try std.testing.expectEqualStrings(if (heading) "Folders" else "Inbox", at.label);
                switch (how) {
                    0 => t.key(.enter),
                    1 => t.typeText(" "),
                    else => {
                        t.ctx.input.a11y_press = at.id;
                        t.frame();
                        t.ctx.input.a11y_press = 0;
                    },
                }
                t.settle(1);
                try std.testing.expectEqual(heading, x.open);
                try std.testing.expectEqual(@as(usize, @intFromBool(!heading)), x.inbox);
            }
        }
    }
}
