//! A pager: "‹ 1 … 9 10 11 … 20 ›", for an app that shows numbered pages,
//! as a grid's `max_rows` does a page at a time. The caller keeps the page,
//! counted from 0; the pager shows it counted from 1. Clicking a number
//! goes to it and the arrows to the page before or after; once the pager
//! has the keyboard (a click on it, or Tab), Left and Right do too, and
//! Home and End go to the first and last page.
//!
//! It is made of the controls' buttons, with the keyboard, a name for
//! each button a screen reader says, and how many pages around the
//! current one are numbered. It keeps its width
//! from page to page, so the arrows stay under the pointer: it always
//! shows as many numbers and ellipses, each as wide as the widest number.
//!
//!     var page: usize = 0;
//!     // In the frame:
//!     if (controls.pager(c, &page, pages, .{})) loadPage(page);
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const measure = @import("measure.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const focus = @import("focus.zig");
const core = @import("core.zig");
const buttons = @import("buttons.zig");
const shape_mod = @import("shape.zig");

pub const Options = struct {
    /// How many pages either side of the current one are numbered, besides
    /// the first and the last; the rest are an ellipsis.
    around: usize = 1,
    /// The buttons' size, as `button` takes it.
    size: theme.Size = .sm,
    /// What a screen reader calls the arrows, and a page's number after
    /// `page_text` ("Page 3").
    previous_text: []const u8 = "Previous page",
    next_text: []const u8 = "Next page",
    page_text: []const u8 = "Page",
    /// What the pages are of ("Search results"): a screen reader hears
    /// the buttons as a list by this name, each button in it.
    label: []const u8 = "",
    /// Multiplies the pager's lengths, its buttons' too, for an app that
    /// zooms its layout along with `c.setZoom`, which zooms text.
    scale: f32 = 1,
};

/// Draws the pager for `pages` pages, the current one `page.*`, and
/// returns whether it changed: the user moved it, or it was past the last
/// page and moved back to it.
pub fn pager(c: *ui.Context, page: *usize, pages: usize, opts: Options) bool {
    const t = theme.tokens(c);
    if (pages == 0) return false;
    // A page past the end, as when the pages grow fewer, moves to the last:
    // a change, as a click is.
    const before = page.*;
    if (page.* >= pages) page.* = pages - 1;
    const k = opts.scale;
    const box = ui.div(c).row().itemsCenter().gap(4 * k).p(2 * k).rounded(shape_mod.corner(t.radius) * k);
    // Not a button: Enter and Space are left for what comes after it.
    const it = c.interact(box.index, .{ .focusable = true, .text = true });
    ui.access.describe(c, box.index, .{ .role = .list, .label = opts.label });
    if (focus.showRing(c, it.focused)) {
        c.node(box.index).style.border = focus.ring(c);
        c.node(box.index).style.border_width = focus.ringWidth(c);
    }
    {
        defer box.end();
        if (it.focused) keys(c, page, pages);
        const w = slotWidth(c, pages, opts.size, k);
        if (button(c, it.id, "chevron.left", "", opts.previous_text, false, page.* == 0, null, opts)) page.* -= 1;
        const current = page.*;
        for (0..slots(pages, opts.around)) |at| {
            const i = slot(at, current, pages, opts.around) orelse {
                gap(c, at, w, opts);
                continue;
            };
            if (button(c, it.id, "", c.print("{d}", .{i + 1}), c.print("{s} {d}", .{ opts.page_text, i + 1 }), i == current, false, w, opts)) page.* = i;
        }
        if (button(c, it.id, "chevron.right", "", opts.next_text, false, page.* + 1 >= pages, null, opts)) page.* += 1;
    }
    if (page.* != before) c.changed = true;
    return page.* != before;
}

/// How many numbers and ellipses the pager shows, the same on every page:
/// the first and last pages, `around` either side of the current one, the
/// current one, and an ellipsis or a page either side of those.
fn slots(pages: usize, around: usize) usize {
    return @min(pages, 2 * around + 5);
}

/// What slot `k` shows: a page, or null for an ellipsis. Near an end,
/// the pages run on from it where the ellipsis would have been.
fn slot(k: usize, current: usize, pages: usize, around: usize) ?usize {
    const n = slots(pages, around);
    if (n == pages) return k;
    if (current <= around + 2) {
        // Near the first page: 1 2 3 4 5 … 20.
        return if (k + 2 < n) k else if (k + 2 == n) null else pages - 1;
    }
    if (current + around + 3 >= pages) {
        // Near the last page: 1 … 16 17 18 19 20.
        return if (k == 0) 0 else if (k == 1) null else pages - (n - k);
    }
    // Between: 1 … 9 10 11 … 20.
    if (k == 0) return 0;
    if (k == 1 or k + 2 == n) return null;
    if (k + 1 == n) return pages - 1;
    return current - around + (k - 2);
}

/// A number's width: room for the widest of `pages`' digits as many times
/// as it has them, so no number is wider, and at least a square; its
/// lengths multiplied by `k`, the text zoomed already.
fn slotWidth(c: *ui.Context, pages: usize, size: theme.Size, k: f32) f32 {
    const style: ui.TextStyle = .{ .size = design.text(size), .weight = .medium };
    var digit: f32 = 0;
    for ("0123456789") |d| digit = @max(digit, measure.textWidth(c, &.{d}, style));
    var digits: f32 = 1;
    var p = pages;
    while (p >= 10) : (p /= 10) digits += 1;
    return @max(design.height(size) * k, @ceil(digits * digit + 2 * design.text(size) * 0.6 * k));
}

/// Left and Right move a page, Home and End to the ends: keys it takes,
/// so nothing else acts on them.
fn keys(c: *ui.Context, page: *usize, pages: usize) void {
    focus.keysOf(c, &.{ .left, .right, .home, .end });
    if (c.input.key) |key| {
        switch (key) {
            .left => page.* -|= 1,
            .right => page.* = @min(page.* + 1, pages - 1),
            .home => page.* = 0,
            .end => page.* = pages - 1,
            else => return,
        }
        core.takeKey(c);
    }
}

/// One of the pager's buttons: an arrow (`icon`) or a number (`text`)
/// `width` wide, the current page primary, a page past the ends disabled;
/// a screen reader calls it `label`. Tab passes it by: the pager takes
/// the keyboard. True when clicked.
fn button(c: *ui.Context, owner: u64, icon: []const u8, text: []const u8, label: []const u8, current: bool, disabled: bool, width: ?f32, opts: Options) bool {
    ui.key(c, label);
    const box = if (width) |w| ui.div(c).w(w) else null;
    defer if (box) |b| b.end();
    const o: buttons.Options = .{ .size = opts.size, .variant = if (current) .primary else .ghost, .label = label, .disabled = disabled, .tab_stop = false, .selected = current, .fill = width != null, .scale = opts.scale };
    const it = if (icon.len > 0) buttons.iconButton(c, icon, o) else buttons.button(c, text, o);
    // Only a press owned by this button gives its pager the keyboard,
    // including when buttons normally leave the keyboard where it was.
    if (it.pressed and c.input.pressed) c.focusId(owner);
    return it.clicked and !current;
}

/// An ellipsis for the pages between two numbered ones, in slot `at`, as
/// wide as a number.
fn gap(c: *ui.Context, at: usize, w: f32, opts: Options) void {
    ui.key(c, c.print("gap-{d}", .{at}));
    const d = ui.div(c).row().center().h(design.height(opts.size) * opts.scale).w(w);
    defer d.end();
    ui.access.hide(c, d.index);
    ui.text(c, "…", .{ .size = design.text(opts.size), .color = theme.tokens(c).muted });
}

const Pages = struct {
    page: usize = 0,
    pages: usize = 20,
    scale: f32 = 1,
    changed: usize = 0,
    /// Keys left for the app after the pager, as an app's own Enter or
    /// arrows would see them.
    leaked: usize = 0,
    fn view(p: *Pages, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull().p(10);
        defer root.end();
        if (pager(c, &p.page, p.pages, .{ .scale = p.scale, .label = "Results" })) p.changed += 1;
        if (c.input.key != null) p.leaked += 1;
    }
};

test "a screen reader hears the pager's buttons as a list by its label" {
    var p: Pages = .{ .page = 4 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var out: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &out);
    const results = out.items[0];
    try std.testing.expectEqual(ui.access.Role.list, results.role);
    try std.testing.expectEqualStrings("Results", results.label);
    // The arrows and the numbers, each in it; the ellipses aren't heard.
    try std.testing.expect(out.items.len > 3);
    for (out.items[1..]) |e| try std.testing.expectEqual(results.id, e.container);
    try std.testing.expectEqualStrings("Previous page", out.items[1].label);
    try std.testing.expectEqualStrings("Next page", out.items[out.items.len - 1].label);
}

test "a click on a pager's page gives it the keyboard, and the keys it takes are its own" {
    var p: Pages = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try t.clickText("3");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 2), p.page);
    t.key(.right);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 3), p.page);
    t.key(.end);
    t.key(.home);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), p.page);
    try std.testing.expectEqual(@as(usize, 0), p.leaked);
    // Offered first as a shortcut, as the Mac offers it, End is its own.
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.end }));
    try std.testing.expectEqual(@as(usize, 19), p.page);
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.home }));
    // Enter is no key of its own: it is left for the app.
    t.key(.enter);
    try std.testing.expectEqual(@as(usize, 0), p.page);
    try std.testing.expectEqual(@as(usize, 1), p.leaked);
}

