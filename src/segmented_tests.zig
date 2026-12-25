//! The segmented control's tests: choosing by click and key, the keys it
//! takes, Tab, disabled options and groups, an enum's value, counts, and
//! what a screen reader hears.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const seg_mod = @import("segmented.zig");
const segmented = seg_mod.segmented;
const Choice = @import("choices.zig").Choice;
const parts = @import("parts.zig");
const measure = @import("measure.zig");

const Range = struct {
    index: usize = 0,
    changes: usize = 0,
    disabled: bool = false,
    /// Whether a key reached the app after the group.
    key_left: bool = false,
    after_focused: bool = false,
    after: ui.TextBuffer = .{},

    const options = [_]Choice{
        .{ .label = "Today" },
        .{ .label = "Week", .count = 12 },
        .{ .label = "Month", .disabled = true },
        .{ .label = "Year", .loading = true },
    };

    fn view(x: *Range, c: *ui.Context) void {
        const root = ui.div(c).column().gap(8).p(8);
        defer root.end();
        if (segmented(c, &options, &x.index, .{ .label = "Range", .disabled = x.disabled })) x.changes += 1;
        x.after_focused = ui.textField(c, &x.after, .{ .width = .{ .px = 100 } }).focused;
        x.key_left = c.input.key != null;
    }
};

fn start(x: *Range, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Range.view), .{ .width = 420, .height = 120 });
    t.settle(1);
}

test "a click chooses an option, and choosing the chosen one changes nothing" {
    var x: Range = .{};
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Week");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.index);
    try std.testing.expectEqual(@as(usize, 1), x.changes);
    try t.clickText("Week");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.changes);
    // A disabled option isn't chosen by a click.
    try t.clickText("Month");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.index);
}

test "a press on a disabled group does not choose when the group is enabled again" {
    var x: Range = .{ .disabled = true };
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const r = t.findText("Week").?;
    t.down(r.x + 2, r.y + r.h / 2);
    x.disabled = false;
    t.frame();
    t.up();
    try std.testing.expectEqual(@as(usize, 0), x.index);
    try std.testing.expectEqual(@as(usize, 0), x.changes);
    try t.clickText("Week");
    try std.testing.expectEqual(@as(usize, 1), x.index);
    try std.testing.expectEqual(@as(usize, 1), x.changes);
}

test "the arrows, Home and End choose, passing a disabled option, and are used up even at an end" {
    var x: Range = .{};
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Today");
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 1), x.index);
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 3), x.index);
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 3), x.index);
    try std.testing.expect(!x.key_left);
    // Offered first as a shortcut, as the Mac does, Home is its own.
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.home }));
    try std.testing.expectEqual(@as(usize, 0), x.index);
    t.key(.end);
    try std.testing.expectEqual(@as(usize, 3), x.index);
    // Enter is the app's.
    t.key(.enter);
    try std.testing.expect(x.key_left);
}

test "the group is one stop for Tab, and disabled, Tab passes it by and nothing changes it" {
    var x: Range = .{};
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.key(.tab);
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 1), x.index);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(x.after_focused);
    x.disabled = true;
    t.ctx.focusId(0);
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(x.after_focused);
    try t.clickText("Today");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.index);
}

test "a screen reader hears each option as a radio button, with its count and the group's label" {
    var x: Range = .{};
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(ui.access.Role.radio_button, list.items[0].role);
    try std.testing.expect(list.items[0].selected);
    try std.testing.expectEqualStrings("Range", list.items[0].hint);
    try std.testing.expectEqualStrings("12", list.items[1].value);
    try std.testing.expect(!list.items[2].enabled);
    try std.testing.expectEqualStrings("loading", list.items[3].value);
}

/// Options that alert, one with no count and one with a count.
const Alerting = struct {
    index: usize = 2,
    const options = [_]Choice{ .{ .label = "New", .alert = true }, .{ .label = "Late", .count = 4, .alert = true }, .{ .label = "Done" } };

    fn view(x: *Alerting, c: *ui.Context) void {
        _ = segmented(c, &options, &x.index, .{ .alert_text = "overdue" });
    }
};

