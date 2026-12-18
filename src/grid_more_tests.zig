//! The grid's tests of columns that hide by the grid's width, fitting a
//! column that grows, two-line cells, cards, a grid in a card, no titles,
//! Backspace and Escape, a selection past `max_rows`, and its titles to a
//! screen reader.
const std = @import("std");
const builtin = @import("builtin");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const g_mod = @import("grid.zig");
const grid = g_mod.grid;
const Column = g_mod.Column;
const Surface = @import("surface.zig").Surface;

fn start(x: anytype, t: *ui.Tester, view: anytype) !void {
    try t.init(std.testing.allocator, .init(x, view), .{ .width = 400, .height = 400 });
    t.settle(1);
}

/// A grid beside a pane the caller widens, its third column hiding when
/// the grid is narrow; under a bar, in a column of a set height.
const Beside = struct {
    pane: f32 = 100,
    hidden_cells: usize = 0,
    box: u32 = 0,

    const columns = [_]Column{
        .{ .title = "Name" },
        .{ .title = "Size", .width = 80 },
        .{ .title = "Kind", .width = 80, .min_grid_width = 400 },
    };

    fn view(x: *Beside, c: *ui.Context) void {
        const root = ui.div(c).column().w(800).h(300);
        defer root.end();
        ui.div(c).wFull().h(50).end();
        // A row that grows, a pane and the grid side by side, nothing
        // telling it how short it may be.
        const row = ui.div(c).row().wFull().grow();
        defer row.end();
        ui.div(c).w(x.pane).hFull().end();
        const col = ui.div(c).column().w(0).grow().hFull();
        defer col.end();
        var g = grid(c, &columns, .{ .count = 100 });
        x.box = g.box.index;
        while (g.next()) |r| {
            for (0..3) |i| if (g.cellAt(i)) {
                ui.text(c, c.print("{d}-{d}", .{ r.index, i }), .{});
            } else {
                x.hidden_cells += 1;
            };
        }
        g.end();
    }
};

test "a column hides when the grid is narrow, though the window is wide" {
    var x: Beside = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Beside.view), .{ .width = 800, .height = 300 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(t.hasText("Kind"));
    try std.testing.expect(t.hasText("0-2"));
    x.pane = 500;
    t.frame();
    t.settle(1);
    try std.testing.expect(!t.hasText("Kind"));
    try std.testing.expect(!t.hasText("0-2"));
    try std.testing.expect(x.hidden_cells > 0);
    x.pane = 100;
    t.frame();
    t.settle(1);
    try std.testing.expect(t.hasText("Kind"));
}

/// A grid under a bar, in a column of a set height, and nothing else
/// telling it how short it may be.
const Under = struct {
    box: u32 = 0,

    fn view(x: *Under, c: *ui.Context) void {
        const root = ui.div(c).column().w(400).h(300);
        defer root.end();
        // A pane that grows, as an app's are, around a bar and the grid.
        const pane = ui.div(c).column().wFull().grow();
        defer pane.end();
        ui.div(c).wFull().h(50).end();
        var g = grid(c, &Beside.columns, .{ .count = 100 });
        x.box = g.box.index;
        while (g.next()) |r| if (g.cellAt(0)) ui.text(c, c.print("{d}-0", .{r.index}), .{});
        g.end();
    }
};

test "a grid in a column that grows takes the room left, and scrolls" {
    var x: Under = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Under.view), .{ .width = 400, .height = 400 });
    defer t.deinit();
    t.settle(1);
    const r = t.ctx.rects.get(t.ctx.node(x.box).id).?;
    // Under the bar, to the bottom of the column.
    try std.testing.expectApproxEqAbs(@as(f32, 250), r.h, 1);
    try std.testing.expect(!t.hasText("99-0"));
}

test "a grid in a row that grows, beside a pane, takes the room left, and scrolls" {
    var x: Beside = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Beside.view), .{ .width = 800, .height = 300 });
    defer t.deinit();
    t.settle(1);
    const r = t.ctx.rects.get(t.ctx.node(x.box).id).?;
    try std.testing.expectApproxEqAbs(@as(f32, 250), r.h, 1);
    try std.testing.expect(!t.hasText("99-0"));
}

