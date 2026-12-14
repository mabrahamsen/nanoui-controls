//! A view's page, the same in every view: it scrolls, its title and a
//! line on what it shows at the top, then its sections, each a caption
//! over what it holds, in a column no wider than reads well.
//!
//!     const p = page.open(c, "Feedback", "What the controls say while something happens.");
//!     defer p.end();
//!     {
//!         const s = page.section(c, "Progress", "Known, and not yet known.");
//!         defer s.end();
//!         controls.progress(c, 0.4, .{});
//!     }
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;

/// The widest a page's column is, in points.
pub const max_width = 880;

/// A page open for its sections; `end` closes it.
pub const Page = struct {
    scroll: ui.Div,
    column: ui.Div,

    pub fn end(p: Page) void {
        p.column.end();
        p.scroll.end();
    }
};

/// Opens a page titled `title`, `about` under it.
pub fn open(c: *ui.Context, title: []const u8, about: []const u8) Page {
    const t = controls.custom.tokens(c);
    const scroll = ui.div(c).column().sizeFull().scrollY().itemsCenter();
    const column = ui.div(c).column().wFull().maxW(max_width).px(28).pt(24).pb(32).gap(22);
    {
        const head = ui.div(c).column().gap(4);
        defer head.end();
        ui.text(c, title, .{ .size = controls.custom.textSize(.lg) + 8, .weight = .bold, .color = t.foreground });
        if (about.len > 0) ui.text(c, about, .{ .size = controls.custom.textSize(.md), .color = t.muted, .wrap = true });
    }
    return .{ .scroll = scroll, .column = column };
}

/// Opens a page as `open` does that doesn't scroll, for a view that
/// fills the pane and scrolls itself (a grid): its column takes the
/// pane's height, the heading at its top.
pub fn openFixed(c: *ui.Context, title: []const u8, about: []const u8) Page {
    const t = controls.custom.tokens(c);
    const scroll = ui.div(c).column().sizeFull().itemsCenter();
    const column = ui.div(c).column().wFull().hFull().maxW(max_width + 280).px(28).pt(24).pb(20).gap(16);
    {
        const head = ui.div(c).column().gap(4);
        defer head.end();
        ui.text(c, title, .{ .size = controls.custom.textSize(.lg) + 8, .weight = .bold, .color = t.foreground });
        if (about.len > 0) ui.text(c, about, .{ .size = controls.custom.textSize(.md), .color = t.muted, .wrap = true });
    }
    return .{ .scroll = scroll, .column = column };
}

/// A section of a page: `title` as a caption, `about` beside it in a
/// line, then a column for what it holds; the caller ends it.
pub fn section(c: *ui.Context, title: []const u8, about: []const u8) ui.Div {
    const t = controls.custom.tokens(c);
    const s = ui.div(c).column().wFull().gap(10);
    {
        const head = ui.div(c).column().gap(2);
        defer head.end();
        controls.caption(c, title, .{});
        if (about.len > 0) ui.text(c, about, .{ .size = controls.custom.textSize(.sm), .color = t.muted, .wrap = true });
    }
    return s;
}

/// A row of what a section holds, wrapping, its items centred on a line.
pub fn row(c: *ui.Context) ui.Div {
    return ui.div(c).row().wFull().wrapRows(10).gap(10).itemsCenter();
}
