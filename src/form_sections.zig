//! A form's sections: its headings, plain or folding, the cards a grouped
//! form puts their rows in, and notes under them. Part of `form.zig`, not
//! a control of its own.
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const focus = @import("focus.zig");
const parts = @import("parts.zig");
const surface = @import("surface.zig");
const form_mod = @import("form.zig");
const shape_mod = @import("shape.zig");
const Form = form_mod.Form;
const HeadingOptions = form_mod.HeadingOptions;

/// The rows of a folding heading's section: a box clipped to the share of
/// their height it is open, and the rows in it.
/// A folding heading's rows, while they show: the box eased to their
/// height, and the rows in it.
pub const Fold = struct {
    body: ui.Div,
    rows: ui.Div,
};

/// A heading over the rows after it (`Form.heading`).
pub fn heading(f: *Form, title: []const u8, opts: HeadingOptions) void {
    closeSection(f);
    head(f, title, "", opts, null);
}

/// A heading that folds the rows after it (`Form.foldingHeading`): true
/// while they show, eased open and closed.
pub fn foldingHeading(f: *Form, title: []const u8, open: *bool, opts: HeadingOptions) bool {
    const c = f.c;
    closeSection(f);
    const key = keyOf(f, title);
    head(f, title, key, opts, open);
    // How far open, easing, keyed as its heading wherever it is in the form.
    ui.key(c, c.print("fold-{s}", .{key}));
    const shown = ui.motion.number(c, "fold", if (open.*) 1 else 0, .{ .tween = .{ .duration = design.motion.fold, .ease = .ease_in_out } });
    core.endKey(c);
    if (!open.* and shown < 0.001) return false;
    ui.key(c, c.print("fold-body-{s}", .{key}));
    const body = ui.div(c).column().wFull().clip();
    // The rows' box, as the last frame laid it out: the body's only child.
    if (shown < 0.999) if (c.rects.get(c.peekId(null))) |r| {
        c.node(body.index).style.height = .{ .px = r.h * shown };
        c.node(body.index).style.opacity = shown;
    };
    const rows = ui.div(c).column().wFull().gap(f.opts.row_gap * f.opts.scale);
    f.fold = .{ .body = body, .rows = rows };
    return true;
}

/// The key of the folding heading `title`: by its title, so it keeps its
/// keyboard and its easing as rows above it come and go, and by its place
/// among those of the same title.
fn keyOf(f: *Form, title: []const u8) []const u8 {
    const c = f.c;
    const first = c.print("form-heading-{s}", .{title});
    var key = first;
    var n: usize = 2;
    while (core.madeId(c, c.peekId(key), f.box.index)) : (n += 1) key = c.print("{s}-{d}", .{ first, n });
    return key;
}

/// Muted text under a section's rows (`Form.note`).
pub fn note(f: *Form, text: []const u8) void {
    const c = f.c;
    const k = f.opts.scale;
    closeCard(f);
    const n = ui.div(c).wFull().px(if (f.opts.grouped) cardPadding(f) else 0).pt(if (f.opts.grouped) 0 else 2 * k);
    defer n.end();
    ui.text(c, text, .{ .size = design.text(f.opts.size) - 1.5, .color = theme.tokens(c).muted, .wrap = true });
    // The rows after it start a card of their own, with no line above.
    f.any = false;
    f.started = true;
}

/// A heading's title, a chevron after it if it folds (`open`), its box
/// then keyed by `key`, and its description under it.
fn head(f: *Form, title: []const u8, key: []const u8, opts: HeadingOptions, open: ?*bool) void {
    const c = f.c;
    const k = f.opts.scale;
    const t = theme.tokens(c);
    const text = design.text(f.opts.size);
    const tint: ?ui.Color = if (opts.status == .neutral) null else theme.statusColor(t, opts.status);
    f.card_border = if (tint) |col| col.alpha(design.wash.edge) else null;
    if (open != null) ui.key(c, key);
    // Grouped, in line with the labels in the card under it.
    var h = ui.div(c).column().wFull().gap(2 * k).px(if (f.opts.grouped) cardPadding(f) else 0).pt(if (f.started) @round(text * 1.2) * k else 0).pb(@round(text * 0.25) * k);
    defer h.end();
    f.started = true;
    f.any = false;
    var hovered = false;
    if (open) |o| {
        const it = focus.button(c, h.index, true);
        hovered = it.hovered;
        if (it.hovered) core.hand(c, true);
        if (focus.showRing(c, it.focused)) h = h.border(focus.ring(c)).borderW(focus.ringWidth(c)).rounded(shape_mod.corner(@max(0, t.radius - 2)) * k);
        if (it.clicked) {
            o.* = !o.*;
            c.changed = true;
        }
        // One element: a button that says whether it is open, its
        // description read after it.
        ui.access.describe(c, h.index, .{ .role = .button, .label = title, .value = if (o.*) f.opts.expanded_text else f.opts.collapsed_text, .hint = opts.description, .header = true });
    }
    {
        const line = ui.div(c).row().wFull().itemsCenter().gap(6 * k);
        defer line.end();
        ui.text(c, title, .{ .size = text - 0.5, .weight = .semibold, .color = if (tint) |col| parts.readable(t, col, 0) else t.foreground });
        if (open) |o| {
            ui.spacer(c);
            ui.icon(c, if (o.*) "chevron.down" else "chevron.right", .{ .size = (text - 3.5) * k, .color = if (hovered) t.foreground else t.muted });
        } else ui.access.describe(c, line.index, .{ .role = .static_text, .label = title, .header = true });
    }
    if (opts.description.len > 0) {
        const d = ui.div(c).wFull();
        defer d.end();
        ui.text(c, opts.description, .{ .size = text - 1.5, .color = t.muted, .wrap = true });
    }
}

/// Room inside a card, either side of its rows, in points.
pub fn cardPadding(f: *const Form) f32 {
    return (f.opts.card.px orelse ownPadding(f)) * f.opts.scale;
}

/// The card's own room across, as the labels' size says, before `scale`.
fn ownPadding(f: *const Form) f32 {
    return @round(design.text(f.opts.size) * 0.9);
}

/// Opens a card for the rows to come, if the form is grouped and none is.
pub fn openCard(f: *Form) void {
    if (!f.opts.grouped or f.card != null) return;
    const t = theme.tokens(f.c);
    f.card = surface.open(f.c, f.opts.card, .{
        .fill = t.surface,
        .border = f.card_border orelse t.border,
        .px = ownPadding(f),
        .py = 4,
        .gap = f.opts.row_gap,
        .scale = f.opts.scale,
    });
}

/// Ends the open card, if any.
pub fn closeCard(f: *Form) void {
    if (f.card) |card| card.end();
    f.card = null;
}

/// Ends the open section: its card, and its fold.
pub fn closeSection(f: *Form) void {
    closeCard(f);
    if (f.fold) |fold| {
        fold.rows.end();
        fold.body.end();
    }
    f.fold = null;
}
