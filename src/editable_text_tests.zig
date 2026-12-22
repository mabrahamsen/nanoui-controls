//! The editable text's tests: how it reads and looks at rest, the field
//! in its place, each way an edit ends and where the keyboard goes, an
//! empty text, the caller's error and pending change, disabled, and two
//! side by side.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const focus = @import("focus.zig");
const parts = @import("parts.zig");
const buttons = @import("buttons.zig");
const mod = @import("editable_text.zig");
const editableText = mod.editableText;
const Options = mod.Options;

/// A name the caller keeps, edited in place, and a button after it.
const Pane = struct {
    store: [64]u8 = undefined,
    len: usize = 0,
    /// What came back last, and how many times something did.
    sent: [64]u8 = undefined,
    sent_len: usize = 0,
    commits: usize = 0,
    buf: ui.TextBuffer = .{},
    opts: Options = .{ .label = "Name" },
    /// The caller takes what comes back as its text.
    takes: bool = true,
    keep_keyboard: bool = false,
    others: usize = 0,

    fn of(name: []const u8) Pane {
        var x: Pane = .{};
        x.set(name);
        return x;
    }

    fn set(x: *Pane, name: []const u8) void {
        @memcpy(x.store[0..name.len], name);
        x.len = name.len;
    }

    fn text(x: *const Pane) []const u8 {
        return x.store[0..x.len];
    }

    fn lastSent(x: *const Pane) []const u8 {
        return x.sent[0..x.sent_len];
    }

    fn draw(x: *Pane, c: *ui.Context) void {
        if (editableText(c, x.text(), &x.buf, x.opts)) |v| {
            x.commits += 1;
            @memcpy(x.sent[0..v.len], v);
            x.sent_len = v.len;
            if (x.takes) x.set(v);
        }
    }

    fn view(x: *Pane, c: *ui.Context) void {
        const root = ui.div(c).column().w(300).p(8).gap(8);
        defer root.end();
        x.draw(c);
        if (buttons.button(c, "Other", .{ .keep_keyboard = x.keep_keyboard }).clicked) x.others += 1;
    }
};

fn start(x: *Pane, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Pane.view), .{ .width = 320, .height = 200 });
    t.settle(1);
}

fn elements(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    return list.items;
}

/// The element a screen reader hears as `role` named `label`.
fn element(t: *ui.Tester, arena: *std.heap.ArenaAllocator, role: ui.access.Role, label: []const u8) !?ui.access.Element {
    for (try elements(t, arena)) |e| if (e.role == role and std.mem.eql(u8, e.label, label)) return e;
    return null;
}

/// How many text fields there are: one while an edit is underway.
fn fields(t: *ui.Tester) !usize {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var n: usize = 0;
    for (try elements(t, &arena)) |e| n += @intFromBool(e.role == .text_field);
    return n;
}

/// The id of the element `label`, the text at rest or the button.
fn idOf(t: *ui.Tester, role: ui.access.Role, label: []const u8) !u64 {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    return ((try element(t, &arena, role, label)) orelse return error.TestExpectedEqual).id;
}

/// Clicks the middle of the element `label`.
fn clickOn(t: *ui.Tester, role: ui.access.Role, label: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const e = (try element(t, &arena, role, label)) orelse return error.TestExpectedEqual;
    t.click(e.rect.x + e.rect.w / 2, e.rect.y + e.rect.h / 2);
    t.settle(1);
}

fn said(t: *ui.Tester) []const u8 {
    return t.ctx.access.announcement[0..t.ctx.access.announcement_len];
}

fn colorOf(t: *ui.Tester, s: []const u8) ?ui.Color {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| if (std.mem.eql(u8, tx.str, s)) return tx.color,
        else => {},
    };
    return null;
}

/// The style of box `id` in the last frame.
fn styleOf(t: *ui.Tester, id: u64) ?ui.Style {
    for (t.ctx.nodes.items) |n| if (n.id == id) return n.style;
    return null;
}

