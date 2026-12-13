//! Tests of a failed request with a Retry, built from the public parts: a
//! callout left open, the controls' button in it, a hint on the button
//! while it can't be used, and a spinner while a request is out.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const controls = @import("controls.zig");

const Failed = struct {
    refreshing: bool = false,
    shown: bool = true,
    retries: usize = 0,

    fn view(x: *Failed, c: *ui.Context) void {
        const root = ui.div(c).column().w(360).p(8).gap(8);
        defer root.end();
        if (!x.shown) return;
        var notice = controls.calloutOpen(c, "Couldn't refresh.", .{ .status = .danger, .closable = true, .announce = false });
        const retry = controls.button(c, "Retry", .{ .disabled = x.refreshing });
        controls.hint(c, retry, if (x.refreshing) "Refreshing already" else "", .{});
        if (x.refreshing) controls.spinner(c, .{ .label = "Refreshing" });
        const dismissed = notice.end();
        if (dismissed) x.shown = false;
        if (retry.clicked) {
            x.retries += 1;
            x.refreshing = true;
        }
    }
};

fn elements(t: *ui.Tester, arena: std.mem.Allocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    return list.items;
}

fn find(list: []const ui.access.Element, label: []const u8) ?ui.access.Element {
    for (list) |e| if (std.mem.eql(u8, e.label, label)) return e;
    return null;
}

test "Tab reaches Retry, then Close; Enter on Retry retries once, and a disabled Retry explains itself before the pointer comes" {
    var x: Failed = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Failed.view), .{ .width = 400, .height = 200 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.retries);
    // Refreshing: Retry is disabled and takes no key or click, and a
    // screen reader hears why, with the spinner.
    t.key(.enter);
    t.settle(1);
    try t.clickText("Retry");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.retries);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    const retry = find(list, "Retry").?;
    try std.testing.expect(!retry.enabled);
    try std.testing.expectEqualStrings("Refreshing already", retry.hint);
    try std.testing.expect(find(list, "Refreshing") != null);
    // The hint shows on hover, once the pointer rests.
    const r = t.findText("Retry").?;
    t.moveTo(r.x + 2, r.y + r.h / 2);
    t.advance(0.8);
    t.settle(1);
    try std.testing.expect(t.hasText("Refreshing already"));
}

test "Close dismisses only, and the keyboard goes back to a stop that is still there" {
    var x: Failed = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Failed.view), .{ .width = 400, .height = 200 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.key(.tab);
    t.settle(1);
    t.key(.enter);
    t.settle(1);
    try std.testing.expect(!x.shown);
    try std.testing.expectEqual(@as(usize, 0), x.retries);
    try std.testing.expect(t.ctx.focus == 0 or @import("core.zig").wasStop(&t.ctx, t.ctx.focus));
}

test "an icon button's name is its label, else its tooltip, never its symbol" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const row = ui.div(c).row().gap(4);
            defer row.end();
            _ = controls.iconButton(c, "arrow.clockwise", .{ .label = "Reload" });
            _ = controls.iconButton(c, "trash", .{ .tooltip = "Delete" });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 60 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    try std.testing.expect(find(list, "Reload") != null);
    try std.testing.expect(find(list, "Delete") != null);
}
