//! The checkbox's and the switch's tests: turned by a click and the keys,
//! mixed, disabled, named, and seen against what is behind them.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const checkbox_mod = @import("checkbox.zig");
const checkbox = checkbox_mod.checkbox;
const toggle = checkbox_mod.toggle;
const focus = @import("focus.zig");
const form = @import("form.zig").form;
const parts = @import("parts.zig");
const shape = @import("shape.zig");
const theme = @import("theme.zig");

/// A checkbox over a switch, each counting its turns.
const Two = struct {
    hidden: bool = false,
    wifi: bool = true,
    turned: [2]usize = .{ 0, 0 },
    box: checkbox_mod.Options = .{},
    sw: checkbox_mod.ToggleOptions = .{},
    still: bool = false,

    fn view(x: *Two, c: *ui.Context) void {
        c.reduced_motion = x.still;
        const root = ui.div(c).column().p(12).itemsStart();
        defer root.end();
        if (checkbox(c, "Hidden files", &x.hidden, x.box)) x.turned[0] += 1;
        if (toggle(c, "Wi-Fi", &x.wifi, x.sw)) x.turned[1] += 1;
    }
};

fn start(x: *Two, t: *ui.Tester, th: ui.Theme) !void {
    try t.init(std.testing.allocator, .init(x, Two.view), .{ .width = 300, .height = 160, .theme = th });
    t.settle(1);
}

fn element(t: *ui.Tester, arena: std.mem.Allocator, role: ui.access.Role) !ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    for (list.items) |e| if (e.role == role) return e;
    return error.NotHeard;
}

test "a checkbox and a switch turn by a click on the title or the mark, and by Space and Enter from Tab" {
    var x: Two = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    try t.clickText("Hidden files");
    try t.clickText("Wi-Fi");
    t.settle(1);
    try std.testing.expect(x.hidden and !x.wifi);
    const title = t.findText("Hidden files").?;
    t.click(title.x - 14, title.y + title.h / 2);
    t.settle(1);
    try std.testing.expect(!x.hidden);
    t.ctx.focusId(0);
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    t.key(.tab);
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(x.hidden and x.wifi);
    try std.testing.expectEqual([2]usize{ 3, 2 }, x.turned);
}

test "enabling a checkbox or switch with the pointer held down does not turn it on release" {
    for ([_][]const u8{ "Hidden files", "Wi-Fi" }, 0..) |name, i| {
        var x: Two = .{ .box = .{ .disabled = true }, .sw = .{ .disabled = true } };
        var t: ui.Tester = undefined;
        try start(&x, &t, .light);
        defer t.deinit();
        const r = t.findText(name).?;
        t.down(r.x + 2, r.y + r.h / 2);
        x.box.disabled = false;
        x.sw.disabled = false;
        t.frame();
        t.up();
        try std.testing.expect(!x.hidden and x.wifi);
        try std.testing.expectEqual(@as(usize, 0), x.turned[i]);
        try t.clickText(name);
        try std.testing.expectEqual(@as(usize, 1), x.turned[i]);
    }
}

test "a click leaves the keyboard where it was with .keyboard" {
    focus.setRingShows(.keyboard);
    defer focus.setRingShows(.focused);
    var x: Two = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    t.key(.tab);
    const first = t.ctx.focusedId();
    try t.clickText("Wi-Fi");
    t.settle(1);
    try std.testing.expect(!x.wifi);
    try std.testing.expectEqual(first, t.ctx.focusedId());
}

test "a mixed checkbox is heard as mixed, neither on nor off, and goes on, whatever its value was" {
    for ([_]bool{ false, true }) |was| {
        var x: Two = .{ .hidden = was, .box = .{ .mixed = true } };
        var t: ui.Tester = undefined;
        try start(&x, &t, .light);
        defer t.deinit();
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const e = try element(&t, arena.allocator(), .checkbox);
        try std.testing.expectEqualStrings("mixed", e.value);
        try std.testing.expect(!e.selected);
        for (t.ctx.nodes.items) |n| try std.testing.expect(n.content != .icon);
        try t.clickText("Hidden files");
        x.box.mixed = false;
        t.settle(1);
        try std.testing.expect(x.hidden);
        try std.testing.expectEqual(1, x.turned[0]);
        const then = try element(&t, arena.allocator(), .checkbox);
        try std.testing.expectEqualStrings("", then.value);
        try std.testing.expect(then.selected);
    }
}