test "an option that alerts with no count has a dot in the danger color, and is heard to alert" {
    var x: Alerting = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Alerting.view), .{ .width = 420, .height = 80 });
    defer t.deinit();
    t.settle(1);
    var buf: [4]ui.Rect = undefined;
    const found = @import("tab_strip_tests.zig").dots(&t, &buf);
    try std.testing.expectEqual(@as(usize, 1), found.len);
    try std.testing.expectEqual(@as(f32, 6), found[0].w);
    const label = t.findText("New").?;
    try std.testing.expect(found[0].x >= label.x + label.w and found[0].x < t.findText("Late").?.x);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqualStrings("overdue", list.items[0].value);
    try std.testing.expectEqualStrings("4, overdue", list.items[1].value);
    try std.testing.expectEqualStrings("", list.items[2].value);
}

test "an alerting option's dot on the chosen segment is in its text color, which reads on the accent" {
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme }) |th| {
        var x: Alerting = .{ .index = 0 };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Alerting.view), .{ .width = 420, .height = 80, .theme = th });
        defer t.deinit();
        t.settle(1);
        var buf: [4]ui.Rect = undefined;
        try std.testing.expectEqual(@as(usize, 0), @import("tab_strip_tests.zig").dots(&t, &buf).len);
        const tk = theme.tokens(&t.ctx);
        var dots: usize = 0;
        for (t.ctx.nodes.items) |node| if (node.style.background) |bg| if (std.meta.eql(bg, tk.primary_foreground) and t.ctx.rects.get(node.id).?.w == 6) {
            dots += 1;
        };
        try std.testing.expectEqual(@as(usize, 1), dots);
        // A mark reads at 3:1 on what is behind it; the danger color didn't.
        try std.testing.expect(parts.contrast(tk.primary_foreground, tk.primary) >= 3);
        if (!th.dark) try std.testing.expect(parts.contrast(tk.danger, tk.primary) < 1.5);
    }
}

test "segmentedOf keeps an enum's value, and draws as the index it replaces" {
    const Mode = enum { light, dark, system };
    const T = struct {
        mode: Mode = .dark,
        fn view(x: *@This(), c: *ui.Context) void {
            _ = seg_mod.segmentedOf(c, Mode, &.{ .{ .label = "Light" }, .{ .label = "Dark" }, .{ .label = "System" } }, &x.mode, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 60 });
    defer t.deinit();
    t.settle(1);
    const tk = theme.tokens(&t.ctx);
    // The accent, shaded until its words read on it.
    const primary = @import("parts.zig").readableFill(tk.primary, tk.primary_foreground);
    var chosen: ?ui.Rect = null;
    for (t.ctx.nodes.items) |n| if (n.style.background) |bg| if (std.meta.eql(bg, primary)) {
        chosen = t.ctx.rects.get(n.id);
    };
    const dark = t.findText("Dark").?;
    try std.testing.expect(chosen.?.x <= dark.x and chosen.?.x + chosen.?.w >= dark.x + dark.w);
    try t.clickText("System");
    t.settle(1);
    try std.testing.expectEqual(Mode.system, x.mode);
}

test "a click shows the choice in the frame it is made in" {
    var x: Range = .{};
    defer x.after.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const week = t.findText("Week").?;
    t.click(week.x + 2, week.y + 2);
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |s| if (std.mem.eql(u8, s.str, "Week")) try std.testing.expectEqual(theme.tokens(&t.ctx).primary_foreground, s.style.color.?),
        else => {},
    };
}

test "options with the same label, or none, are told apart" {
    const T = struct {
        index: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            _ = segmented(c, &.{ .{ .label = "Copy" }, .{ .label = "Copy" }, .{ .label = "", .icon = "list.bullet" }, .{ .label = "", .icon = "square.grid.2x2" } }, &x.index, .{});
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 60 });
    defer t.deinit();
    t.settle(1);
    // The options' boxes, in order: four, each in a place of its own.
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 4), list.items.len);
    for (1..4) |i| try std.testing.expect(list.items[i].rect.x > list.items[i - 1].rect.x);
    // The first of each pair is chosen, not the other with its label.
    x.index = 1;
    t.settle(1);
    const first = list.items[0].rect;
    t.click(first.x + first.w / 2, first.y + first.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.index);
    const icon = list.items[2].rect;
    t.click(icon.x + icon.w / 2, icon.y + icon.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 2), x.index);
}