test "at rest it is a button named by its label, its text the value and Rename its hint; under the pointer it is lit, with a hand and a tooltip" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const e = (try element(&t, &arena, .button, "Name")).?;
    try std.testing.expectEqualStrings("Studio", e.value);
    try std.testing.expectEqualStrings("Rename", e.hint);
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
    try std.testing.expectEqual(@as(?ui.Color, null), styleOf(&t, e.id).?.background);
    try t.hoverText("Studio");
    t.advance(2);
    try std.testing.expect(t.ctx.cursor_hand);
    try std.testing.expect(t.hasText("Rename"));
    const tk = theme.tokens(&t.ctx);
    try std.testing.expectEqual(@as(?ui.Color, tk.surface_hover), styleOf(&t, e.id).?.background);
    try std.testing.expectEqual(@as(?ui.Color, tk.border), styleOf(&t, e.id).?.border);
    // Without a label, its text names it.
    x.opts = .{};
    t.advance(1);
    const plain = (try element(&t, &arena, .button, "Studio")).?;
    try std.testing.expectEqualStrings("", plain.value);
    // A text longer than its room is cut short in it.
    x.set("The backups of every laptop in the office, kept on the server");
    t.advance(1);
    const box = t.ctx.rects.get(plain.id).?;
    try std.testing.expectEqual(@as(f32, 284), box.w);
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| if (std.mem.startsWith(u8, tx.str, "The backups")) {
            const r = t.ctx.rects.get(n.id).?;
            try std.testing.expect(r.x + r.w <= box.x + box.w);
        },
        else => {},
    };
}

test "a click turns it into a field in the accent's frame, its text exactly where the text was, all of it selected, the keyboard in it" {
    const looks = [_]Options{
        .{ .label = "Name" },
        .{ .label = "Name", .size = .lg, .weight = .semibold },
        .{ .label = "Name", .size = .sm, .mono = true, .scale = 1.5 },
    };
    for (looks) |look| {
        var x: Pane = .of("Studio");
        x.opts = look;
        defer x.buf.deinit();
        var t: ui.Tester = undefined;
        try start(&x, &t);
        defer t.deinit();
        const own = try idOf(&t, .button, "Name");
        const before = t.findText("Studio").?;
        t.click(before.x + before.w / 2, before.y + before.h / 2);
        t.settle(1);
        try std.testing.expectEqual(@as(usize, 1), try fields(&t));
        const field = try idOf(&t, .text_field, "Name");
        try std.testing.expectEqual(field, t.ctx.focusedId());
        // Nothing moves: the field's text is the text at rest's place.
        const after = t.findText("Studio").?;
        try std.testing.expectEqual(before.x, after.x);
        try std.testing.expectEqual(before.y, after.y);
        try std.testing.expectEqual(before.h, after.h);
        // The frame takes the accent.
        try std.testing.expectEqual(@as(?ui.Color, theme.tokens(&t.ctx).primary), styleOf(&t, own).?.border);
        // All of it selected: what is typed replaces it.
        t.typeText("Lab");
        t.frame();
        try std.testing.expectEqualStrings("Lab", x.buf.text());
    }
}

test "Return keeps the new text, trimmed, once, and gives the keyboard back to the text, where Enter edits it again" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Studio");
    t.settle(1);
    t.typeText("  Lab  ");
    t.frame();
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    try std.testing.expectEqualStrings("Lab", x.lastSent());
    try std.testing.expectEqualStrings("Lab", x.text());
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
    try std.testing.expectEqual(try idOf(&t, .button, "Name"), t.ctx.focusedId());
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(try idOf(&t, .text_field, "Name"), t.ctx.focusedId());
    try std.testing.expectEqualStrings("Lab", x.buf.text());
}

test "Escape, as a key or as the text system's command, puts the text back and gives the keyboard back to the text" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for (0..2) |i| {
        try t.clickText("Studio");
        t.settle(1);
        t.typeText("Lab");
        t.frame();
        if (i == 0) t.key(.escape) else t.textOps(&.{.{ .command = .cancel }});
        t.settle(1);
        try std.testing.expectEqual(@as(usize, 0), x.commits);
        try std.testing.expectEqual(@as(usize, 0), try fields(&t));
        try std.testing.expect(t.hasText("Studio"));
        try std.testing.expectEqual(try idOf(&t, .button, "Name"), t.ctx.focusedId());
    }
}