/// Runs as cards or two-line rows, with a status, keys and no titles.
const Runs = struct {
    cards: bool = false,
    two: bool = false,
    two_lines: g_mod.TwoLines = .{},
    card: ?Surface = null,
    header: bool = true,
    selected: ?usize = 0,
    backs: usize = 0,
    escapes: usize = 0,

    const columns = [_]Column{
        .{ .title = "Run", .width = 140 },
        .{ .title = "Took", .width = 60, .alignment = .end },
    };

    fn view(x: *Runs, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        if (c.frame == 0) c.focusNext(false);
        var g = grid(c, &columns, .{ .count = 3, .row_style = if (x.cards) .cards else .plain, .lines_per_row = if (x.two) 2 else 1, .header = x.header, .selected = &x.selected, .card = x.card });
        if (g.back) x.backs += 1;
        if (g.escaped) x.escapes += 1;
        while (g.next()) |row| {
            if (row.index == 1) row.status(.danger);
            g.cell();
            if (x.two) {
                g.twoLines(c.print("build {d}", .{row.index}), "main · a long branch name that runs on", x.two_lines);
            } else ui.text(c, c.print("build {d}", .{row.index}), .{});
            g.cell();
            ui.text(c, "2m", .{});
        }
        g.end();
    }
};

test "cards have room between them, the selected one in the accent, and a status tints a border" {
    var x: Runs = .{ .cards = true };
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    try std.testing.expectApproxEqAbs(@as(f32, 28 + 6), t.findText("build 1").?.y - t.findText("build 0").?.y, 0.5);
    var danger = false;
    var accent = false;
    for (t.ctx.nodes.items) |n| if (n.style.border) |b| {
        if (std.meta.eql(b, theme.statusColor(tk, .danger))) danger = true;
        if (std.meta.eql(b, tk.primary)) accent = true;
    };
    try std.testing.expect(danger and accent);
}

test "a card at the keys keeps its ring over its status, and is edged in the status once the keys move on" {
    var x: Runs = .{ .cards = true, .selected = 1 };
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    t.key(.tab);
    t.settle(1);
    const tk = theme.tokens(&t.ctx);
    const danger = theme.statusColor(tk, .danger);
    const ring = @import("focus.zig").ringIn(&t.ctx, tk.primary);
    // The borders of the cards, in order.
    const Borders = struct {
        fn of(tt: *ui.Tester, out: *[3]ui.Color) void {
            var n: usize = 0;
            for (tt.ctx.nodes.items) |node| if (node.style.border) |b| if (n < 3) {
                out[n] = b;
                n += 1;
            };
        }
    };
    var b: [3]ui.Color = undefined;
    Borders.of(&t, &b);
    try std.testing.expectEqual(ring, b[1]);
    t.key(.down);
    t.settle(1);
    Borders.of(&t, &b);
    try std.testing.expectEqual(danger, b[1]);
    try std.testing.expectEqual(ring, b[2]);
}

test "a status on a plain row is a bar at its leading edge" {
    var x: Runs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    const danger = theme.statusColor(theme.tokens(&t.ctx), .danger);
    var bars: usize = 0;
    for (t.ctx.nodes.items) |n| if (n.style.background) |b| if (std.meta.eql(b, danger) and n.style.width == .px and n.style.width.px == 3) {
        bars += 1;
    };
    try std.testing.expectEqual(@as(usize, 1), bars);
}

test "two-line cells take taller rows, and show whole in a tooltip when cut off" {
    var x: Runs = .{ .two = true };
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    try std.testing.expectApproxEqAbs(@as(f32, 28 + 16 + 2), t.findText("build 1").?.y - t.findText("build 0").?.y, 0.5);
    try std.testing.expect(startsWith(&t, "main").?.y > t.findText("build 0").?.y);
    // Cut off where it is drawn, its whole text shows only in the tooltip.
    try std.testing.expectEqual(@as(usize, 0), containing(&t, "runs on"));
    try t.hoverText("build 0");
    t.advance(2);
    try std.testing.expectEqual(@as(usize, 1), containing(&t, "runs on"));
}

/// The style of the first text that starts with `prefix`.
fn styleOf(t: *ui.Tester, prefix: []const u8) ?ui.TextStyle {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| if (std.mem.startsWith(u8, tx.str, prefix)) return tx.style,
        else => {},
    };
    return null;
}

test "two lines take the caller's weight and font for the title, the detail's size, and the gap" {
    var x: Runs = .{ .two = true };
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    // As before: a regular title, the detail a point and a half under it.
    try std.testing.expectEqual(ui.Weight.regular, styleOf(&t, "build 0").?.weight);
    try std.testing.expectEqual(@as(f32, 11.5), styleOf(&t, "main").?.size);
    x.two_lines = .{ .size = 12, .weight = .semibold, .mono = true, .detail_size = 10, .gap = 3 };
    t.settle(1);
    const title = styleOf(&t, "build 0").?;
    try std.testing.expectEqual(ui.Weight.semibold, title.weight);
    try std.testing.expect(title.mono and title.size == 12);
    try std.testing.expectEqual(@as(f32, 10), styleOf(&t, "main").?.size);
    const title_h = t.findText("build 0").?.h;
    try std.testing.expectApproxEqAbs(title_h + 3, startsWith(&t, "main").?.y - t.findText("build 0").?.y, 0.5);
}

