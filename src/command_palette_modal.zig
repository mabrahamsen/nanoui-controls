//! A command palette's window while the palette is open. A screen reader
//! can send a press before the palette is drawn and find other controls
//! after it, so the scope starts before the view and ends after it.
const ui = @import("ui.zig");
const editor = @import("editor.zig");
const core = @import("core.zig");
const CommandPalette = @import("command_palette.zig").CommandPalette;

/// What the view hands the palette in this build and what it gets back.
pub const State = struct {
    press: u64,
    host: ?u32 = null,
};

/// The view with a palette over it.
pub const Scope = struct {
    c: *ui.Context,
    palette: *CommandPalette,

    /// Leaves just the open palette in the screen reader's tree.
    pub fn end(s: Scope) void {
        const p = s.palette;
        defer p.scope = null;
        if (!p.open) return;
        if (p.scope.?.host) |host| {
            hideOthers(s.c, host);
            s.c.focusId(editor.id(&p.query));
        }
    }
};

/// Holds a screen reader's press for the palette, even if another
/// control is drawn first. nanoui may already have given that control
/// the keyboard as it began the frame.
pub fn begin(p: *CommandPalette, c: *ui.Context) Scope {
    p.scope = .{ .press = if (p.open or p.was_open) core.takePalettePress(c) else 0 };
    if (p.was_open and p.open) core.moveFocus(c, editor.id(&p.query));
    return .{ .c = c, .palette = p };
}

/// The press for a row. Without a scope we can hide only what has been
/// drawn so far and take only a press that hasn't already acted.
pub fn enter(p: *CommandPalette, c: *ui.Context, host: u32) u64 {
    if (!p.open) {
        if (p.drawn) ui.access.hide(c, host);
        return 0;
    }
    if (p.scope) |*s| {
        s.host = host;
        return s.press;
    }
    hideOthers(c, host);
    return core.takePalettePress(c);
}

/// Hide the siblings of the palette and of each box holding it. This
/// leaves its own tree intact even deep in a layout.
fn hideOthers(c: *ui.Context, host: u32) void {
    var child = host;
    while (child != 0) {
        const parent = c.node(child).parent;
        var siblings = core.children(c, parent);
        while (siblings.next()) |i| if (i != child) {
            ui.access.hide(c, i);
        };
        child = parent;
    }
}