test "a pager with the keyboard takes the app's focus ring, when it sets one" {
    var p: Pages = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    const red = ui.Color.hex(0xff0000);
    t.ctx.focus_ring = .{ .color = red, .width = 3 };
    t.settle(1);
    try t.clickText("3");
    t.settle(1);
    // A click takes the keyboard without a ring, as nanoui's own; a key
    // shows it.
    t.key(.right);
    t.settle(1);
    var ringed: usize = 0;
    for (t.ctx.nodes.items) |node| if (node.style.border) |b| if (std.meta.eql(b, red) and node.style.border_width == 3) {
        ringed += 1;
    };
    try std.testing.expectEqual(@as(usize, 1), ringed);
}

test "a pager numbers the ends and the pages around the current one" {
    var p: Pages = .{ .page = 9 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    for ([_][]const u8{ "1", "9", "10", "11", "20" }) |n| try std.testing.expect(t.hasText(n));
    for ([_][]const u8{ "2", "8", "12", "19" }) |n| try std.testing.expect(!t.hasText(n));
    var gaps: usize = 0;
    for (t.ctx.nodes.items) |node| switch (node.content) {
        .text => |tx| gaps += @intFromBool(std.mem.eql(u8, tx.str, "…")),
        else => {},
    };
    try std.testing.expectEqual(@as(usize, 2), gaps);
    // Near the start, the page an ellipsis would stand for is numbered.
    p.page = 2;
    t.settle(1);
    for ([_][]const u8{ "1", "2", "3", "4", "20" }) |n| try std.testing.expect(t.hasText(n));
    // Few pages: all numbered.
    p.pages = 4;
    t.settle(1);
    for ([_][]const u8{ "1", "2", "3", "4" }) |n| try std.testing.expect(t.hasText(n));
}

test "a pager's numbers and arrows go to their pages, not past the ends" {
    var p: Pages = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try t.clickText("20");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 19), p.page);
    try std.testing.expectEqual(@as(usize, 1), p.changed);
    try t.clickText("19");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 18), p.page);
    try clickLabel(&t, "Previous page");
    try std.testing.expectEqual(@as(usize, 17), p.page);
    for (0..3) |_| try clickLabel(&t, "Next page");
    try std.testing.expectEqual(@as(usize, 19), p.page);
    // The current page's number does nothing.
    const changed = p.changed;
    try t.clickText("20");
    t.settle(1);
    try std.testing.expectEqual(changed, p.changed);
}