test "an index past the last option moves to the last that can be chosen, as a change" {
    const T = struct {
        index: usize = 7,
        changes: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            if (segmented(c, &.{ .{ .label = "A" }, .{ .label = "B" }, .{ .label = "C", .disabled = true } }, &x.index, .{})) x.changes += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 60 });
    defer t.deinit();
    t.frame();
    try std.testing.expectEqual(@as(usize, 1), x.index);
    try std.testing.expectEqual(@as(usize, 1), x.changes);
}

test "disabled, or with no option that can be chosen, an index past the last stays, and nothing changed" {
    const T = struct {
        index: usize = 7,
        tab: usize = 9,
        changes: usize = 0,
        all_off: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const off = [_]Choice{ .{ .label = "A", .disabled = true }, .{ .label = "B", .disabled = true } };
            const on = [_]Choice{ .{ .label = "A" }, .{ .label = "B" } };
            if (segmented(c, if (x.all_off) &off else &on, &x.index, .{ .disabled = !x.all_off })) x.changes += 1;
            if (@import("tab_strip.zig").tabStrip(c, &on, &x.tab, .{ .disabled = true })) x.changes += 1;
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 120 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 7), x.index);
    try std.testing.expectEqual(@as(usize, 9), x.tab);
    x.all_off = true;
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 7), x.index);
    try std.testing.expectEqual(@as(usize, 0), x.changes);
}

test "a group whose options are all disabled doesn't take Tab" {
    const T = struct {
        index: usize = 0,
        field: ui.TextBuffer = .{},
        field_focused: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().gap(8);
            defer root.end();
            _ = segmented(c, &.{ .{ .label = "A", .disabled = true }, .{ .label = "B", .disabled = true } }, &x.index, .{});
            x.field_focused = ui.textField(c, &x.field, .{}).focused;
        }
    };
    var x: T = .{};
    defer x.field.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 100 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(x.field_focused);
}

/// A source whose cloud option is disabled, its tooltip saying why, and a
/// tab whose tooltip only says its label.
const Sources = struct {
    index: usize = 0,
    tab: usize = 0,
    const options = [_]Choice{ .{ .label = "Disk" }, .{ .label = "Cloud", .disabled = true, .tooltip = "Needs a cloud account" } };
    const tabs = [_]Choice{ .{ .label = "All", .tooltip = "All" }, .{ .label = "Failed", .tooltip = "Only the runs that failed" } };

    fn view(x: *Sources, c: *ui.Context) void {
        const root = ui.div(c).column().gap(12).p(30);
        defer root.end();
        _ = segmented(c, &options, &x.index, .{ .label = "Source" });
        _ = @import("tab_strip.zig").tabStrip(c, &tabs, &x.tab, .{});
    }
};

fn heard(t: *ui.Tester, arena: std.mem.Allocator, text: []const u8) !struct { usize, ui.access.Element } {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    var times: usize = 0;
    var where: ui.access.Element = undefined;
    for (list.items) |e| if (std.mem.indexOf(u8, e.label, text) != null or std.mem.indexOf(u8, e.hint, text) != null or std.mem.indexOf(u8, e.value, text) != null) {
        times += 1;
        where = e;
    };
    return .{ times, where };
}

test "an option's tooltip is heard in its hint, after the group's label, before the pointer comes and once while it rests" {
    var x: Sources = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Sources.view), .{ .width = 400, .height = 160 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const before = try heard(&t, arena.allocator(), "Needs a cloud account");
    try std.testing.expectEqual(@as(usize, 1), before[0]);
    try std.testing.expectEqualStrings("Cloud", before[1].label);
    try std.testing.expectEqualStrings("Source, Needs a cloud account", before[1].hint);
    try std.testing.expect(!before[1].enabled);
    // A tab's tooltip is its hint; one that says its label again isn't.
    const failed = try heard(&t, arena.allocator(), "Only the runs that failed");
    try std.testing.expectEqual(@as(usize, 1), failed[0]);
    try std.testing.expectEqualStrings("Failed", failed[1].label);
    const all = try heard(&t, arena.allocator(), "All");
    try std.testing.expectEqualStrings("", all[1].hint);
    // Shown, it is still heard once.
    const cloud = t.findText("Cloud").?;
    t.moveTo(cloud.x + cloud.w / 2, cloud.y + cloud.h / 2);
    t.advance(0.6);
    try std.testing.expect(t.hasText("Needs a cloud account"));
    try std.testing.expectEqual(@as(usize, 1), (try heard(&t, arena.allocator(), "Needs a cloud account"))[0]);
}