test "disabled, neither turns nor takes Tab, keeps its value, is dimmed, and says why under the pointer and to a screen reader" {
    var x: Two = .{ .hidden = true, .box = .{ .disabled = true, .tooltip = "Set by your organization" }, .sw = .{ .disabled = true, .tooltip = "No radio" } };
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    try t.clickText("Hidden files");
    try t.clickText("Wi-Fi");
    t.settle(1);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expect(x.hidden and x.wifi);
    try std.testing.expectEqual([2]usize{ 0, 0 }, x.turned);
    try std.testing.expectEqual(0, @import("core.zig").stops(&t.ctx).len);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const box = try element(&t, arena.allocator(), .checkbox);
    try std.testing.expect(!box.enabled and box.selected);
    try std.testing.expectEqualStrings("Set by your organization", box.hint);
    try std.testing.expectEqualStrings("No radio", (try element(&t, arena.allocator(), .switch_toggle)).hint);
    var dimmed: usize = 0;
    for (t.ctx.nodes.items) |n| if (n.style.opacity == focus.dimmed) {
        dimmed += 1;
    };
    try std.testing.expectEqual(2, dimmed);
    const r = t.findText("Hidden files").?;
    t.moveTo(r.x + 4, r.y + 4);
    t.advance(0.7);
    try std.testing.expect(t.hasText("Set by your organization"));
}

test "a tooltip shows at the keyboard too" {
    var x: Two = .{ .box = .{ .tooltip = "Names that start with a dot" } };
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    t.key(.tab);
    try std.testing.expect(!t.hasText("Names that start with a dot"));
    t.advance(0.7);
    try std.testing.expect(t.hasText("Names that start with a dot"));
}

/// A form's rows of a checkbox and a switch without titles.
const Rows = struct {
    on: bool = true,
    disabled: bool = false,
    fn view(x: *Rows, c: *ui.Context) void {
        const root = ui.div(c).column().w(400);
        defer root.end();
        var f = form(c, .{});
        {
            const r = f.row("Back up", .{ .info = "Every hour.", .disabled = x.disabled });
            _ = checkbox(c, "", &x.on, .{ .disabled = x.disabled });
            r.end();
        }
        {
            const r = f.row("Notify", .{ .err = "Notifications are off." });
            _ = toggle(c, "", &x.on, .{ .disabled = x.disabled, .tooltip = "When a backup ends" });
            r.end();
        }
        f.end();
    }
};

test "without a title, a form's row names it, on or off, and its hint takes the row's error; a label names one anywhere" {
    for ([_]bool{ true, false }) |on| {
        var x: Rows = .{ .on = on, .disabled = !on };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, Rows.view), .{ .width = 420, .height = 200 });
        defer t.deinit();
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const box = try element(&t, arena.allocator(), .checkbox);
        try std.testing.expectEqualStrings("Back up", box.label);
        try std.testing.expectEqualStrings("Every hour.", box.hint);
        try std.testing.expectEqual(on, box.enabled);
        const sw = try element(&t, arena.allocator(), .switch_toggle);
        try std.testing.expectEqualStrings("Notify", sw.label);
        try std.testing.expectEqualStrings("Notifications are off., When a backup ends", sw.hint);
    }
    var x: Two = .{ .box = .{ .label = "Back up hidden files" } };
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    try std.testing.expectEqualStrings("Back up hidden files", (try element(&t, arena.allocator(), .checkbox)).label);
}

const Node = std.meta.Elem(@FieldType(@FieldType(ui.Context, "nodes"), "items"));

/// The boxes drawn with an edge, the checkbox's first, then the switch's.
fn edged(t: *ui.Tester) [2]Node {
    var out: [2]Node = undefined;
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.border != null and n < 2) {
        out[n] = node;
        n += 1;
    };
    std.debug.assert(n == 2);
    return out;
}