/// Clicks the button a screen reader calls `label`, where it is now.
fn clickLabel(t: *ui.Tester, label: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var out: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &out);
    for (out.items) |e| if (std.mem.eql(u8, e.label, label)) {
        t.click(e.rect.x + e.rect.w / 2, e.rect.y + e.rect.h / 2);
        t.settle(1);
        return;
    };
    return error.NoSuchButton;
}

test "a pager reports a page past the end, moved back to the last, as a change" {
    var p: Pages = .{ .page = 19 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), p.changed);
    // Fewer pages, as after a search: the app that loads a page on a
    // change loads the last.
    p.pages = 5;
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 4), p.page);
    try std.testing.expectEqual(@as(usize, 1), p.changed);
}

test "a pager with the keyboard moves with Left, Right, Home and End" {
    var p: Pages = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    // Without the keyboard, the keys are someone else's.
    try std.testing.expect(!t.shortcut(.{ .key = ui.Shortcut.right }));
    try std.testing.expectEqual(@as(usize, 0), p.page);
    t.key(.tab);
    t.settle(1);
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.right }));
    try std.testing.expectEqual(@as(usize, 1), p.page);
    t.key(.end);
    try std.testing.expectEqual(@as(usize, 19), p.page);
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 19), p.page);
    t.key(.home);
    try std.testing.expectEqual(@as(usize, 0), p.page);
    t.key(.left);
    try std.testing.expectEqual(@as(usize, 0), p.page);
}

