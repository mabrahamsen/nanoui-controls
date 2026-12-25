//! The command palette's tests: its key opening and closing it, the
//! keyboard kept in the query and given back, the items listed under
//! their groups and found and ranked as words are typed, the letters
//! found lit, the keys and the pointer, an input method's keys, the
//! highlight following its item, the list scrolling to it, what a screen
//! reader hears, the motion, and keys written as each platform writes
//! them.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const buttons = @import("buttons.zig");
const palette_mod = @import("command_palette.zig");
const commandPalette = palette_mod.commandPalette;
const CommandPalette = palette_mod.CommandPalette;
const Item = palette_mod.Item;
const Options = palette_mod.Options;
const testing = std.testing;

const cmd_k: ui.Shortcut = .{ .key = 'k', .cmd = true };

const views = [_]Item{
    .{ .title = "Grid", .group = "Go to", .icon = "square.grid.3x3", .keywords = "table rows" },
    .{ .title = "Form", .group = "Go to" },
    .{ .title = "Sign in", .group = "Account", .detail = "With a work account", .keywords = "login log on" },
    .{ .title = "Reload", .group = "Actions", .key = .{ .key = 'r', .cmd = true } },
    .{ .title = "Delete everything", .group = "Actions", .disabled = true },
    .{ .title = "Charts", .group = "Go to" },
};

/// A button behind the palette, which has the keyboard before it opens,
/// a list behind it that scrolls, and the palette.
const App = struct {
    palette: CommandPalette = .{},
    items: []const Item = &views,
    opts: Options = .{ .placeholder = "Go to or do…" },
    chosen: ?usize = null,
    behind_clicks: usize = 0,
    behind_list: u64 = 0,

    fn view(x: *App, c: *ui.Context) void {
        const root = ui.div(c).column().sizeFull().p(10).gap(8);
        defer root.end();
        if (buttons.button(c, "Behind", .{}).clicked) x.behind_clicks += 1;
        const back = ui.div(c).column().wFull().h(120).scrollY();
        x.behind_list = c.node(back.index).id;
        for (0..30) |i| ui.text(c, c.print("Line {d}", .{i}), .{});
        back.end();
        const items: []const Item = if (x.palette.isShown()) x.items else &.{};
        if (commandPalette(c, &x.palette, items, x.opts)) |i| x.chosen = i;
    }
};

fn start(t: *ui.Tester, x: *App) !void {
    try t.init(testing.allocator, .init(x, App.view), .{ .width = 640, .height = 560 });
    t.settle(1);
}

fn tree(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena.allocator(), &list);
    return list.items;
}

/// The options a screen reader hears, in order, joined by commas; the
/// highlighted one in brackets.
fn options(t: *ui.Tester, arena: *std.heap.ArenaAllocator) ![]const u8 {
    var out: std.ArrayList(u8) = .empty;
    for (try tree(t, arena)) |e| if (e.role == .option) {
        if (out.items.len > 0) try out.appendSlice(arena.allocator(), ",");
        if (e.selected) try out.append(arena.allocator(), '[');
        try out.appendSlice(arena.allocator(), e.label);
        if (e.selected) try out.append(arena.allocator(), ']');
    };
    return out.items;
}

fn expectOptions(t: *ui.Tester, want: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    try testing.expectEqualStrings(want, try options(t, &arena));
}

/// The option a screen reader hears as selected.
fn expectHighlighted(t: *ui.Tester, want: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    for (try tree(t, &arena)) |e| if (e.role == .option and e.selected) return testing.expectEqualStrings(want, e.label);
    return error.NothingHighlighted;
}

/// The palette's panel, on its layer.
fn panelStyle(t: *ui.Tester) ?ui.Style {
    for (t.ctx.nodes.items) |n| if (n.style.layer == 23) return n.style;
    return null;
}

fn inQuery(x: *const App, t: *const ui.Tester) bool {
    return x.palette.query.last_id != 0 and t.ctx.focusedId() == x.palette.query.last_id;
}

