//! A grid's vertical scroll position and the range in view. The list can
//! build more rows on either side than the range we report to the caller.
const std = @import("std");
const ui = @import("nanoui").ui;
const core = @import("core.zig");
const layout = @import("grid_layout.zig");
const Options = @import("grid_options.zig").Options;

pub const Rows = ui.ListRows;

// The loading line can come and go before this box.
const key = "grid-rows";

pub const View = struct {
    measured: bool,
    height: f32,
    offset: f32,
    pitch: f32,
    gap: f32,
    row_height: f32,

    /// Where the keys start with no selection.
    pub fn first(v: View) usize {
        return @intFromFloat(@floor(@max(0, v.offset - v.gap) / v.pitch));
    }

    /// Whole rows for Page Up and Page Down.
    pub fn page(v: View) usize {
        return @max(1, @as(usize, @intFromFloat(v.height / v.pitch)));
    }

    /// Rows to sketch while the grid loads.
    pub fn sketches(v: View) usize {
        return @max(1, @as(usize, @intFromFloat(@ceil(v.height / v.pitch))));
    }

    /// Brings the requested row into view and starts building the list.
    pub fn open(v: View, c: *ui.Context, count: usize, want: ?usize) Range {
        var scroll_to: ?f32 = null;
        if (want) |i| if (i < count) {
            const top = @as(f32, @floatFromInt(i)) * v.pitch;
            const bottom = top + v.pitch + v.gap;
            if (top < v.offset) scroll_to = top else if (bottom > v.offset + v.height) scroll_to = bottom - v.height;
        };
        var shown = v;
        shown.offset = std.math.clamp(scroll_to orelse v.offset, 0, @max(0, v.pitch * @as(f32, @floatFromInt(count)) - v.height));
        ui.key(c, key);
        return .{
            .first = @min(count, shown.first()),
            .last = @min(count, @as(usize, @intFromFloat(@ceil(@max(0, shown.offset + v.height - v.gap) / v.pitch)))),
            .rows = ui.list(c, .{ .count = count, .row_height = v.row_height, .gap = v.gap, .padding = .{ .top = v.gap, .right = layout.scrollbar_gutter }, .scroll_to = scroll_to }),
        };
    }
};

pub const Range = struct { first: usize, last: usize, rows: Rows };

/// Until the first layout, allow a windowful of rows.
pub fn previous(c: *ui.Context, opts: Options) View {
    const k = opts.scale;
    const id = c.peekId(key);
    const rect = core.lastRect(c, id);
    const gap = layout.rowGap(opts);
    const height = layout.rowHeight(opts);
    return .{
        .measured = rect != null,
        .height = if (rect) |r| r.h else c.size.h,
        .offset = ui.scrollOffset(c, id, .y),
        .pitch = (height + gap) * k,
        .gap = gap * k,
        .row_height = height * k,
    };
}

test "a page skips whole rows, while the range includes partial rows and excludes overscan" {
    const T = struct {
        count: usize = 100,
        page: usize = 0,
        sketches: usize = 0,
        first: usize = 0,
        last: usize = 0,
        built_before: bool = false,
        built_after: bool = false,

        fn view(x: *@This(), c: *ui.Context) void {
            const v = previous(c, .{ .count = x.count, .row_height = 14, .gap = 1, .scale = 2 });
            var range = v.open(c, x.count, 50);
            defer range.rows.end();
            x.page = v.page();
            x.sketches = v.sketches();
            x.first = range.first;
            x.last = range.last;
            x.built_before = false;
            x.built_after = false;
            while (range.rows.next()) |i| {
                if (i < range.first) x.built_before = true;
                if (i >= range.last) x.built_after = true;
                ui.div(c).h(v.row_height).end();
            }
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 95 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 3), x.page);
    try std.testing.expectEqual(@as(usize, 4), x.sketches);
    try std.testing.expectEqual(@as(usize, 47), x.first);
    try std.testing.expectEqual(@as(usize, 51), x.last);
    try std.testing.expect(x.built_before and x.built_after);

    // A shorter list clamps the old offset in the same frame.
    x.count = 2;
    t.frame();
    try std.testing.expectEqual(@as(usize, 0), x.first);
    try std.testing.expectEqual(@as(usize, 2), x.last);
}
