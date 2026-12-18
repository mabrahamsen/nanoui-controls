//! The callout's tests: its colors and icon, its text wrapping, an open
//! callout's button, its close button, its width, its card over its own
//! look, and what a screen reader hears and is told.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const buttons = @import("buttons.zig");
const callout_mod = @import("callout.zig");
const callout = callout_mod.callout;
const calloutOpen = callout_mod.calloutOpen;
const Options = callout_mod.Options;

const Page = struct {
    text: []const u8 = "That folder doesn't exist.",
    opts: Options = .{},
    open: bool = false,
    closed: usize = 0,
    retried: usize = 0,
    box: u32 = 0,

    fn view(x: *Page, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8).gap(8);
        defer root.end();
        x.box = @intCast(c.nodes.items.len);
        if (x.open) {
            var r = calloutOpen(c, x.text, x.opts);
            if (buttons.button(c, "Retry", .{ .size = .sm }).clicked) x.retried += 1;
            if (r.end()) x.closed += 1;
        } else if (callout(c, x.text, x.opts)) x.closed += 1;
    }
};

fn start(x: *Page, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Page.view), .{ .width = 320, .height = 200 });
    t.settle(1);
}

fn icon(t: *ui.Tester) ?[]const u8 {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .icon => |i| return i.name,
        else => {},
    };
    return null;
}

fn announced(t: *ui.Tester) []const u8 {
    return t.ctx.access.announcement[0..t.ctx.access.announcement_len];
}

test "a callout is the accent with an info icon by default, and a status's color and icon with one" {
    var x: Page = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    try std.testing.expectEqualStrings("info.circle", icon(&t).?);
    try std.testing.expectEqual(tk.primary.alpha(0.25), t.ctx.nodes.items[x.box].style.border.?);
    x.opts = .{ .status = .warning };
    t.settle(1);
    try std.testing.expectEqualStrings("exclamationmark.triangle.fill", icon(&t).?);
    try std.testing.expectEqual(tk.warning.alpha(0.25), t.ctx.nodes.items[x.box].style.border.?);
    // Plain, there is no box.
    x.opts = .{ .plain = true };
    t.settle(1);
    try std.testing.expect(t.ctx.nodes.items[x.box].style.border == null);
}

test "a callout's text wraps within its parent, and with .auto it is as wide as its text" {
    var x: Page = .{ .text = "A message long enough that it has to wrap onto a second line in this pane." };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const r = t.ctx.rects.get(t.ctx.nodes.items[x.box].id).?;
    try std.testing.expectEqual(@as(f32, 284), r.w);
    try std.testing.expect(r.h > 40);
    x.text = "Short.";
    x.opts = .{ .card = .{ .width = .auto } };
    t.settle(1);
    try std.testing.expect(t.ctx.rects.get(t.ctx.nodes.items[x.box].id).?.w < 120);
}

test "an open callout holds the caller's button at its end" {
    var x: Page = .{ .open = true };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const text = t.findText("That folder doesn't exist.").?;
    const retry = t.findText("Retry").?;
    try std.testing.expect(retry.x > text.x + text.w);
    try t.clickText("Retry");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.retried);
}

test "an open callout that can close draws its ✕ after the caller's button, which says it was clicked" {
    var x: Page = .{ .open = true, .opts = .{ .closable = true, .close_text = "Dismiss" } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    const last = list.items[list.items.len - 1];
    try std.testing.expectEqualStrings("Dismiss", last.label);
    try std.testing.expect(last.rect.x > t.findText("Retry").?.x);
    t.click(last.rect.x + last.rect.w / 2, last.rect.y + last.rect.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.closed);
    try std.testing.expectEqual(@as(usize, 0), x.retried);
}

test "a closable callout's ✕ is named, reached by Tab, and says it was clicked" {
    var x: Page = .{ .opts = .{ .closable = true, .close_text = "Dismiss" } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 2), list.items.len);
    try std.testing.expectEqualStrings("That folder doesn't exist.", list.items[0].label);
    try std.testing.expectEqualStrings("Dismiss", list.items[1].label);
    try std.testing.expectEqual(ui.access.Role.button, list.items[1].role);
    t.key(.tab);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.closed);
}