/// The box round the grid: the theme's surface with its border.
fn cardRect(t: *ui.Tester) ?ui.Rect {
    const tk = theme.tokens(&t.ctx);
    for (t.ctx.nodes.items) |n| if (n.style.background) |bg| if (n.style.border) |b| if (std.meta.eql(bg, tk.surface) and std.meta.eql(b, tk.border)) {
        return t.ctx.rects.get(n.id);
    };
    return null;
}

test "a grid in a card has its header and rows inside the card's padding" {
    var x: Runs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    try std.testing.expect(cardRect(&t) == null);
    const plain = t.findText("Run").?.x;
    x.card = .{};
    t.settle(2);
    const card = cardRect(&t).?;
    try std.testing.expectApproxEqAbs(plain + 4, t.findText("Run").?.x, 0.5);
    try std.testing.expect(t.findText("Run").?.y >= card.y + 4);
    // The rows are in it, and the card fills the room as the grid did.
    const last = t.findText("build 2").?;
    try std.testing.expect(last.y + last.h <= card.y + card.h);
    try std.testing.expectApproxEqAbs(@as(f32, 400), card.h, 1);
    // The caller's padding, and its fill.
    x.card = .{ .px = 12, .fill = .hex(0x223344) };
    t.settle(2);
    try std.testing.expectApproxEqAbs(plain + 12, t.findText("Run").?.x, 0.5);
}

/// How many texts hold `part`.
fn containing(t: *ui.Tester, part: []const u8) usize {
    var n: usize = 0;
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .text => |tx| if (std.mem.indexOf(u8, tx.str, part) != null) {
            n += 1;
        },
        else => {},
    };
    return n;
}

/// The first text that starts with `prefix`, cut short or not.
fn startsWith(t: *ui.Tester, prefix: []const u8) ?ui.Rect {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| if (std.mem.startsWith(u8, tx.str, prefix)) return n.rect,
        else => {},
    };
    return null;
}

test "without titles, the grid starts with its rows" {
    var x: Runs = .{ .header = false };
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    try std.testing.expect(!t.hasText("Run"));
    try std.testing.expect(t.findText("build 0").?.y < 20);
}

test "Backspace and Cmd+Up go back, and Escape is reported, while the grid has the keyboard" {
    var x: Runs = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Runs.view);
    defer t.deinit();
    t.key(.backspace);
    try std.testing.expectEqual(@as(usize, 1), x.backs);
    const mac = builtin.os.tag.isDarwin();
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.up, .cmd = mac, .alt = !mac }));
    try std.testing.expectEqual(@as(usize, 2), x.backs);
    // Up alone still moves the selection.
    x.selected = 2;
    t.key(.up);
    try std.testing.expectEqual(@as(?usize, 1), x.selected);
    t.key(.escape);
    try std.testing.expectEqual(@as(usize, 1), x.escapes);
    // Without the keyboard, they are someone else's.
    t.ctx.focusId(0);
    t.key(.backspace);
    try std.testing.expectEqual(@as(usize, 2), x.backs);
}

/// Ten rows, five shown.
const Few = struct {
    selected: ?usize = 8,
    cards: bool = false,
    scale: f32 = 1,

    const columns = [_]Column{.{ .title = "Name" }};

    fn view(x: *Few, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull();
        defer root.end();
        var g = grid(c, &columns, .{ .count = 10, .max_rows = 5, .selected = &x.selected });
        while (g.next()) |row| {
            g.cell();
            ui.text(c, c.print("row {d}", .{row.index}), .{});
        }
        g.end();
    }
};

test "with max_rows, a selection past the rows shown moves back to the last shown" {
    var x: Few = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t, Few.view);
    defer t.deinit();
    try std.testing.expectEqual(@as(?usize, 4), x.selected);
}

test "column titles are headers to a screen reader, in the caller's words" {
    const T = struct {
        sort: g_mod.Sort = .{},
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().sizeFull();
            defer root.end();
            const columns = [_]Column{ .{ .title = "Title", .sortable = true }, .{ .title = "Age", .width = 60 } };
            var g = grid(c, &columns, .{ .count = 1, .sort = &x.sort, .ascending_text = "croissant", .sort_hint_text = "trie" });
            while (g.next()) |_| {
                g.cell();
                ui.text(c, "a", .{});
            }
            g.end();
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 300 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    // The grid's list, its titles in it.
    try std.testing.expectEqual(ui.access.Role.listbox, list.items[0].role);
    const title = list.items[1];
    try std.testing.expectEqual(list.items[0].id, title.container);
    try std.testing.expectEqualStrings("Title", title.label);
    try std.testing.expect(title.header);
    try std.testing.expectEqualStrings("croissant", title.value);
    try std.testing.expectEqualStrings("trie", title.hint);
}

test {
    _ = @import("grid_loading_tests.zig");
}
