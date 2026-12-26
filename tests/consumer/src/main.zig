//! A view with a few of the library's controls, drawn in a frame.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const controls = @import("nanoui_controls");

const App = struct {
    page: usize = 0,
    range: usize = 0,
    search: ui.TextBuffer = .{},
    field: ui.TextFieldResult = .{},

    fn view(app: *App, c: *ui.Context) void {
        const box = ui.div(c).column().gap(8).p(12);
        defer box.end();
        controls.pill(c, "RUNNING", .{ .status = .success });
        _ = controls.segmented(c, &.{ .{ .label = "Day" }, .{ .label = "Week" } }, &app.range, .{});
        _ = controls.pager(c, &app.page, 5, .{});
        app.field = controls.inputBox(c, &app.search, .{ .label = "Search" }).field;
    }
};

test "the controls draw in the app's own nanoui" {
    var app: App = .{};
    defer app.search.deinit();
    app.search.focus();
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&app, App.view), .{ .width = 400, .height = 200 });
    defer t.deinit();
    t.settle(1);
    try std.testing.expect(t.hasText("RUNNING"));
    try std.testing.expect(t.hasText("Week"));
    try std.testing.expect(app.field.focused);
    t.typeText("July");
    try std.testing.expectEqualStrings("July", app.search.text());
}