test "Tab away keeps the new text, and the keyboard goes on" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Studio");
    t.settle(1);
    t.typeText("Lab");
    t.frame();
    t.key(.tab);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    try std.testing.expectEqualStrings("Lab", x.text());
    try std.testing.expectEqual(try idOf(&t, .button, "Other"), t.ctx.focusedId());
}

test "a click elsewhere keeps the new text: on a box that takes the keyboard, on a button that leaves it where it was, and on nothing" {
    focus.setRingShows(.keyboard);
    defer focus.setRingShows(.focused);
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    // With `.keyboard`, a press on the text doesn't move the keyboard
    // there first; the click gives it to the field.
    const r = t.findText("Studio").?;
    t.down(r.x + r.w / 2, r.y + r.h / 2);
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
    t.up();
    t.settle(1);
    try std.testing.expectEqual(try idOf(&t, .text_field, "Name"), t.ctx.focusedId());
    t.typeText("Lab");
    t.frame();
    // A button that leaves the keyboard where it was, as every button
    // does with `.keyboard`: it doesn't report the field left, and the
    // keyboard stays on the text.
    try clickOn(&t, .button, "Other");
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    try std.testing.expectEqual(@as(usize, 1), x.others);
    try std.testing.expectEqualStrings("Lab", x.text());
    try std.testing.expectEqual(try idOf(&t, .button, "Name"), t.ctx.focusedId());
    // A box that takes the keyboard.
    focus.setRingShows(.focused);
    try t.clickText("Lab");
    t.settle(1);
    t.typeText("Desk");
    t.frame();
    try clickOn(&t, .button, "Other");
    try std.testing.expectEqual(@as(usize, 2), x.commits);
    try std.testing.expectEqualStrings("Desk", x.text());
    try std.testing.expectEqual(try idOf(&t, .button, "Other"), t.ctx.focusedId());
    // Nothing: the keyboard goes nowhere.
    try t.clickText("Desk");
    t.settle(1);
    t.typeText("Shelf");
    t.frame();
    t.click(310, 190);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 3), x.commits);
    try std.testing.expectEqualStrings("Shelf", x.text());
    try std.testing.expectEqual(@as(u64, 0), t.ctx.focusedId());
    // A click in the field is the field's.
    try t.clickText("Shelf");
    t.settle(1);
    const f = t.findText("Shelf").?;
    t.click(f.x + 2, f.y + f.h / 2);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
    try std.testing.expectEqual(@as(usize, 3), x.commits);
}

test "the same text, or spaces around it, returns nothing; an empty text goes back, a line saying so until the next edit" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Studio");
    t.settle(1);
    t.typeText(" Studio ");
    t.frame();
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.commits);
    try t.clickText("Studio");
    t.settle(1);
    t.key(.backspace);
    t.frame();
    try std.testing.expectEqualStrings("", x.buf.text());
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.commits);
    try std.testing.expectEqualStrings("Studio", x.text());
    const line = "Can't be empty: kept “Studio”.";
    try std.testing.expect(t.hasText(line));
    try std.testing.expectEqualStrings(line, said(&t));
    // Gone with the next edit, and after it.
    try t.clickText("Studio");
    t.settle(1);
    try std.testing.expect(!t.hasText(line));
    t.key(.escape);
    t.settle(1);
    try std.testing.expect(!t.hasText(line));
    // With `allow_empty`, the caller gets "", and the placeholder shows.
    x.opts.allow_empty = true;
    x.opts.placeholder = "Untitled";
    try t.clickText("Studio");
    t.settle(1);
    t.key(.backspace);
    t.frame();
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    try std.testing.expectEqualStrings("", x.lastSent());
    try std.testing.expect(t.hasText("Untitled"));
    try std.testing.expectEqual(theme.tokens(&t.ctx).muted, colorOf(&t, "Untitled").?);
}