test "the edge, the ✓ and the knob show at 3 to 1, on and off, at rest and under the pointer, in light, dark and accents of the app's" {
    var pale = ui.Theme.light;
    pale.accent = .hex(0xffe066);
    pale.accent_text = .black;
    var deep = ui.Theme.dark_theme;
    deep.accent = .hex(0x1a2a6c);
    deep.accent_text = .white;
    for ([_]ui.Theme{ .light, .dark_theme, pale, deep }, 0..) |th, i| for ([_]bool{ false, true }) |on| for ([_]bool{ false, true }) |hovered| {
        errdefer std.debug.print("theme {d}, on {}, hovered {}\n", .{ i, on, hovered });
        var x: Two = .{ .hidden = on, .wifi = on };
        var t: ui.Tester = undefined;
        try start(&x, &t, th);
        defer t.deinit();
        for ([_][]const u8{ "Hidden files", "Wi-Fi" }, 0..) |title, which| {
            if (hovered) {
                const r = t.findText(title).?;
                t.moveTo(r.x + 4, r.y + 4);
                t.settle(2);
            }
            const box = edged(&t)[which];
            const tk = theme.tokens(&t.ctx);
            for ([_]ui.Color{ tk.background, tk.surface }) |under| try std.testing.expect(parts.contrast(box.style.border.?, under) >= 2.98);
            const inside = if (box.first_child == std.math.maxInt(u32)) null else t.ctx.nodes.items[box.first_child];
            if (inside) |in| {
                const col = if (in.content == .icon) in.content.icon.color else in.style.background.?;
                try std.testing.expect(parts.contrast(col, box.style.background.?) >= 2.98);
            } else try std.testing.expect(which == 0 and !on);
        }
    };
}

test "the ring goes round the mark, moves nothing, and shows for the keyboard alone" {
    var x: Two = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, .light);
    defer t.deinit();
    const before = edged(&t);
    const title = t.findText("Hidden files").?;
    t.key(.tab);
    t.settle(1);
    const ring = theme.tokens(&t.ctx).primary.alpha(@import("design.zig").wash.ring);
    var rings: usize = 0;
    for (t.ctx.nodes.items) |n| if (n.style.border) |b| if (std.meta.eql(b, ring)) {
        rings += 1;
        try std.testing.expect(n.rect.x < before[0].rect.x and n.rect.x + n.rect.w > before[0].rect.x + before[0].rect.w);
        try std.testing.expect(n.rect.x + n.rect.w <= title.x);
        try std.testing.expectApproxEqAbs(before[0].rect.y + before[0].rect.h / 2, n.rect.y + n.rect.h / 2, 0.01);
    };
    try std.testing.expectEqual(1, rings);
    try std.testing.expectEqual(before[0].rect, edged(&t)[0].rect);
    try std.testing.expectEqual(title, t.findText("Hidden files").?);
}

test "a size and a scale size it, as tall as a control, and corners follow the shape, the knob staying round" {
    defer shape.setShape(.{});
    const design = @import("design.zig");
    for (std.enums.values(theme.Size)) |size| for ([_]f32{ 1, 1.5 }) |k| {
        var x: Two = .{ .box = .{ .size = size, .scale = k }, .sw = .{ .size = size, .scale = k } };
        var t: ui.Tester = undefined;
        try start(&x, &t, .light);
        defer t.deinit();
        const e = edged(&t);
        for (e) |n| {
            const row = t.ctx.nodes.items[t.ctx.nodes.items[n.parent].parent];
            try std.testing.expectApproxEqAbs(design.height(size) * k, row.rect.h, 0.01);
            try std.testing.expect(n.rect.h < row.rect.h);
            try std.testing.expectApproxEqAbs(row.rect.y + row.rect.h / 2, n.rect.y + n.rect.h / 2, 0.51);
        }
        try std.testing.expectApproxEqAbs(@round(design.text(size) * 1.3) * k, e[0].rect.w, 0.01);
        shape.setShape(.{ .corner = 0, .capsule = .corners });
        t.settle(1);
        for (edged(&t)) |n| try std.testing.expectEqual(0, n.style.radius);
        const knob = t.ctx.nodes.items[edged(&t)[1].first_child];
        try std.testing.expect(knob.style.radius >= knob.rect.w / 2);
        shape.setShape(.{});
    };
}

test "turned, the knob slides across, and with reduced motion is there at once" {
    for ([_]bool{ false, true }) |still| {
        var x: Two = .{ .still = still };
        var t: ui.Tester = undefined;
        try start(&x, &t, .light);
        defer t.deinit();
        const Knob = struct {
            fn at(tt: *ui.Tester) f32 {
                const track = edged(tt)[1];
                return tt.ctx.nodes.items[track.first_child].rect.x - track.rect.x;
            }
        };
        const from = Knob.at(&t);
        x.wifi = false;
        t.frame();
        const mid = Knob.at(&t);
        t.settle(2);
        const to = Knob.at(&t);
        try std.testing.expect(to < from - 8);
        if (still) try std.testing.expectEqual(to, mid) else try std.testing.expect(mid > to and mid < from);
    }
}
