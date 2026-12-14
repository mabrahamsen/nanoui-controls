//! The grid's tests of groups that fold: a heading's title and detail,
//! its rows stepping in and fading in, the keys, the selection as groups
//! fold, what a screen reader hears, headings open for content, groups of
//! one, a double click on a heading, and its chevron's scale.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const pill_mod = @import("pill.zig");
const g_mod = @import("grid.zig");
const grid = g_mod.grid;
const Column = g_mod.Column;
const Groups = @import("grid_groups.zig").Groups;
const Group = @import("grid_groups.zig").Group;

/// Pull requests by repository: three groups, the last of one.
const Repos = struct {
    open: [3]bool = .{ true, true, true },
    selected: ?usize = null,
    singles: bool = true,
    cells: bool = false,
    /// Headings left open for a tag and a button after their detail.
    content: bool = false,
    pressed: usize = 0,
    start_focused: bool = false,
    started: bool = false,
    opened: usize = 0,

    const columns = [_]Column{
        .{ .title = "Title" },
        .{ .title = "Age", .width = 60, .alignment = .end },
    };
    const names = [_][]const u8{ "alpha", "beta", "gamma" };
    const groups = [_]Group{ .{ .size = 2 }, .{ .size = 3 }, .{ .size = 1 } };

    fn view(x: *Repos, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        if (x.start_focused and !x.started) c.focusNext(false);
        x.started = true;
        const gs = Groups.init(c, &groups, &x.open, .{ .singles = x.singles });
        var g = grid(c, &columns, .{ .count = gs.count(), .groups = gs, .selected = &x.selected });
        while (g.next()) |row| {
            if (row.opened) x.opened += 1;
            switch (gs.at(row.index)) {
                .heading => |h| {
                    const head: g_mod.Heading = .{ .title = names[h.group], .detail = c.print("{d} pulls", .{groups[h.group].size}), .cells = x.cells };
                    if (x.content) {
                        var open = head;
                        open.label = c.print("{s}, 1 new", .{names[h.group]});
                        const box = g.headingOpen(open);
                        pill_mod.pill(c, "1 NEW", .{ .status = .info });
                        ui.key(c, names[h.group]);
                        if (buttons.button(c, "Go", .{ .size = .xs }).clicked) x.pressed += 1;
                        box.end();
                    } else g.heading(head);
                    if (x.cells and g.cellAt(1)) ui.text(c, "total", .{});
                },
                .row => |r| {
                    g.cell();
                    ui.text(c, c.print("{s} {d}", .{ names[r.group], r.index }), .{});
                    g.cell();
                    ui.text(c, "2d", .{});
                },
            }
        }
        g.end();
    }
};

fn start(x: anytype, t: *ui.Tester, view: anytype) !void {
    try t.init(std.testing.allocator, .init(x, view), .{ .width = 400, .height = 400 });
    t.settle(1);
}

test "a group's heading shows its title and detail, its rows step in, and a click folds and opens it" {
    var x: Repos = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    try std.testing.expect(t.hasText("2 pulls"));
    // A row's text lines up with its heading's title, past the chevron.
    try std.testing.expectApproxEqAbs(t.findText("alpha").?.x, t.findText("alpha 0").?.x, 1);
    try std.testing.expect(t.findText("alpha 0").?.x > 20);
    try t.clickText("beta");
    t.settle(1);
    try std.testing.expect(!x.open[1]);
    try std.testing.expect(!t.hasText("beta 0"));
    try std.testing.expectEqual(@as(?usize, 3), x.selected);
    try t.clickText("beta");
    t.settle(1);
    try std.testing.expect(x.open[1]);
    try std.testing.expect(t.hasText("beta 2"));
}

test "a group's rows fade in as it opens, and at once with reduced motion" {
    var x: Repos = .{ .open = .{ false, true, true } };
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    try t.clickText("alpha");
    t.frame();
    t.frame();
    var faint: usize = 0;
    for (t.ctx.nodes.items) |n| if (n.style.opacity < 1) {
        faint += 1;
    };
    try std.testing.expect(faint >= 2);
    t.settle(1);
    for (t.ctx.nodes.items) |n| try std.testing.expectEqual(@as(f32, 1), n.style.opacity);
    t.ctx.reduced_motion = true;
    try t.clickText("alpha");
    t.settle(1);
    try t.clickText("alpha");
    t.frame();
    for (t.ctx.nodes.items) |n| try std.testing.expectEqual(@as(f32, 1), n.style.opacity);
}