test "a screen reader hears a title and text as one, and a danger callout is said once, and again when it changes" {
    var x: Page = .{ .opts = .{ .status = .danger, .title = "Backup failed" } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try std.testing.expectEqualStrings("Backup failed. That folder doesn't exist.", announced(&t));
    t.ctx.access.announcement_len = 0;
    t.settle(1);
    t.frame();
    try std.testing.expectEqualStrings("", announced(&t));
    x.text = "The disk is full.";
    t.settle(1);
    try std.testing.expectEqualStrings("Backup failed. The disk is full.", announced(&t));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    try std.testing.expectEqual(@as(usize, 1), list.items.len);
    try std.testing.expectEqualStrings("Backup failed. The disk is full.", list.items[0].label);
}

test "a neutral callout isn't said unless asked, and a danger one not when told not to" {
    var x: Page = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try std.testing.expectEqualStrings("", announced(&t));
    x.opts = .{ .announce = true };
    t.settle(1);
    try std.testing.expectEqualStrings("That folder doesn't exist.", announced(&t));
    t.ctx.access.announcement_len = 0;
    x.text = "Gone.";
    x.opts = .{ .status = .danger, .announce = false };
    t.settle(1);
    try std.testing.expectEqualStrings("", announced(&t));
}

test "a callout closed and shown again at once is said again" {
    const T = struct {
        shown: bool = true,
        fn view(x: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(300).p(8);
            defer root.end();
            if (x.shown) _ = callout(c, "The disk is full.", .{ .status = .danger });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 320, .height = 100 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expectEqualStrings("The disk is full.", announced(&t));
    t.ctx.access.announcement_len = 0;
    x.shown = false;
    t.frame();
    x.shown = true;
    t.frame();
    try std.testing.expectEqualStrings("The disk is full.", announced(&t));
}

test "a long title wraps within the callout, as its text does, and is said whole" {
    const title = "The backup couldn't reach the server on the other side of the building";
    const T = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            const root = ui.div(c).column().w(220);
            defer root.end();
            _ = callout(c, "Try again later.", .{ .title = title, .status = .warning });
        }
    };
    var x: T = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 300, .height = 300 });
    defer t.deinit();
    t.settle(2);
    const r = t.findText(title).?;
    const text = t.findText("Try again later.").?;
    try std.testing.expect(r.x + r.w <= 220.5);
    try std.testing.expect(r.h > text.h * 1.5);
    try std.testing.expect(text.y >= r.y + r.h - 0.5);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    var said = false;
    for (list.items) |e| said = said or std.mem.eql(u8, e.label, title ++ ". Try again later.");
    try std.testing.expect(said);
}

test "a callout's icon takes a color of its own apart from its tint, and its title a size of its own" {
    var x: Page = .{ .opts = .{ .title = "Access is on", .icon = "checkmark.circle.fill" } };
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    const Seen = struct { icon: ui.Color, title: f32, text: f32 };
    const seen = struct {
        fn of(tt: *ui.Tester) Seen {
            var s: Seen = .{ .icon = .white, .title = 0, .text = 0 };
            for (tt.ctx.nodes.items) |n| switch (n.content) {
                .icon => |i| s.icon = i.color,
                .text => |tx| {
                    if (std.mem.eql(u8, tx.str, "Access is on")) s.title = tx.style.size;
                    if (std.mem.eql(u8, tx.str, "That folder doesn't exist.")) s.text = tx.style.size;
                },
                else => {},
            };
            return s;
        }
    }.of;
    // By default the icon is the tint's color, the title the text's size.
    const plain = seen(&t);
    try std.testing.expectEqual(tk.primary, plain.icon);
    try std.testing.expectEqual(plain.text, plain.title);
    // Its own: the tint stays the status's.
    x.opts.icon_color = tk.success;
    x.opts.title_size = 15;
    t.settle(1);
    const own = seen(&t);
    try std.testing.expectEqual(tk.success, own.icon);
    try std.testing.expectEqual(tk.primary.alpha(0.25), t.ctx.nodes.items[x.box].style.border.?);
    try std.testing.expectEqual(@as(f32, 15), own.title);
    try std.testing.expectEqual(plain.text, own.text);
}