test "a pager's buttons are named in the caller's words" {
    const T = struct {
        page: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            _ = pager(c, &x.page, 5, .{ .previous_text = "Précédente", .next_text = "Suivante", .page_text = "Page n°" });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try clickLabel(&t, "Suivante");
    try std.testing.expectEqual(@as(usize, 1), x.page);
    try clickLabel(&t, "Page n° 4");
    try std.testing.expectEqual(@as(usize, 3), x.page);
    try clickLabel(&t, "Précédente");
    try std.testing.expectEqual(@as(usize, 2), x.page);
}

test "a screen reader hears the pager's buttons, the current page selected" {
    var p: Pages = .{ .page = 4 };
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 500, .height = 100 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var out: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &out);
    var current: ?ui.access.Element = null;
    var previous = false;
    for (out.items) |e| {
        if (e.selected) current = e;
        if (std.mem.eql(u8, e.label, "Previous page")) previous = true;
        try std.testing.expect(!std.mem.eql(u8, e.label, "…"));
    }
    try std.testing.expectEqualStrings("Page 5", current.?.label);
    try std.testing.expect(previous);
    // At the first page, Previous is there but disabled.
    p.page = 0;
    t.settle(1);
    out.clearRetainingCapacity();
    try ui.access.tree(&t.ctx, arena.allocator(), &out);
    var found = false;
    for (out.items) |e| if (std.mem.eql(u8, e.label, "Previous page")) {
        found = true;
        try std.testing.expect(!e.enabled);
    } else if (std.mem.eql(u8, e.label, "Next page")) try std.testing.expect(e.enabled);
    try std.testing.expect(found);
}

