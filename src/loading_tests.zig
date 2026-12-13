const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const loading = @import("loading.zig");

const Page = struct {
    field: ui.TextBuffer = .{},
    with_field: bool = false,
    fn view(p: *Page, c: *ui.Context) void {
        const root = ui.div(c).column().p(8).gap(8);
        defer root.end();
        if (p.with_field) _ = ui.textField(c, &p.field, .{ .width = .{ .px = 120 } });
        loading.spinner(c, .{ .size = 14 });
        loading.skeleton(c, .{ .height = 12 });
    }
};

fn spun(t: *ui.Tester) f32 {
    for (t.ctx.nodes.items) |n| if (n.style.spin != 0) return n.style.spin;
    return 0;
}

fn pulsed(t: *ui.Tester) bool {
    for (t.ctx.nodes.items) |n| if (n.style.pulse != null) return true;
    return false;
}

test "a spinner and a placeholder move on the GPU, without building the view again" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(spun(&t) > 0);
    try std.testing.expect(pulsed(&t));
    try std.testing.expect(!t.ctx.animating);
    try std.testing.expect(t.ctx.frame_in == null);
}

test "under Reduce Motion a spinner and a placeholder hold still" {
    var p: Page = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.ctx.reduce_motion = true;
    t.settle(1);
    try std.testing.expectEqual(@as(f32, 0), spun(&t));
    try std.testing.expect(!pulsed(&t));
}

test "a spinner beside a blinking caret turns a dot at a time, on frames it asks for" {
    var p: Page = .{ .with_field = true };
    defer p.field.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Page.view), .{ .width = 200, .height = 100 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(t.ctx.focus_is_text);
    const next = t.ctx.frame_in orelse return error.TestExpectedFrame;
    try std.testing.expect(next <= 1.0 / 10.0 + 0.03);
}

test "a bar not knowing how far along it is runs while shown, and stands lit in its middle under Reduce Motion" {
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            loading.progress(c, null, .{ .width = .{ .px = 100 } });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 40 });
    defer t.deinit();
    t.frame();
    try std.testing.expect(t.ctx.animating);
    t.ctx.reduce_motion = true;
    t.settle(1);
    try std.testing.expect(!t.ctx.animating);
}
