//! The bars' tests of a history longer than the slots: the newest
//! readings show, as `trend` and `line` show them.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const bars = @import("bars.zig").bars;

test "with more readings than slots, the slots show the newest, numbered from the oldest reading" {
    const T = struct {
        slots: [4]?usize = @splat(null),
        built: usize = 0,
        current: ?usize = null,

        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(200).p(10);
            defer root.end();
            var b = bars(c, .{ .count = 3, .readings = 7, .height = .{ .px = 100 }, .interactive = true });
            x.current = b.current_reading;
            x.built = 0;
            while (b.next()) |slot| {
                x.slots[x.built] = slot.reading;
                x.built += 1;
                slot.bar(&.{.{ .value = 0.5, .color = ui.Color.hex(0x3366ff) }});
            }
            b.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 3), x.built);
    try std.testing.expectEqualSlices(?usize, &.{ 4, 5, 6 }, x.slots[0..3]);
    // End goes to the newest, and Home to the oldest shown.
    t.ctx.focusCycle(false);
    t.settle(1);
    t.key(.end);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 6), x.current);
    t.key(.home);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 4), x.current);
}

test "the current slot and the reading in it: 3 readings in 5 slots, and 8" {
    const T = struct {
        readings: usize = 3,
        slot: ?usize = null,
        reading: ?usize = null,
        current: ?usize = null,

        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(200).p(10);
            defer root.end();
            var b = bars(c, .{ .count = 5, .readings = x.readings, .height = .{ .px = 100 }, .interactive = true });
            x.slot = b.current_slot;
            x.reading = b.current_reading;
            x.current = b.current;
            while (b.next()) |slot| slot.bar(&.{.{ .value = 0.5, .color = ui.Color.hex(0x3366ff) }});
            b.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 200 });
    defer t.deinit();
    t.settle(1);
    t.ctx.focusCycle(false);
    t.settle(1);
    t.key(.home);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 2), x.slot);
    try std.testing.expectEqual(@as(?usize, 0), x.reading);
    // Deprecated: the reading, with `readings`.
    try std.testing.expectEqual(x.reading, x.current);
    x.readings = 8;
    t.settle(1);
    t.key(.home);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), x.slot);
    try std.testing.expectEqual(@as(?usize, 3), x.reading);
}
