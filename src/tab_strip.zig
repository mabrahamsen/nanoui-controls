//! A tab strip: tabs that read as tabs, each a name with a count in a
//! badge, the chosen one in full text with an accent bar under it, all on
//! a rule. It takes the keyboard (one stop for Tab, the arrows
//! choosing), and shows counts, a spinner while a count loads, and an
//! alert.
//!
//!     const tabs = [_]controls.Choice{
//!         .{ .label = "Reviews", .count = 3 },
//!         .{ .label = "Failed runs", .count = 1, .alert = true },
//!         .{ .label = "Work", .loading = true },
//!     };
//!     if (controls.tabStrip(c, &tabs, &s.tab, .{})) s.scrollToTop();
//!
//! `tabStripOf` keeps the chosen tab as a value of an enum, and
//! `tabStripOpen` leaves the tabs' line open for a button at its end.
//!
//! Tabs too many for the strip scroll sideways, by the wheel either way
//! and the trackpad, between chevrons at its ends that page through them;
//! the chosen tab is scrolled into view as it changes, or the strip
//! narrows.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const focus = @import("focus.zig");
const measure = @import("measure.zig");
const choices_mod = @import("choices.zig");
const shape_mod = @import("shape.zig");
const Choice = choices_mod.Choice;

pub const Options = struct {
    /// The names' size on the type scale; `text_size` in points, over it.
    /// The badges' text is the scale's at `.xs`.
    size: theme.Size = .sm,
    text_size: ?f32 = null,
    /// A count past it shows as "999+".
    max_count: usize = 999,
    /// What a screen reader says of a tab still loading its count.
    loading_text: []const u8 = "loading",
    /// What a screen reader says of a tab that alerts, after its
    /// count ("3, alert") or on its own.
    alert_text: []const u8 = "alert",
    /// What a screen reader calls the tabs together ("Views"): they are
    /// heard as a list by this name.
    label: []const u8 = "",
    /// Dimmed, it doesn't change or take the keyboard, and is said to be
    /// unavailable.
    disabled: bool = false,
    scale: f32 = 1,
};

/// `tabs`, `index` the one chosen; true when a click or a key changed it,
/// or an index past the last tab moved to the last that can be chosen.
/// Disabled, or with none that can be chosen, it leaves `index` as it is.
pub fn tabStrip(c: *ui.Context, tabs: []const Choice, index: *usize, opts: Options) bool {
    var strip = tabStripOpen(c, tabs, index, opts);
    return strip.end();
}

/// As `tabStrip`, the chosen tab kept as `value`, a value of the enum `E`:
/// `tabs` has one for each of its values, in their order. True when a
/// click or a key changed `value`.
pub fn tabStripOf(c: *ui.Context, comptime E: type, tabs: *const [choices_mod.Typed(E).count]Choice, value: *E, opts: Options) bool {
    const T = choices_mod.Typed(E);
    var at = T.index(value.*);
    if (!tabStrip(c, tabs, &at, opts)) return false;
    value.* = T.all[at];
    return true;
}

/// A tab strip left open after its tabs, on their line, for what goes at
/// its end (a button); `end` draws the rule under both and says whether a
/// click or a key changed the tab.
pub const TabStripOpen = struct {
    // The strip's own: callers use `end`.
    c: *ui.Context,
    strip: ui.Div,
    row: ui.Div,
    group: choices_mod.Group,

    pub fn end(t: *TabStripOpen) bool {
        t.row.end();
        ui.div(t.c).wFull().h(1).bg(theme.tokens(t.c).border).end();
        t.strip.end();
        return t.group.end(t.c);
    }
};

