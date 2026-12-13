//! A callout: an icon and text that wraps, in a box tinted in the icon's
//! color, in the flow of a page: a warning, a finding, a rule met or not.
//! The kit's `alert` with its title optional, the text in the theme's
//! text color, and the icon, the tint and the box (`card`) the caller's to
//! set.
//!
//!     controls.callout(c, "That folder doesn't exist.", .{ .status = .warning });
//!     if (controls.callout(c, "The server stopped.", .{ .status = .danger, .closable = true })) dismissed = true;
//!
//!     var r = controls.calloutOpen(c, "Couldn't reach the server.", .{ .status = .danger, .closable = true });
//!     if (kit.button(c, "Retry", .{ .size = .sm }).clicked) retry();
//!     if (r.end()) dismissed = true;
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const design = @import("design.zig");
const parts = @import("parts.zig");
const buttons = @import("buttons.zig");
const focus = @import("focus.zig");
const surface = @import("surface.zig");
const Surface = surface.Surface;

pub const Options = struct {
    /// The color and icon, as the kit's statuses; neutral takes the
    /// theme's accent and an info icon.
    status: theme.Status = .neutral,
    /// The icon's, the tint's and the border's color, over the status's.
    color: ?ui.Color = null,
    /// An SF Symbol, over the status's.
    icon: ?[]const u8 = null,
    /// The icon's color, used as given, over `color` and the status's: for
    /// an icon that says what the tint doesn't (a check on a neutral box).
    icon_color: ?ui.Color = null,
    /// A line above the text, semibold, wrapping as the text does when it
    /// is long.
    title: []const u8 = "",
    /// The title's size in points; null takes the text's.
    title_size: ?f32 = null,
    /// A close button at its end; `callout` returns true when it is
    /// clicked. `calloutOpen` draws none: its caller draws one after its
    /// own.
    closable: bool = false,
    /// The close button's tooltip, and its name to a screen reader.
    close_text: []const u8 = "Close",
    /// Said by a screen reader when it appears or its text changes, for
    /// one that comes up after something happened. Null says a danger or
    /// a warning callout, and not others.
    announce: ?bool = null,
    /// The text's color; null takes the theme's text.
    text_color: ?ui.Color = null,
    /// The icon by the text's first line (`top`), or its middle; null is
    /// the top with a title, else the middle.
    icon_align: ?enum { top, middle } = null,
    /// The text's size, as the kit's alert: the kit's text at that size.
    /// nanoui's zoom scales it; `scale` doesn't.
    size: theme.Size = .sm,
    /// The text's size in points, over `size`'s.
    text_size: ?f32 = null,
    /// The icon's size, in points before `scale`.
    icon_size: f32 = 13,
    /// No box: the icon and the text alone, without tint, border or
    /// padding, for a note among other content. What `card` gives still
    /// goes over it.
    plain: bool = false,
    /// How opaque the tint and the border are, from 0 (clear) to 1; the
    /// card's `fill` and `border` go over them.
    tint_opacity: f32 = 0.06,
    border_opacity: f32 = 0.25,
    /// The box: tinted in the status's color, the theme's radius, 12
    /// points of padding across and 8 down, 10 after the icon, and as wide
    /// as its parent, unless it says. A width of `.auto` takes its
    /// content's. A glow takes the status's color.
    card: Surface = .{},
    /// Multiplies every length but the text's size, for an app that zooms
    /// its layout along with `c.setZoom`.
    scale: f32 = 1,
};

/// A callout saying `text`; true when its close button is clicked.
/// Closed from the keys, the keyboard goes back to the stop for Tab
/// before it, so the next Tab goes on to what followed it.
pub fn callout(c: *ui.Context, text: []const u8, opts: Options) bool {
    var r = calloutOpen(c, text, opts);
    return r.end();
}

/// A callout open after its text, for more at its end, such as a button:
/// `end` draws the close button after it, with `closable`.
pub const CalloutOpen = struct {
    c: *ui.Context,
    box: ui.Div,
    opts: Options,

    /// Ends the callout, its close button last with `closable`; true when
    /// that was clicked. Closed from the keys, the keyboard goes back to
    /// the stop for Tab before it, as `callout`'s does.
    pub fn end(r: *CalloutOpen) bool {
        defer r.box.end();
        if (!r.opts.closable) return false;
        const x = buttons.closeButton(r.c, r.opts.close_text, false, r.opts.scale);
        if (focus.byKeys(r.c, x)) focus.stepBack(r.c, x.id);
        return x.clicked;
    }
};

/// A callout, left open after its text for more, such as a button at its
/// end; `end` ends it, with its close button with `closable`. The text
/// takes the room the rest leaves.
pub fn calloutOpen(c: *ui.Context, text: []const u8, opts: Options) CalloutOpen {
    const k = opts.scale;
    const t = theme.tokens(c);
    const col = parts.statusColor(t, opts.status, opts.color, .accent);
    const icon = opts.icon orelse parts.statusIcon(opts.status);
    const size = opts.text_size orelse design.text(opts.size);
    const said = if (opts.title.len > 0) c.print("{s}. {s}", .{ opts.title, text }) else text;
    if (opts.announce orelse (opts.status == .danger or opts.status == .warning)) parts.announceOnce(c, said);
    // Plain, its own look has no tint, border, padding or corners.
    const box = !opts.plain;
    var r = surface.open(c, opts.card, .{
        .fill = if (box) col.alpha(opts.tint_opacity) else null,
        .border = if (box) col.alpha(opts.border_opacity) else null,
        .radius = if (box) null else 0,
        .px = if (box) 12 else 0,
        .py = if (box) 8 else 0,
        .gap = 10,
        .color = col,
        .scale = k,
    }).row();
    // With a title, the icon stays by it, as the kit's alert's does.
    const top = if (opts.icon_align) |a| a == .top else opts.title.len > 0;
    r = if (top) r.itemsStart() else r.itemsCenter();
    ui.icon(c, icon, .{ .size = opts.icon_size * k, .color = opts.icon_color orelse col });
    // Growing, so the text takes the room and wraps within it. One element
    // to a screen reader: the title and the text.
    const body = ui.div(c).column().grow().gap(2 * k);
    if (opts.title.len > 0) ui.text(c, opts.title, .{ .size = opts.title_size orelse size, .weight = .semibold, .wrap = true, .color = t.foreground });
    ui.text(c, text, .{ .size = size, .wrap = true, .color = opts.text_color orelse t.foreground });
    body.end();
    ui.access.describe(c, body.index, .{ .role = .static_text, .label = said });
    return .{ .c = c, .box = r, .opts = opts };
}

test {
    _ = @import("callout_tests.zig");
}
