//! Tests of how a form's row names its control to a screen reader: a
//! text field named by the row's label whatever its own name, which then
//! goes in its hint, and a control of another kind as before.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const form = @import("form.zig").form;
const inputBox = @import("input_box.zig").inputBox;

/// A row of a text field with a placeholder, one of an `inputBox` with a
/// label of its own, and one of a toggle with a name of its own.
const Fields = struct {
    office: ui.TextBuffer = .{},
    search: ui.TextBuffer = .{},
    on: bool = false,
    placeholder: []const u8 = "Office",
    required: bool = false,
    err: []const u8 = "",
    disabled: bool = false,
    /// The first row's label.
    label: []const u8 = "Name",

    fn view(x: *Fields, c: *ui.Context) void {
        const root = ui.div(c).column().w(400);
        defer root.end();
        var f = form(c, .{});
        {
            const r = f.row(x.label, .{ .info = "Where you work.", .required = x.required, .err = x.err });
            _ = ui.textField(c, &x.office, .{ .placeholder = x.placeholder, .width = .fill });
            r.end();
        }
        {
            const r = f.row("Filter", .{});
            _ = inputBox(c, &x.search, .{ .placeholder = "Search", .label = "Search the files", .disabled = x.disabled });
            r.end();
        }
        {
            const r = f.row("Notify", .{});
            _ = ui.toggle(c, "Email me", &x.on);
            r.end();
        }
        f.end();
    }

    fn deinit(x: *Fields) void {
        x.office.deinit();
        x.search.deinit();
    }
};

fn start(x: *Fields, t: *ui.Tester) !void {
    try t.init(std.testing.allocator, .init(x, Fields.view), .{ .width = 420, .height = 300 });
    t.settle(1);
}

fn elements(t: *ui.Tester, arena: std.mem.Allocator) ![]const ui.access.Element {
    var list: std.ArrayList(ui.access.Element) = .empty;
    try ui.access.tree(&t.ctx, arena, &list);
    return list.items;
}

test "a row's text field is named by the row's label, its placeholder and the label's hint after it in its hint" {
    var x: Fields = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    // The field, not the label on its own.
    try std.testing.expectEqual(ui.access.Role.text_field, list[0].role);
    try std.testing.expectEqualStrings("Name", list[0].label);
    try std.testing.expectEqualStrings("Office, Where you work.", list[0].hint);
    for (list) |e| try std.testing.expect(!(e.role == .static_text and std.mem.eql(u8, e.label, "Name")));
    // Required, and with an error first.
    x.required = true;
    x.err = "Needs a name.";
    t.settle(1);
    const named = (try elements(&t, arena.allocator()))[0];
    try std.testing.expectEqualStrings("Name, required", named.label);
    try std.testing.expectEqualStrings("Needs a name., Office, Where you work.", named.hint);
}

test "a placeholder that is the label isn't said again, and a field with none takes the label" {
    var x: Fields = .{ .placeholder = "name" };
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    var field = (try elements(&t, arena.allocator()))[0];
    try std.testing.expectEqualStrings("Name", field.label);
    try std.testing.expectEqualStrings("Where you work.", field.hint);
    x.placeholder = "";
    t.settle(1);
    field = (try elements(&t, arena.allocator()))[0];
    try std.testing.expectEqualStrings("Name", field.label);
    try std.testing.expectEqualStrings("Where you work.", field.hint);
}

test "an inputBox's label goes in its hint under the row's, typing in it or disabled" {
    var x: Fields = .{};
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    for ([_]bool{ false, true }) |disabled| {
        x.disabled = disabled;
        t.settle(1);
        var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
        defer arena.deinit();
        const list = try elements(&t, arena.allocator());
        try std.testing.expectEqual(ui.access.Role.text_field, list[1].role);
        try std.testing.expectEqualStrings("Filter", list[1].label);
        try std.testing.expectEqualStrings("Search the files", list[1].hint);
    }
}

test "a row whose control isn't a text field and has a name keeps it, the label heard on its own; a row with no label leaves a field its name" {
    var x: Fields = .{ .label = "" };
    defer x.deinit();
    var t: ui.Tester = undefined;
    try start(&x, &t);
    defer t.deinit();
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const list = try elements(&t, arena.allocator());
    try std.testing.expectEqual(@as(usize, 4), list.len);
    try std.testing.expectEqualStrings("Office", list[0].label);
    try std.testing.expectEqualStrings("", list[0].hint);
    try std.testing.expectEqual(ui.access.Role.static_text, list[2].role);
    try std.testing.expectEqualStrings("Notify", list[2].label);
    try std.testing.expectEqual(ui.access.Role.switch_toggle, list[3].role);
    try std.testing.expectEqualStrings("Email me", list[3].label);
    try std.testing.expectEqualStrings("", list[3].hint);
}