test "the caller's error shows under it while it isn't edited, in a danger shade that reads, said once" {
    var x: Pane = .of("Studio");
    x.opts.error_text = "That name is taken.";
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try std.testing.expect(t.hasText("That name is taken."));
    try std.testing.expectEqualStrings("That name is taken.", said(&t));
    const tk = theme.tokens(&t.ctx);
    const ink = colorOf(&t, "That name is taken.").?;
    try std.testing.expectEqual(parts.readable(tk, tk.danger, 0), ink);
    try std.testing.expect(parts.contrast(ink, tk.background) >= parts.text_contrast);
    t.ctx.access.announcement_len = 0;
    t.settle(1);
    t.frame();
    try std.testing.expectEqualStrings("", said(&t));
    try t.clickText("Studio");
    t.settle(1);
    try std.testing.expect(!t.hasText("That name is taken."));
}

test "while pending, the text sent shows with Saving… beside it and can't be edited, until the caller answers" {
    var x: Pane = .of("Studio");
    x.takes = false;
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try t.clickText("Studio");
    t.settle(1);
    t.typeText("Lab");
    t.frame();
    t.key(.enter);
    x.opts.pending = true;
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.commits);
    try std.testing.expect(t.hasText("Lab") and t.hasText("Saving…") and !t.hasText("Studio"));
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const e = (try element(&t, &arena, .static_text, "Name")).?;
    try std.testing.expectEqualStrings("Lab", e.value);
    try std.testing.expectEqualStrings("Saving…", e.hint);
    // The keyboard stays on it, but neither Enter nor a click edits it.
    try std.testing.expectEqual(e.id, t.ctx.focusedId());
    t.key(.enter);
    t.settle(1);
    try t.clickText("Lab");
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
    // The caller refuses it: the old text, and why.
    x.opts.pending = false;
    x.opts.error_text = "That name is taken.";
    t.settle(1);
    try std.testing.expect(t.hasText("Studio") and !t.hasText("Lab") and !t.hasText("Saving…"));
    // A change this control didn't send shows the caller's text.
    x.opts.error_text = "";
    x.opts.pending = true;
    t.settle(1);
    try std.testing.expect(t.hasText("Studio") and t.hasText("Saving…"));
}

test "disabled, it is its text, dimmed, passed by Tab, heard as text, and not edited" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    // Disabled while edited, its text goes back.
    try t.clickText("Studio");
    t.settle(1);
    t.typeText("Lab");
    t.frame();
    x.opts.disabled = true;
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
    try std.testing.expectEqual(@as(usize, 0), x.commits);
    try std.testing.expect(t.hasText("Studio"));
    t.ctx.focusId(0);
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const e = (try element(&t, &arena, .static_text, "Name")).?;
    try std.testing.expect(!e.enabled);
    try std.testing.expectEqualStrings("", e.hint);
    var dimmed = false;
    for (t.ctx.nodes.items) |n| dimmed = dimmed or n.style.opacity == focus.dimmed;
    try std.testing.expect(dimmed);
    t.key(.tab);
    try std.testing.expectEqual(try idOf(&t, .button, "Other"), t.ctx.focusedId());
    try t.clickText("Studio");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
    try std.testing.expect(!t.ctx.cursor_hand);
}

test "Tab reaches it, Space starts an edit, and the keyboard comes back for Enter to start another" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.key(.tab);
    const own = try idOf(&t, .button, "Name");
    try std.testing.expectEqual(own, t.ctx.focusedId());
    try std.testing.expect(t.shortcut(.{ .key = ' ' }));
    t.settle(1);
    try std.testing.expectEqual(try idOf(&t, .text_field, "Name"), t.ctx.focusedId());
    try std.testing.expectEqualStrings("Studio", x.buf.text());
    t.key(.escape);
    t.settle(1);
    try std.testing.expectEqual(own, t.ctx.focusedId());
    try std.testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
}

test "as wide as its text with `.auto`, growing with it while edited" {
    var x: Pane = .of("Studio");
    x.opts.width = .auto;
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    const own = try idOf(&t, .button, "Name");
    const text = t.findText("Studio").?;
    const rest = t.ctx.rects.get(own).?;
    try std.testing.expect(rest.w < 150);
    // The text whole in it, where it isn't cut short.
    try std.testing.expect(rest.x + rest.w >= text.x + text.w);
    try t.clickText("Studio");
    t.settle(1);
    t.typeText("A much longer name");
    t.settle(1);
    try std.testing.expect(t.ctx.rects.get(own).?.w > rest.w + 40);
}