test "its key opens it with the keyboard in the query, listed under groups, and closes it, giving the keyboard back" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    t.key(.tab);
    const behind = t.ctx.focusedId();
    try testing.expect(behind != 0);
    // ⌘K, which nanoui reads as Ctrl+K off the Mac.
    try testing.expect(t.shortcut(cmd_k));
    t.settle(1);
    try testing.expect(x.palette.open and inQuery(&x, &t));
    // Each group together where its first item is, in the caller's order.
    try expectOptions(&t, "[Grid],Form,Charts,Sign in,Reload,Delete everything");
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var headings: usize = 0;
    for (try tree(&t, &arena)) |e| if (e.header and (std.mem.eql(u8, e.label, "Go to") or std.mem.eql(u8, e.label, "Account") or std.mem.eql(u8, e.label, "Actions"))) {
        headings += 1;
    };
    try testing.expectEqual(@as(usize, 3), headings);
    try testing.expect(t.shortcut(cmd_k));
    try testing.expect(!x.palette.open);
    // Fading out, it is still shown, and its items still built.
    try testing.expect(x.palette.isShown());
    t.settle(1);
    try testing.expect(!x.palette.isShown());
    try testing.expectEqual(behind, t.ctx.focusedId());
    try testing.expectEqual(@as(?usize, null), x.chosen);
}

test "words typed find items loosely in titles, then in keywords, groups and details, the best first" {
    const items = [_]Item{
        .{ .title = "Status", .detail = "Last sync an hour ago" },
        .{ .title = "Other", .group = "Sync" },
        .{ .title = "Backups", .keywords = "sync restore" },
        .{ .title = "Show your new clones" },
        .{ .title = "Async jobs" },
        .{ .title = "Sync now" },
        .{ .title = "Settings" },
    };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    t.typeText("sync");
    try expectOptions(&t, "[Sync now],Async jobs,Show your new clones,Backups,Other,Status");
    // Each word must match; spaces alone are nothing typed.
    t.typeText(" now");
    try expectOptions(&t, "[Sync now]");
    x.palette.query.set("   ");
    t.frame();
    try testing.expect(t.findText("Settings") != null);
}

/// The spans of the drawn text `s`.
fn spansOf(t: *ui.Tester, s: []const u8) ![]const ui.Span {
    for (t.ctx.nodes.items) |n| switch (n.content) {
        .text => |tx| if (std.mem.eql(u8, tx.str, s)) return tx.spans,
        else => {},
    };
    return error.TextNotFound;
}

test "the letters found are lit, semibold, in a shade of the accent that reads on the panel, letters of more than one byte whole, with their marks" {
    const items = [_]Item{ .{ .title = "Sign in" }, .{ .title = "Kjøkken" } };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    t.typeText("sgn");
    var spans = try spansOf(&t, "Sign in");
    try testing.expectEqual(@as(usize, 2), spans.len);
    try testing.expectEqual(@as(u32, 0), spans[0].start);
    try testing.expectEqual(@as(u32, 1), spans[0].end);
    try testing.expectEqual(@as(u32, 2), spans[1].start);
    try testing.expectEqual(@as(u32, 4), spans[1].end);
    try testing.expectEqual(@as(?ui.Weight, .semibold), spans[0].weight);
    x.palette.query.set("kjok");
    t.frame();
    spans = try spansOf(&t, "Kjøkken");
    try testing.expectEqual(@as(usize, 1), spans.len);
    try testing.expectEqual(@as(u32, 5), spans[0].end);
    // A letter lit with the mark written after it.
    x.items = &.{.{ .title = "E\u{0301}clair" }};
    x.palette.query.set("ecl");
    t.frame();
    spans = try spansOf(&t, "E\u{0301}clair");
    try testing.expectEqual(@as(usize, 1), spans.len);
    try testing.expectEqual(@as(u32, 0), spans[0].start);
    try testing.expectEqual(@as(u32, 5), spans[0].end);
    x.items = &items;
    // Nothing typed lights nothing.
    x.palette.query.set("");
    t.frame();
    try testing.expectEqual(@as(usize, 0), (try spansOf(&t, "Sign in")).len);
}