test "a callout's card goes over its own look: padding, corners, width, fill and border" {
    var x: Page = .{};
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const tk = theme.tokens(&t.ctx);
    // Its own: 12 across and 8 down, 10 after the icon, the theme's
    // corners, the parent's width, and the status's tint.
    var s = t.ctx.nodes.items[x.box].style;
    try std.testing.expectEqual(@as(f32, 12), s.padding.left);
    try std.testing.expectEqual(@as(f32, 8), s.padding.top);
    try std.testing.expectEqual(@as(f32, 10), s.gap);
    try std.testing.expectEqual(tk.radius, s.radius);
    try std.testing.expectEqual(ui.Length.fill, s.width);
    try std.testing.expectEqual(tk.primary.alpha(0.06), s.background.?);
    try std.testing.expectEqual(tk.primary.alpha(0.25), s.border.?);
    // The card's fields go over it, its lengths times `scale`; what it
    // leaves null stays the callout's.
    x.opts = .{ .scale = 2, .card = .{ .px = 4, .py = 2, .radius = 3, .width = .{ .px = 100 }, .fill = tk.surface } };
    t.settle(1);
    s = t.ctx.nodes.items[x.box].style;
    try std.testing.expectEqual(@as(f32, 8), s.padding.left);
    try std.testing.expectEqual(@as(f32, 4), s.padding.top);
    try std.testing.expectEqual(@as(f32, 20), s.gap);
    try std.testing.expectEqual(@as(f32, 6), s.radius);
    try std.testing.expectEqual(ui.Length{ .px = 200 }, s.width);
    try std.testing.expectEqual(tk.surface, s.background.?);
    try std.testing.expectEqual(tk.primary.alpha(0.25), s.border.?);
    // Plain, its own look has no box, but the card's border still shows.
    x.opts = .{ .plain = true, .card = .{ .border = tk.border } };
    t.settle(1);
    s = t.ctx.nodes.items[x.box].style;
    try std.testing.expectEqual(@as(f32, 0), s.padding.left);
    try std.testing.expect(s.background == null);
    try std.testing.expectEqual(tk.border, s.border.?);
}

/// A form with a closable callout between two fields.
const Form = struct {
    shown: bool = true,
    first: ui.TextBuffer = .{},
    second: ui.TextBuffer = .{},

    fn view(x: *Form, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8).gap(8);
        defer root.end();
        _ = ui.textField(c, &x.first, .{ .placeholder = "Before" });
        if (x.shown and callout(c, "The server stopped.", .{ .closable = true })) x.shown = false;
        _ = ui.textField(c, &x.second, .{ .placeholder = "After" });
    }

    fn deinit(x: *Form) void {
        x.first.deinit();
        x.second.deinit();
    }
};

/// The name of what has the keyboard, to a screen reader.
fn focused(t: *ui.Tester, arena: std.mem.Allocator) ![]const u8 {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    for (list.items) |e| if (e.id == t.ctx.focusedId()) return e.label;
    return "";
}

test "closed from the keys, a callout leaves the keyboard on the stop before it, and Tab goes on to what followed it" {
    var x: Form = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Form.view), .{ .width = 320, .height = 240 });
    defer t.deinit();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    t.key(.tab);
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("Close", try focused(&t, arena.allocator()));
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expect(!x.shown);
    try std.testing.expectEqualStrings("Before", try focused(&t, arena.allocator()));
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqualStrings("After", try focused(&t, arena.allocator()));
    // Closed by the pointer, the keyboard is left as the click left it.
    x.shown = true;
    t.ctx.focusId(0);
    t.settle(1);
    const close = (try elementNamed(&t, arena.allocator(), "Close")).?;
    t.click(close.rect.x + close.rect.w / 2, close.rect.y + close.rect.h / 2);
    t.settle(1);
    try std.testing.expect(!x.shown);
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
}

fn elementNamed(t: *ui.Tester, arena: std.mem.Allocator, name: []const u8) !?ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    for (list.items) |e| if (std.mem.eql(u8, e.label, name)) return e;
    return null;
}