/// Two names side by side.
const Two = struct {
    a: Pane = .of("Studio"),
    b: Pane = .of("Office"),

    fn view(x: *Two, c: *ui.Context) void {
        const row = ui.div(c).row().w(400).p(8).gap(8);
        defer row.end();
        x.a.draw(c);
        x.b.draw(c);
    }
};

test "two side by side keep their own state" {
    var x: Two = .{};
    x.a.opts = .{ .label = "First" };
    x.b.opts = .{ .label = "Second" };
    defer x.a.buf.deinit();
    defer x.b.buf.deinit();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, Two.view), .{ .width = 420, .height = 120 });
    defer t.deinit();
    t.settle(1);
    try t.clickText("Studio");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
    t.key(.backspace);
    t.frame();
    // A click on the other ends this edit, an empty one, and starts that.
    try t.clickText("Office");
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 0), x.a.commits);
    try std.testing.expect(t.hasText("Can't be empty: kept “Studio”."));
    try std.testing.expectEqual(try idOf(&t, .text_field, "Second"), t.ctx.focusedId());
    t.typeText("Lab");
    t.frame();
    t.key(.enter);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), x.b.commits);
    try std.testing.expectEqualStrings("Lab", x.b.text());
    try std.testing.expectEqualStrings("Studio", x.a.text());
    try std.testing.expect(t.hasText("Can't be empty: kept “Studio”."));
    try std.testing.expectEqual(try idOf(&t, .button, "Second"), t.ctx.focusedId());
}

test "Enter starts an edit even when the tooltip and a new error grow the state store" {
    var x: Pane = .of("Studio");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    t.ctx.focusId(try idOf(&t, .button, "Name"));
    // Leave one entry for the tooltip. The error then moves the store
    // before the control records that Enter started an edit.
    const cap = t.ctx.memory.capacity();
    const limit = cap * std.hash_map.default_max_load_percentage / 100;
    var i: usize = 0;
    while (t.ctx.memory.count() + 1 < limit) : (i += 1) {
        _ = t.ctx.state(struct { x: u8 = 0 }, t.ctx.print("extra-{d}", .{i}));
    }
    x.opts.error_text = "Failed to save";
    t.ctx.input.key = .enter;
    try t.hoverText("Studio");
    try std.testing.expect(t.ctx.memory.capacity() > cap);
    t.settle(1);
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
}

test "with spelling, a misspelled word is marked while the text is edited, and without it none is" {
    const T = struct {
        buf: ui.TextBuffer = .{},
        spelling: bool,
        words: []const []const u8 = &.{"teh"},
        fn view(x: *@This(), c: *ui.Context) void {
            c.spell_check = ui.text_spell.wordList(&x.words);
            _ = editableText(c, "teh cat", &x.buf, .{ .spelling = x.spelling });
        }
    };
    for ([_]bool{ true, false }) |spelling| {
        var x: T = .{ .spelling = spelling };
        defer x.buf.deinit();
        var t: ui.Tester = undefined;
        try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 320, .height = 80 });
        defer t.deinit();
        t.settle(1);
        try t.clickText("teh cat");
        t.settle(1);
        try std.testing.expectEqual(@as(usize, if (spelling) 1 else 0), t.ctx.focused_text.?.misspellings.len);
    }
}

test "Escape for another field leaves the text being edited; for its own, it puts the text back" {
    var x = Pane.of("Draft");
    defer x.buf.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    try clickOn(&t, .button, "Name");
    t.typeText("Revised");
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
    const field = x.buf.last_id;
    t.ctx.input.ops_field = field ^ 1;
    t.textOps(&.{.{ .command = .cancel }});
    try std.testing.expectEqual(@as(usize, 1), try fields(&t));
    t.ctx.input.ops_field = field;
    t.textOps(&.{.{ .command = .cancel }});
    try std.testing.expectEqual(@as(usize, 0), try fields(&t));
}