test "Up and Down move the highlight past disabled items, round the ends; Page Down by the rows shown; Enter chooses" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.up }));
    // Round from the top to the last that can be chosen, past "Delete".
    try expectOptions(&t, "Grid,Form,Charts,Sign in,[Reload],Delete everything");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.down }));
    try expectOptions(&t, "[Grid],Form,Charts,Sign in,Reload,Delete everything");
    // ⌃N and ⌃P as the text system sends them.
    t.textOps(&.{.{ .command = .move_down }});
    try expectOptions(&t, "Grid,[Form],Charts,Sign in,Reload,Delete everything");
    x.opts.max_rows = 3;
    t.key(.page_down);
    try expectHighlighted(&t, "Sign in");
    t.key(.page_down);
    try expectHighlighted(&t, "Reload");
    t.textOps(&.{.{ .command = .move_up }});
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 2), x.chosen);
    try testing.expect(!x.palette.open);
}

test "Escape and a click on the dimming close it; Tab stays in the query" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    t.key(.tab);
    try testing.expect(inQuery(&x, &t));
    _ = t.shortcut(.{ .key = ui.Shortcut.tab, .shift = true });
    t.textOps(&.{.{ .command = .insert_tab }});
    try testing.expect(inQuery(&x, &t));
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.escape }));
    try testing.expect(!x.palette.open);
    t.settle(1);
    x.palette.show();
    t.settle(1);
    // The button behind, under the dimming, isn't clicked.
    try t.clickText("Behind");
    try testing.expect(!x.palette.open);
    try testing.expectEqual(@as(usize, 0), x.behind_clicks);
    try testing.expectEqual(@as(?usize, null), x.chosen);
}

test "the pointer highlights a row as it moves over it and a click chooses; a press on a heading or a disabled row keeps the keyboard in the query" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try t.hoverText("Charts");
    try expectOptions(&t, "Grid,Form,[Charts],Sign in,Reload,Delete everything");
    try t.clickText("Account");
    try testing.expect(x.palette.open and inQuery(&x, &t));
    try t.clickText("Delete everything");
    try testing.expect(x.palette.open and inQuery(&x, &t));
    try testing.expectEqual(@as(?usize, null), x.chosen);
    try t.clickText("Form");
    try testing.expectEqual(@as(?usize, 1), x.chosen);
    try testing.expect(!x.palette.open);
}

test "letters and Return in one frame choose from what the letters find" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    t.ctx.input.chars = "rel";
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 3), x.chosen);
}

test "letters typed in the frame of a page key or Tab reach the query" {
    for ([_]u21{ ui.Shortcut.page_down, ui.Shortcut.tab }) |key| {
        var x: App = .{};
        defer x.palette.deinit();
        var t: ui.Tester = undefined;
        try start(&t, &x);
        defer t.deinit();
        x.palette.show();
        t.settle(1);
        t.ctx.input.chars = "rel";
        try testing.expect(t.shortcut(.{ .key = key }));
        try testing.expectEqualStrings("rel", x.palette.query.text());
        try testing.expect(inQuery(&x, &t));
    }
}

test "while an input method composes, Return, Escape, Up and Down are its own" {
    const items = [_]Item{ .{ .title = "日本語の資料" }, .{ .title = "Notes" } };
    var x: App = .{ .items = &items };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    t.textOps(&.{.{ .set_marked = .{ .text = "に", .sel_start = 3, .sel_len = 0 } }});
    try testing.expect(x.palette.composition.active);
    _ = t.shortcut(.{ .key = ui.Shortcut.enter });
    _ = t.shortcut(.{ .key = ui.Shortcut.escape });
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    try testing.expect(x.palette.open and x.chosen == null);
    t.textOps(&.{.{ .insert = "日本" }});
    try testing.expect(!x.palette.composition.active);
    try expectOptions(&t, "[日本語の資料]");
    try testing.expect(t.shortcut(.{ .key = ui.Shortcut.enter }));
    try testing.expectEqual(@as(?usize, 0), x.chosen);
}

test "the highlight follows its item as the list changes under it, and a new query starts at the top" {
    var items = views;
    var x: App = .{ .items = items[1..] };
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    _ = t.shortcut(.{ .key = ui.Shortcut.down });
    try expectOptions(&t, "Form,[Charts],Sign in,Reload,Delete everything");
    // An item comes before it.
    x.items = &items;
    t.frame();
    try expectOptions(&t, "Grid,Form,[Charts],Sign in,Reload,Delete everything");
    // It goes: the highlight stays where it was.
    items[5].disabled = true;
    t.frame();
    try expectOptions(&t, "Grid,Form,Charts,[Sign in],Reload,Delete everything");
    t.typeText("o");
    try expectOptions(&t, "[Form],Reload,Sign in,Grid,Delete everything,Charts");
}