/// The tabs, open after them for the caller's own at the line's end; the
/// caller `end`s it.
pub fn tabStripOpen(c: *ui.Context, tabs: []const Choice, index: *usize, opts: Options) TabStripOpen {
    const k = opts.scale;
    const t = theme.tokens(c);
    const size = opts.text_size orelse design.text(opts.size);
    var strip = ui.div(c).column().wFull();
    if (opts.disabled) strip = strip.opacity(focus.dimmed);
    // One stop for Tab: the arrows, Home and End choose a tab; a click
    // gives it the keyboard too. The chosen tab shows the ring.
    var g = choices_mod.Group.take(c, strip, index, tabs, opts.disabled);
    g.keys(c);
    // A tab list to a screen reader, each tab an element of its own.
    ui.access.describe(c, strip.index, .{ .role = .list, .label = opts.label, .enabled = !opts.disabled });
    const row = ui.div(c).row().wFull().gap(2 * k).itemsCenter();
    // A copy, written back once the tabs are drawn: what they draw may add
    // state, which can move nanoui's store of it.
    var kept = state(c).*;
    // Whether the frame last laid out had chevrons, which its sizes leave
    // out of the tabs' room.
    if (kept.frame != c.frame) {
        kept.laid = kept.over;
        kept.frame = c.frame;
    }
    // The tabs in a box that scrolls sideways, taking the room the line
    // leaves; too many for it, between chevrons that page through them.
    const back = kept.over and chevron(c, "chevron.left", kept.offset > 0.5, size, k);
    // Keyed, so the chevron before it doesn't make it another box.
    ui.key(c, "tab-strip-tabs");
    var view = ui.div(c).row().w(0).grow();
    c.node(view.index).style.scroll_x = true;
    c.node(view.index).style.scroll_bar = false;
    if (kept.over) view = view.wheel();
    const view_id = c.node(view.index).id;
    const offset = ui.scrollOffset(c, view_id, .x);
    const tabs_row = ui.div(c).row().gap(2 * k).itemsCenter();
    var chosen: ?ui.Rect = null;
    for (tabs, 0..) |tab, i| {
        const on = index.* == i;
        const off = opts.disabled or tab.disabled;
        // Keyed by place: labels may repeat, or be empty.
        ui.keyInt(c, i);
        const col = ui.div(c).column();
        defer col.end();
        if (on) chosen = c.rects.get(c.node(col.index).id);
        var head = ui.div(c).row().itemsCenter().gap(7 * k).px(12 * k).py(7 * k).rounded(shape_mod.corner(@max(0, t.radius - 1)) * k).control();
        if (!on and !off) head = head.hover(t.surface_hover);
        if (tab.disabled and !opts.disabled) head = head.opacity(focus.dimmed);
        const hit = g.interact(c, head, i);
        if (on and g.ringed(c)) head = head.border(focus.ring(c)).borderW(focus.ringWidth(c));
        {
            defer head.end();
            const ink = if (on) t.foreground else t.muted;
            if (tab.icon.len > 0) ui.icon(c, tab.icon, .{ .size = size * k, .color = ink });
            ui.text(c, tab.label, .{ .size = size, .weight = if (on) .semibold else .medium, .color = ink });
            choices_mod.alertDot(c, tab, false, k);
            if (tab.count != null or tab.loading) choices_mod.badge(c, tab, on, opts.max_count, k);
        }
        const bar = ui.div(c).wFull().h(2 * k).rounded(shape_mod.corner(1) * k);
        (if (on) bar.bg(t.primary) else bar).end();
        ui.access.describe(c, head.index, .{ .role = .tab, .label = tab.label, .value = choices_mod.valueText(c, tab, opts.loading_text, opts.alert_text), .hint = choices_mod.tooltipHint(tab), .selected = on, .enabled = !off });
        g.atKeys(c, i, head.index);
        g.click(c, i, hit);
    }
    // Where the tabs start, and how wide they and their room are, as the
    // last frame laid them out.
    const tabs_at = c.rects.get(c.node(tabs_row.index).id);
    const tabs_size = measure.lastSize(c, tabs_row.index);
    tabs_row.end();
    const room = measure.lastSize(c, view.index);
    const strip_size = measure.lastSize(c, strip.index);
    // The wheel pans the tabs, across or down, while the pointer is over
    // them, rather than a page they are in.
    if (kept.over and view.hovered()) {
        c.wants_wheel = true;
        const d = c.input.scroll.x + c.input.scroll.y;
        if (d != 0) ui.setScrollOffset(c, view_id, .x, offset - d);
    }
    view.end();
    var forward = false;
    if (tabs_size) |ts| if (room) |last| {
        // The room without chevrons, and with them if the tabs overflow it.
        const chevrons = 2 * (chevron_w + 2) * k;
        const whole = last.w + if (kept.laid) chevrons else 0;
        const was = kept.over;
        kept.over = ts.w > whole + 0.5;
        // Laid out with chevrons, the room without them is reckoned, and
        // is too much where the caller's own after the tabs grows too and
        // shares it. So they go only once the strip is wider, or the tabs
        // narrower, than when they last overflowed without them: else
        // they would overflow again, and the chevrons come and go each
        // frame.
        const strip_w = if (strip_size) |s| s.w else 0;
        if (was and kept.laid and !kept.over and strip_w <= kept.bare_strip + 0.5 and ts.w >= kept.bare_tabs - 0.5) kept.over = true;
        if (kept.over and !kept.laid) {
            kept.bare_strip = strip_w;
            kept.bare_tabs = ts.w;
        }
        // The chevrons come or go in this frame, built again.
        if (kept.over != was) c.changed = true;
        const r: ui.Size = .{ .w = whole - if (kept.over) chevrons else 0, .h = last.h };
        const most = @max(0, ts.w - r.w);
        if (kept.over) forward = chevron(c, "chevron.right", offset < most - 0.5, size, k);
        // A page, less a little, so a tab cut at the edge shows whole.
        const page = r.w * 0.8;
        if (back) ui.setScrollOffset(c, view_id, .x, offset - page);
        if (forward) ui.setScrollOffset(c, view_id, .x, @min(most, offset + page));
        // The chosen tab into view each time its place among the tabs or
        // the room changes (another tab chosen, the strip narrower, the
        // tabs come to overflow), until it is: the room narrows as the
        // chevrons come. The wheel moves neither, and pans away from it.
        // A tab wider than the room is in view from its start.
        if (!kept.over) kept.revealed = null else if (chosen) |ch| if (tabs_at) |at| {
            const x = ch.x - at.x;
            const span: [3]f32 = .{ x, ch.w, r.w };
            const wide = ch.w > r.w + 0.5;
            if (kept.revealed != null and near(span, kept.revealed.?)) {
                // In view as it was last.
            } else if (x < offset - 0.5 or (wide and x > offset + 0.5)) {
                ui.setScrollOffset(c, view_id, .x, x);
                c.changed = true;
            } else if (!wide and x + ch.w > offset + r.w + 0.5) {
                ui.setScrollOffset(c, view_id, .x, x + ch.w - r.w);
                c.changed = true;
            } else kept.revealed = span;
        };
        kept.offset = ui.scrollOffset(c, view_id, .x);
    };
    state(c).* = kept;
    return .{ .c = c, .strip = strip, .row = row, .group = g };
}

