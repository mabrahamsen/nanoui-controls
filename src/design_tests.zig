//! The design's tests: the type scale is the kit's, and the controls take
//! their text from it.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const kit = nanoui.kit;
const theme = @import("theme.zig");
const design = @import("design.zig");
const controls = @import("controls.zig");
const buttons = @import("buttons.zig");
const labels = @import("labels.zig");

test "the type scale is the kit's" {
    for ([_]theme.Size{ .xs, .sm, .md, .lg }) |s| {
        try std.testing.expectEqual(s.text(), design.text(s));
        try std.testing.expectEqual(s.height(), design.height(s));
    }
}

/// Controls whose words are sized by `Size`: buttons, a tag, a pill, a
/// caption, a callout, a stat, segmented choices, a tab strip, a pager,
/// a header, a legend, a bar list, a sidebar, a form and a grid with
/// nothing in it.
const Sized = struct {
    range: usize = 0,
    tab: usize = 0,
    page: usize = 2,

    fn view(x: *Sized, c: *ui.Context) void {
        const root = ui.div(c).row().sizeFull().gap(10).p(10);
        defer root.end();
        {
            const col = ui.div(c).column().w(200).gap(6);
            defer col.end();
            var sb = controls.sidebar(c, "s", "inbox", .{});
            sb.heading("Mail");
            sb.item("inbox", "Inbox", .{ .count = 3 });
            _ = sb.end();
        }
        const col = ui.div(c).column().gap(6).w(560);
        defer col.end();
        _ = buttons.button(c, "Save", .{});
        labels.tag(c, "+8%", .{});
        controls.pill(c, "LIVE", .{});
        controls.caption(c, "RECENT", .{});
        _ = controls.callout(c, "Snapshots are kept for 30 days.", .{});
        controls.stat(c, "Requests", "12,480", .{ .change = "+8%" });
        _ = controls.segmented(c, &.{ .{ .label = "Day" }, .{ .label = "Week" } }, &x.range, .{});
        _ = controls.tabStrip(c, &.{ .{ .label = "Runs" }, .{ .label = "Failed" } }, &x.tab, .{});
        _ = controls.pager(c, &x.page, 9, .{});
        controls.header(c, .{ .title = "Backups" }).end();
        var l = controls.legend(c, .{});
        l.item(theme.tokens(c).primary, "Read");
        l.end();
        _ = controls.barList(c, &.{.{ .label = "CPU", .value = 64, .value_text = "64%" }}, .{ .max = 100 });
        var f = controls.form(c, .{});
        {
            const r = f.row("Keep", .{ .hint = "How many." });
            ui.div(c).w(40).h(10).end();
            r.end();
        }
        f.end();
        var g = controls.grid(c, &.{.{ .title = "Name" }}, .{ .count = 0, .empty_text = "No files" });
        g.end();
    }
};

/// The size of every text drawn, by its words, in the frame `t` drew last.
fn sizes(t: *ui.Tester, out: *std.StringHashMap(f32)) !void {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| try out.put(tx.str, tx.style.size),
        else => {},
    };
}

test "every control's words take the type scale, so a change to it reaches them all" {
    defer design.setScale(.{});
    var x: Sized = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Sized.view), .{ .width = 800, .height = 900 });
    defer t.deinit();
    t.settle(1);
    var before = std.StringHashMap(f32).init(std.testing.allocator);
    defer before.deinit();
    try sizes(&t, &before);
    // Every step a point and a half larger.
    design.setScale(.{ .text = .{ 12.5, 14, 15.5, 17.5 } });
    t.settle(1);
    var after = std.StringHashMap(f32).init(std.testing.allocator);
    defer after.deinit();
    try sizes(&t, &after);
    var it = before.iterator();
    var checked: usize = 0;
    while (it.next()) |e| {
        // The grid's column titles are the caller's `GridTitleStyle.size`,
        // the grid having no `Size`.
        if (std.mem.eql(u8, e.key_ptr.*, "Name")) continue;
        const now = after.get(e.key_ptr.*) orelse continue;
        checked += 1;
        if (now <= e.value_ptr.*) std.debug.print("\"{s}\" stays at {d}\n", .{ e.key_ptr.*, now });
        try std.testing.expect(now > e.value_ptr.*);
    }
    try std.testing.expect(checked >= 20);
}