test "the list scrolls to keep the highlight in view, and counts what it doesn't list" {
    var many: [40]Item = undefined;
    var names: [40][12]u8 = undefined;
    for (&many, &names, 0..) |*item, *name, i| item.* = .{ .title = std.fmt.bufPrint(name, "Item {d}", .{i}) catch unreachable };
    var x: App = .{ .items = &many };
    x.opts.max_results = 30;
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try testing.expect(t.hasText("10 more"));
    const top = t.findText("Item 0").?.y;
    _ = t.shortcut(.{ .key = ui.Shortcut.up });
    t.settle(1);
    // The last row listed, scrolled into the place of the rows shown.
    const last = t.findText("Item 29").?;
    try testing.expect(last.y > top and last.y < top + 8 * 40);
    try testing.expect(t.findText("Item 0").?.y < top);
    // A new query starts at the top.
    t.typeText("Item");
    t.settle(1);
    try testing.expectEqual(top, t.findText("Item 0").?.y);
}

test "a screen reader hears the field controlling a list of options, each in its place, and what finds nothing" {
    var x: App = .{};
    x.opts.label = "Command";
    x.opts.results_text = "Commands";
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var list_id: u64 = 0;
    var first: u64 = 0;
    for (try tree(&t, &arena)) |e| {
        if (e.role == .listbox) {
            try testing.expectEqualStrings("Commands", e.label);
            list_id = e.id;
        }
        if (e.role == .option and std.mem.eql(u8, e.label, "Grid")) {
            first = e.id;
            try testing.expect(e.selected);
            try testing.expectEqual(@as(u32, 1), e.position);
            try testing.expectEqual(@as(u32, 6), e.set_size);
        }
        if (e.role == .option and std.mem.eql(u8, e.label, "Sign in")) try testing.expectEqualStrings("With a work account", e.value);
        if (e.role == .option and std.mem.eql(u8, e.label, "Delete everything")) try testing.expect(!e.enabled);
    }
    var field_found = false;
    for (try tree(&t, &arena)) |e| if (e.role == .text_field) {
        field_found = true;
        try testing.expectEqualStrings("Command", e.label);
        try testing.expectEqual(list_id, e.controls);
        try testing.expectEqual(first, e.active_descendant);
    };
    try testing.expect(field_found);
    t.typeText("zzz");
    try testing.expectEqualStrings("Nothing matches", t.ctx.access.announcement[0..t.ctx.access.announcement_len]);
    try testing.expect(t.hasText("Nothing matches"));
}

test "the wheel over it or the dimming doesn't scroll what is behind" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    t.scroll(100, 100, -40);
    t.settle(1);
    try testing.expect(ui.scrollOffset(&t.ctx, x.behind_list, .y) > 0);
    ui.setScrollOffset(&t.ctx, x.behind_list, .y, 0);
    x.palette.show();
    t.settle(1);
    t.scroll(100, 100, -40);
    t.settle(1);
    try testing.expectEqual(@as(f32, 0), ui.scrollOffset(&t.ctx, x.behind_list, .y));
}

test "it fades and scales in and out, and with Reduce Motion appears and goes at once" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.frame();
    try testing.expect(panelStyle(&t).?.opacity < 1 and panelStyle(&t).?.scale < 1);
    t.settle(1);
    try testing.expect(panelStyle(&t).?.opacity == 1 and panelStyle(&t).?.scale == 1);
    x.palette.close();
    t.frame();
    t.advance(0.05);
    try testing.expect(x.palette.isShown());
    try testing.expect(panelStyle(&t).?.opacity < 1);
    t.settle(1);
    try testing.expect(!x.palette.isShown() and panelStyle(&t) == null);
    t.ctx.reduce_motion = true;
    x.palette.show();
    t.frame();
    try testing.expect(panelStyle(&t).?.opacity == 1 and panelStyle(&t).?.scale == 1);
    x.palette.close();
    t.frame();
    try testing.expect(!x.palette.isShown());
}