test "the keys fold and open groups, and move between a heading and its rows" {
    var x: Repos = .{ .start_focused = true };
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    t.key(.down);
    try std.testing.expectEqual(@as(?usize, 0), x.selected);
    // Right on an open heading goes to its first row; Left back to it.
    t.key(.right);
    try std.testing.expectEqual(@as(?usize, 1), x.selected);
    t.key(.left);
    try std.testing.expectEqual(@as(?usize, 0), x.selected);
    // Left folds it, Right opens it.
    t.key(.left);
    t.settle(1);
    try std.testing.expect(!x.open[0]);
    t.key(.right);
    t.settle(1);
    try std.testing.expect(x.open[0]);
    // Up and Down pass folded rows.
    t.key(.left);
    t.settle(1);
    t.key(.down);
    try std.testing.expectEqual(@as(?usize, 1), x.selected);
    // Enter and Space fold and open a heading, and don't open it as a row.
    t.key(.enter);
    t.settle(1);
    try std.testing.expect(!x.open[1]);
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(x.open[1]);
    try std.testing.expectEqual(@as(usize, 0), x.opened);
    // Enter on a row opens it.
    t.key(.down);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.opened);
}

test "the selection stays on its row as groups above it fold, and goes to its heading when folded away" {
    var x: Repos = .{ .selected = 8 };
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    // gamma 0, after alpha (3 rows) and beta (4).
    x.open[0] = false;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 6), x.selected);
    x.open[0] = true;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 8), x.selected);
    x.open[2] = false;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 7), x.selected);
    // A selection the caller moves stays where it put it.
    x.selected = 2;
    t.settle(1);
    try std.testing.expectEqual(@as(?usize, 2), x.selected);
}

test "a screen reader hears a heading with its detail and whether it is open" {
    var x: Repos = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var found = false;
    for (list.items) |e| if (std.mem.eql(u8, e.label, "alpha, 2 pulls")) {
        found = true;
        try std.testing.expectEqualStrings("expanded", e.value);
    };
    try std.testing.expect(found);
}

test "a heading left open shows the caller's content after its detail, says its label, and folds on a click on it" {
    for ([_]bool{ false, true }) |in_cells| {
        var x: Repos = .{ .content = true, .cells = in_cells };
        var t: ui.Tester = undefined;
        try start(&x, &t, Repos.view);
        defer t.deinit();
        const detail = t.findText("2 pulls").?;
        const tag = t.findText("1 NEW").?;
        try std.testing.expect(tag.x > detail.x + detail.w);
        try std.testing.expectApproxEqAbs(detail.y + detail.h / 2, tag.y + tag.h / 2, 1.5);
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        var list: std.ArrayList(ui.access.Element) = .empty;
        try ui.access.tree(&t.ctx, arena.allocator(), &list);
        var found = false;
        for (list.items) |e| found = found or std.mem.eql(u8, e.label, "alpha, 1 new");
        try std.testing.expect(found);
        // A click on the tag folds the group; one on the button is the
        // button's.
        try t.clickText("1 NEW");
        t.settle(1);
        try std.testing.expect(!x.open[0]);
        try t.clickText("Go");
        t.settle(1);
        try std.testing.expect(!x.open[0]);
        try std.testing.expectEqual(@as(usize, 1), x.pressed);
    }
}

test "without singles, a group of one shows its row alone; a heading can fill cells" {
    var x: Repos = .{ .singles = false, .cells = true };
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    try std.testing.expect(t.hasText("gamma 0"));
    try std.testing.expect(!t.hasText("gamma"));
    try std.testing.expect(t.hasText("total"));
    // The total sits in the Age column, at its end.
    try std.testing.expectApproxEqAbs(t.findText("Age").?.x + t.findText("Age").?.w, t.findText("total").?.x + t.findText("total").?.w, 1);
}

test "a double click on a heading folds it once, not back open" {
    var x: Repos = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Repos.view);
    defer t.deinit();
    const r = t.findText("beta").?;
    t.doubleClick(r.x + 2, r.y + r.h / 2);
    t.settle(1);
    try std.testing.expect(!x.open[1]);
}

test "a heading's chevron follows the grid's scale" {
    const T = struct {
        open: [1]bool = .{true},
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            const gs = Groups.init(c, &.{.{ .size = 1 }}, &x.open, .{});
            var g = grid(c, &Repos.columns, .{ .count = gs.count(), .groups = gs, .scale = 2 });
            while (g.next()) |row| switch (gs.at(row.index)) {
                .heading => g.heading(.{ .title = "alpha" }),
                .row => {
                    g.cell();
                    ui.text(c, "a", .{});
                },
            };
            g.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var size: f32 = 0;
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .icon => |ic| size = ic.size,
        else => {},
    };
    try std.testing.expectEqual(@as(f32, 19), size);
}