test "a pager's slots: as many on every page, the current, the ends, and ellipses for pages left out" {
    for (0..4) |around| for (1..40) |pages| for (0..pages) |current| {
        const n = slots(pages, around);
        var prev: ?usize = null;
        var gap_before = false;
        var saw_current = false;
        for (0..n) |k| {
            const s = slot(k, current, pages, around) orelse {
                // An ellipsis stands for pages, never next to another.
                try std.testing.expect(!gap_before and prev != null);
                gap_before = true;
                continue;
            };
            if (prev) |p| try std.testing.expect(if (gap_before) s > p + 1 else s == p + 1);
            if (k == 0) try std.testing.expectEqual(@as(usize, 0), s);
            if (k + 1 == n) try std.testing.expectEqual(pages - 1, s);
            saw_current = saw_current or s == current;
            prev = s;
            gap_before = false;
        }
        try std.testing.expect(saw_current);
    };
}

test "a pager keeps its arrows in place from page to page" {
    for ([_]usize{ 7, 20, 150 }) |pages| {
        var p: Pages = .{ .pages = pages };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 700, .height = 100 });
        defer t.deinit();
        var first: ?[2]f32 = null;
        for (0..pages) |i| {
            p.page = i;
            t.settle(1);
            var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
            defer arena.deinit();
            var out: std.ArrayList(ui.access.Element) = .empty;
            try ui.access.tree(&t.ctx, arena.allocator(), &out);
            var at: [2]f32 = .{ -1, -1 };
            for (out.items) |e| {
                if (std.mem.eql(u8, e.label, "Previous page")) at[0] = e.rect.x;
                if (std.mem.eql(u8, e.label, "Next page")) at[1] = e.rect.x;
            }
            try std.testing.expect(at[0] >= 0 and at[1] >= 0);
            if (first) |f| try std.testing.expectEqualSlices(f32, &f, &at) else first = at;
        }
    }
}

/// The rectangle a screen reader has for the pager's button `label`.
fn buttonRect(t: *ui.Tester, arena: std.mem.Allocator, label: []const u8) !ui.Rect {
    var out: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &out);
    for (out.items) |e| if (std.mem.eql(u8, e.label, label)) return e.rect;
    return error.NoButton;
}

test "a pager's lengths follow scale, its buttons' too" {
    var sizes: [2][3]ui.Rect = undefined;
    for ([_]f32{ 1, 2 }, 0..) |k, n| {
        var p: Pages = .{ .scale = k };
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&p, Pages.view), .{ .width = 900, .height = 200 });
        defer t.deinit();
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        sizes[n] = .{ try buttonRect(&t, arena.allocator(), "Previous page"), try buttonRect(&t, arena.allocator(), "Page 1"), try buttonRect(&t, arena.allocator(), "Page 2") };
    }
    const one = sizes[0];
    const two = sizes[1];
    // The arrow's square and the numbers' height twice as large.
    try std.testing.expectApproxEqAbs(one[0].w * 2, two[0].w, 0.5);
    try std.testing.expectApproxEqAbs(one[0].h * 2, two[0].h, 0.5);
    try std.testing.expectApproxEqAbs(one[1].h * 2, two[1].h, 0.5);
    // The numbers' slots, and the gap between them, twice as wide: the
    // text (not zoomed here) less so.
    try std.testing.expect(two[1].w > one[1].w * 1.5);
    try std.testing.expectApproxEqAbs((one[2].x - one[1].x - one[1].w) * 2, two[2].x - two[1].x - two[1].w, 0.5);
}

test "a page button gives its pager the keyboard even with keyboard-only rings" {
    const T = struct {
        page: usize = 0,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().wFull();
            defer root.end();
            _ = buttons.button(c, "Before", .{});
            _ = pager(c, &x.page, 4, .{});
        }
    };
    focus.setRingShows(.keyboard);
    defer focus.setRingShows(.focused);
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 400, .height = 160 });
    defer t.deinit();
    t.settle(1);
    t.key(.tab);
    const before = t.ctx.focusedId();
    try std.testing.expect(before != 0);
    try t.clickText("2");
    try std.testing.expectEqual(@as(usize, 1), x.page);
    try std.testing.expect(before != t.ctx.focusedId());
    t.key(.right);
    try std.testing.expectEqual(@as(usize, 2), x.page);
}