test "a key is written as the Mac writes it, and as other platforms do, Command as Control" {
    const T = struct {
        fn view(_: *@This(), _: *ui.Context) void {}
    };
    var v: T = .{};
    var t: ui.Tester = undefined;
    try t.init(testing.allocator, .init(&v, T.view), .{ .width = 100, .height = 100 });
    defer t.deinit();
    const c = &t.ctx;
    try testing.expectEqualStrings("⌘R", palette_mod.keyTextOn(c, .{ .key = 'r', .cmd = true }, true));
    try testing.expectEqualStrings("Ctrl+R", palette_mod.keyTextOn(c, .{ .key = 'r', .cmd = true }, false));
    try testing.expectEqualStrings("⌃⌥⇧⌘K", palette_mod.keyTextOn(c, .{ .key = 'k', .cmd = true, .ctrl = true, .alt = true, .shift = true }, true));
    try testing.expectEqualStrings("Ctrl+Alt+Shift+K", palette_mod.keyTextOn(c, .{ .key = 'k', .cmd = true, .ctrl = true, .alt = true, .shift = true }, false));
    try testing.expectEqualStrings("⇧↩", palette_mod.keyTextOn(c, .{ .key = ui.Shortcut.enter, .shift = true }, true));
    try testing.expectEqualStrings("Shift+Enter", palette_mod.keyTextOn(c, .{ .key = ui.Shortcut.enter, .shift = true }, false));
    try testing.expectEqualStrings("Alt+F5", palette_mod.keyTextOn(c, .{ .key = ui.Shortcut.f(5), .alt = true }, false));
    try testing.expectEqualStrings("Ctrl+Space", palette_mod.keyTextOn(c, .{ .key = ' ', .ctrl = true }, false));
}

test "commands and an input method's text for another field leave the palette be" {
    var x: App = .{};
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try testing.expect(inQuery(&x, &t));
    const query = x.palette.query.last_id;
    for ([_]ui.Command{ .insert_newline, .cancel, .move_down, .insert_tab }) |command| {
        const active = x.palette.active;
        t.ctx.input.ops_field = query ^ 1;
        t.textOps(&.{.{ .command = command }});
        try testing.expect(x.palette.open and x.chosen == null);
        try testing.expectEqual(active, x.palette.active);
    }
    // Its text is composed in that field, and stays in the frame's typing.
    t.ctx.input.ops_field = query ^ 1;
    t.textOps(&.{.{ .set_marked = .{ .text = "x", .sel_start = 1, .sel_len = 0 } }});
    try testing.expect(!x.palette.composition.active);
    // For the query, they are the palette's.
    t.ctx.input.ops_field = query;
    t.textOps(&.{.{ .command = .insert_newline }});
    try testing.expect(x.chosen != null);
}

test "zero results allowed counts every match and keeps all rows out of reach" {
    var x: App = .{};
    x.opts.max_results = 0;
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try testing.expect(t.hasText("6 more"));
    try expectOptions(&t, "");
    t.typeText("Reload");
    try testing.expect(t.hasText("1 more"));
    try testing.expect(!t.hasText("Nothing matches"));
    t.key(.down);
    t.key(.enter);
    try testing.expect(x.palette.open and x.chosen == null and x.palette.active == null);
}

test "a partial group with mixed ids keeps the selection safe when the lit row disappears on Enter" {
    var items = [_]Item{
        .{ .title = "One", .group = "A" },
        .{ .title = "Two", .group = "B", .id = 42 },
        .{ .title = "Four", .group = "B" },
        .{ .title = "One", .group = "A", .disabled = true },
        .{ .title = "Three", .group = "C" },
        .{ .title = "Five", .group = "B" },
    };
    var x: App = .{ .items = &items };
    x.opts.max_results = 4;
    defer x.palette.deinit();
    var t: ui.Tester = undefined;
    try start(&t, &x);
    defer t.deinit();
    x.palette.show();
    t.settle(1);
    try expectOptions(&t, "[One],One,Two,Four");
    try testing.expect(t.hasText("2 more"));
    t.key(.down);
    try expectOptions(&t, "One,One,[Two],Four");
    // Remove Two, preserving the order of the remaining items.
    std.mem.copyForwards(Item, items[1..5], items[2..]);
    x.items = items[0..5];
    t.key(.enter);
    try testing.expect(x.palette.open and x.chosen == null);
    try expectOptions(&t, "One,One,[Four],Five");
    try testing.expect(t.hasText("1 more"));
    t.key(.enter);
    try testing.expectEqual(@as(?usize, 1), x.chosen);
}
