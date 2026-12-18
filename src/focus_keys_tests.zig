//! Tests of the choices that take the keyboard (`takeAt`): the swatch,
//! segment, tab or card at the keys as a screen reader hears it, and the
//! keyboard kept as a box before them comes and goes.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const Choice = @import("choices.zig").Choice;
const swatches_mod = @import("swatches.zig");
const segmented = @import("segmented.zig").segmented;
const tabStrip = @import("tab_strip.zig").tabStrip;
const cardChoice = @import("card_choice.zig").cardChoice;
const atFocus = @import("grid_access_tests.zig").atFocus;

/// One of each choice, under a notice that comes and goes, each keyed.
const Choices = struct {
    color: ?usize = null,
    range: usize = 0,
    tab: usize = 1,
    card: usize = 0,
    notice: bool = false,

    const colors = [_]swatches_mod.Swatch{ .{ .color = .hex(0xef4444), .label = "Red" }, .{ .color = .hex(0x3b82f6), .label = "Blue" } };
    const ranges = [_]Choice{ .{ .label = "Day" }, .{ .label = "Week" } };
    const tabs = [_]Choice{ .{ .label = "Open" }, .{ .label = "Closed" }, .{ .label = "All" } };
    const cards = [_][]const u8{ "Light", "Dark" };

    fn view(x: *Choices, c: *ui.Context) void {
        const root = ui.div(c).column().w(400).gap(8);
        defer root.end();
        if (x.notice) ui.text(c, "Offline", .{});
        ui.key(c, "colors");
        _ = swatches_mod.swatches(c, &colors, &x.color, .{ .label = "Accent" });
        ui.key(c, "ranges");
        _ = segmented(c, &ranges, &x.range, .{ .label = "Range" });
        ui.key(c, "tabs");
        _ = tabStrip(c, &tabs, &x.tab, .{ .label = "Pulls" });
        ui.key(c, "cards");
        var cc = cardChoice(c, &cards, &x.card, .{ .cell_width = 100, .label = "Theme" });
        while (cc.next()) |i| ui.text(c, cards[i], .{});
        _ = cc.end();
    }
};

fn start(x: *Choices, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Choices.view), .{ .width = 420, .height = 300 });
    t.settle(1);
}

/// The name and state of the element where the keyboard is.
fn heard(t: *ui.Tester, arena: std.mem.Allocator) ![]const u8 {
    const e = (try atFocus(t, arena)) orelse return "";
    return std.fmt.allocPrint(arena, "{t} {s} {}", .{ e.role, e.label, e.selected });
}

test "a screen reader hears the swatch, segment, tab or card at the keys as Tab arrives and as the arrows move" {
    var x: Choices = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    // None chosen: the first swatch, where the keys start.
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Red false", try heard(&t, a));
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Red true", try heard(&t, a));
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Blue true", try heard(&t, a));
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Day true", try heard(&t, a));
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Week true", try heard(&t, a));
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("tab Closed true", try heard(&t, a));
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("tab All true", try heard(&t, a));
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Light true", try heard(&t, a));
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqualStrings("radio_button Dark true", try heard(&t, a));
}

test "a screen reader's press on the swatch at the keys chooses it" {
    var x: Choices = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.key(.tab);
    t.settle(1);
    t.ctx.input.a11y_press = t.ctx.focusedId();
    t.frame();
    t.ctx.input.a11y_press = 0;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), x.color);
}

test "choices keyed by the caller keep the keyboard as a box before them comes and goes" {
    var x: Choices = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 0), x.color);
    x.notice = true;
    t.settle(1);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 1), x.color);
    t.key(.tab);
    t.settle(1);
    x.notice = false;
    t.settle(1);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.range);
    try std.testing.expectEqualStrings("radio_button Week true", try heard(&t, arena.allocator()));
}