/// The strip's `Kept`, found by a key of its own in the tabs' line: the
/// same at its start and after the tabs and chevrons, whatever they drew.
/// The pointer lasts only until the next state is made: use it at once.
fn state(c: *ui.Context) *Kept {
    ui.key(c, "tab-strip-state");
    // Looking a state up doesn't take the key, as a new box would.
    defer core.endKey(c);
    return c.state(Kept, "tab-strip");
}

/// What a tab strip keeps between frames.
const Kept = struct {
    /// The tabs are wider than their room, and have chevrons.
    over: bool = false,
    /// They had them in the frame last laid out, `frame`.
    laid: bool = false,
    frame: u64 = 0,
    /// How far they are scrolled.
    offset: f32 = 0,
    /// Where the chosen tab was among the tabs, its start and width, and
    /// the tabs' room, when it was last scrolled into view.
    revealed: ?[3]f32 = null,
    /// The strip's width and the tabs' when they last overflowed their
    /// room without chevrons.
    bare_strip: f32 = 0,
    bare_tabs: f32 = 0,
};

/// Whether two places and widths are the same, within half a point.
fn near(a: [3]f32, b: [3]f32) bool {
    for (a, b) |x, y| if (@abs(x - y) > 0.5) return false;
    return true;
}

/// A chevron's width and height, in points before `scale`.
const chevron_w: f32 = 20;

/// A chevron at an end of tabs that overflow, which pages through them
/// that way while there is more; clicked, it leaves the keyboard where it
/// was. Left out for a screen reader, which reaches each tab.
fn chevron(c: *ui.Context, icon: []const u8, more: bool, size: f32, k: f32) bool {
    const t = theme.tokens(c);
    var b = ui.div(c).w(chevron_w * k).h(chevron_w * k).center().rounded(shape_mod.corner(@max(0, t.radius - 3)) * k);
    defer b.end();
    const was = core.focused(c);
    const it = c.interact(b.index, .{});
    core.focusOn(c, was);
    if (more and it.hovered) {
        core.hand(c, true);
        b = b.bg(t.surface_hover);
    }
    ui.access.hide(c, b.index);
    ui.icon(c, icon, .{ .size = (size - 2) * k, .color = if (more) t.muted else t.muted.alpha(0.35) });
    return more and it.clicked;
}

test {
    _ = @import("tab_strip_tests.zig");
}