/// A segmented control's width as `segmentedWidth` says and as drawn.
const Measured = struct {
    choices: []const Choice,
    index: usize = 0,
    scale: f32 = 1,
    zoom: f32 = 1,
    drawn: f32 = 0,
    predicted: f32 = 0,

    fn view(x: *Measured, c: *ui.Context) void {
        c.setZoom(x.zoom);
        const opts: seg_mod.Options = .{ .scale = x.scale };
        x.predicted = seg_mod.segmentedWidth(c, x.choices, opts);
        const root = ui.div(c).row().p(8);
        defer root.end();
        const box = ui.div(c).row();
        if (measure.lastSize(c, box.index)) |s| x.drawn = s.w;
        _ = segmented(c, x.choices, &x.index, opts);
        box.end();
    }
};

fn drawnWidth(x: *Measured) !void {
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(x, Measured.view), .{ .width = 900, .height = 120 });
    defer t.deinit();
    t.settle(2);
}

/// `segmentedWidth` is the width drawn for `choices`, each chosen in turn,
/// at scale and zoom 1 and 1.5.
fn expectWidth(choices: []const Choice) !void {
    for ([_]f32{ 1, 1.5 }) |scale| for ([_]f32{ 1, 1.5 }) |zoom| for (0..choices.len) |chosen| {
        var x: Measured = .{ .choices = choices, .index = chosen, .scale = scale, .zoom = zoom };
        try drawnWidth(&x);
        std.testing.expectApproxEqAbs(x.drawn, x.predicted, 0.01) catch |e| {
            std.debug.print("scale {d}, zoom {d}, chosen {d}: drawn {d}, predicted {d}\n", .{ scale, zoom, chosen, x.drawn, x.predicted });
            return e;
        };
    };
}

test "segmentedWidth is the width drawn, for labels alone, icons, an empty label and a disabled option" {
    try expectWidth(&.{ .{ .label = "Today" }, .{ .label = "Week" }, .{ .label = "Month" } });
    try expectWidth(&.{ .{ .label = "Grid", .icon = "square.grid.2x2" }, .{ .label = "List", .icon = "list.bullet" } });
    try expectWidth(&.{ .{ .label = "" }, .{ .label = "Only", .disabled = true } });
}

test "segmentedWidth is the width drawn with counts absent, zero, positive, past the most, and loading" {
    try expectWidth(&.{ .{ .label = "Inbox" }, .{ .label = "Sent", .count = 0 }, .{ .label = "Drafts", .count = 3 }, .{ .label = "All", .count = 12000 }, .{ .label = "Spam", .loading = true } });
}

test "segmentedWidth is the width drawn for an option that alerts, with no count, a zero, a count, and loading" {
    try expectWidth(&.{ .{ .label = "Alerts", .alert = true }, .{ .label = "Quiet" } });
    try expectWidth(&.{ .{ .label = "Alerts", .alert = true, .count = 0 }, .{ .label = "Quiet" } });
    try expectWidth(&.{ .{ .label = "Alerts", .alert = true, .count = 3 }, .{ .label = "Quiet" } });
    try expectWidth(&.{ .{ .label = "Alerts", .alert = true, .loading = true }, .{ .label = "Quiet" } });
}

test "a change of choice doesn't move the options" {
    const choices = [_]Choice{ .{ .label = "Wide label" }, .{ .label = "Narrow" } };
    var widths: [2]f32 = undefined;
    for (0..2) |chosen| {
        var x: Measured = .{ .choices = &choices, .index = chosen };
        try drawnWidth(&x);
        widths[chosen] = x.drawn;
    }
    try std.testing.expectEqual(widths[0], widths[1]);
}
