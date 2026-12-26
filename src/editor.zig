//! Single-line editing inside a control's own frame. nanoui handles
//! selection, composing text, undo, the clipboard and accessibility.
const ui = @import("nanoui").ui;

/// The vertical inset of a bare field, also used by text at rest.
pub const inset: f32 = 2;

pub const Options = struct {
    label: []const u8,
    placeholder: []const u8,
    size: f32,
    weight: ui.Weight = .regular,
    mono: bool = false,
    password: bool = false,
    spelling: bool = false,
    caret_color: ?ui.Color = null,
};

/// Edits the buffer in the space left by the control.
pub fn draw(c: *ui.Context, buffer: *ui.TextBuffer, opts: Options) ui.TextFieldResult {
    return ui.textField(c, buffer, .{
        .bare = true,
        .width = .fill,
        .placeholder = opts.placeholder,
        .label = opts.label,
        .size = opts.size,
        .weight = opts.weight,
        .mono = opts.mono,
        .password = opts.password,
        .spelling = opts.spelling,
        .caret_color = opts.caret_color,
    });
}

/// The field that last drew this buffer, or zero before its first frame.
pub fn id(buffer: *const ui.TextBuffer) u64 {
    return buffer.last_id;
}

/// Starts a rename with the whole name selected.
pub fn selectAll(buffer: *ui.TextBuffer) void {
    buffer.want_selection = .{ 0, buffer.text().len };
    buffer.focus();
}

test "a focused buffer follows its field when the box around it changes" {
    const std = @import("std");
    const T = struct {
        buffer: ui.TextBuffer = .{},
        nested: bool = false,
        fn view(x: *@This(), c: *ui.Context) void {
            const box = if (x.nested) ui.div(c).wFull() else null;
            defer if (box) |b| b.end();
            _ = draw(c, &x.buffer, .{ .label = "Name", .placeholder = "", .size = 14 });
        }
    };
    var x: T = .{};
    defer x.buffer.deinit();
    try std.testing.expectEqual(@as(u64, 0), id(&x.buffer));
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, T.view), .{ .width = 200, .height = 80 });
    defer t.deinit();
    x.buffer.set("Before");
    selectAll(&x.buffer);
    t.settle(1);
    const before = id(&x.buffer);
    try std.testing.expect(before != 0 and before == t.ctx.focusedId());
    x.nested = true;
    t.settle(1);
    try std.testing.expect(id(&x.buffer) != before);
    try std.testing.expectEqual(id(&x.buffer), t.ctx.focusedId());
    t.typeText("After");
    try std.testing.expectEqualStrings("After", x.buffer.text());
}
