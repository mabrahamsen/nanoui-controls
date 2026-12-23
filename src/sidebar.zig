//! A sidebar: rows to pick what a window shows, under headings, in groups
//! that fold, and in branches: rows with rows under them, to any depth.
//! One row is selected, by a key the caller keeps, never by position: rows
//! come and go as data changes, and a position would then point at another
//! row. `sidebar` keys rows by strings; `sidebarOf` by the caller's own
//! type, such as an enum of its screens, or a tagged union for a page
//! under a screen.
//!
//! It moves: the selection slides from row to row, a row eases into a
//! wash under the pointer, and a group opens to its rows' height and
//! closes back. It takes the keyboard as the grid does, from a click or
//! Tab: Up and Down move between rows, branches and group headings, Home
//! and End go to the ends, Left folds a group or branch and Right opens
//! it, and Enter or Space chooses. The keys choose a row as they reach
//! it, or, with `choose_on_enter`, only on Enter or Space. A screen reader hears the
//! row at the keys as the keyboard comes and as they move.
//!
//!     var sb = controls.sidebar(c, "nav", selected, .{});
//!     sb.heading("Mailboxes");
//!     sb.item("inbox", "Inbox", .{ .icon = "doc.text", .count = unread });
//!     if (sb.group("folders", "Folders", &folders_open)) |g| {
//!         for (folders) |f| sb.item(f.id, f.name, .{ .icon = "folder" });
//!         g.end();
//!     }
//!     if (sb.branch("archive", "Archive", .{ .icon = "folder" }, &archive_open)) |g| {
//!         for (years) |y| sb.item(y.id, y.name, .{});
//!         g.end();
//!     }
//!     if (sb.end()) |key| selected = key;
//!
//!     const Screen = union(enum) { overview, tool: Tool };
//!     var sb = controls.sidebarOf(c, Screen, "nav", screen, .{});
//!     sb.item(.overview, "Overview", .{ .icon = "house" });
//!     sb.item(.{ .tool = .git }, "Git", .{});
//!     if (sb.end()) |s| screen = s;
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const tips = @import("tooltip.zig");
const motion = ui.motion;
const focus = @import("focus.zig");
const parts = @import("parts.zig");
const measure = @import("measure.zig");
const keys_mod = @import("sidebar_keys.zig");
const count_mod = @import("sidebar_count.zig");
const shape_mod = @import("shape.zig");
const state_mod = @import("sidebar_state.zig");
const Kept = state_mod.Kept;
const EntryOf = state_mod.EntryOf;
const state = state_mod.state;
const held = state_mod.held;
const hadRows = state_mod.hadRows;
const entryHash = state_mod.entryHash;
const checkKey = state_mod.checkKey;
const sameKey = state_mod.sameKey;
const keyHash = state_mod.keyHash;
const keyRow = state_mod.keyRow;

pub const Options = struct {
    /// The rows' height and text on the type scale.
    size: theme.Size = .sm,
    /// The selection's tint; null takes the theme's accent.
    color: ?ui.Color = null,
    /// Behind each row not selected; none by default.
    background: ?ui.Color = null,
    /// The keys move a highlight, and only Enter or Space chooses its
    /// row: for an app where showing another view is slow.
    choose_on_enter: bool = false,
    /// Rows show only their icon, centered, for a sidebar narrowed to a
    /// strip: the label shows in a tooltip and is still what a screen
    /// reader says. Headings become lines, a group's heading a chevron
    /// that folds it, and counts dots; a branch's rows aren't indented,
    /// and only the keys fold it. The selection shows in place as it
    /// changes, rather than sliding across from where its row was.
    icons_only: bool = false,
    /// Between the rows, in points before `scale`.
    gap: f32 = 2,
    /// What a screen reader says of a group's heading or a branch while
    /// its rows show, and while they are folded away.
    expanded_text: []const u8 = "expanded",
    collapsed_text: []const u8 = "collapsed",
    /// What a screen reader says of a row's count while it is loading.
    loading_text: []const u8 = "loading",
    /// What a screen reader calls the sidebar ("Sources"): its rows are
    /// heard as the options of a list by this name.
    label: []const u8 = "",
    /// Multiplies the sidebar's lengths, for an app that zooms its layout
    /// along with `c.setZoom`, which zooms text, as the grid's does.
    scale: f32 = 1,
};

/// One row's look besides its label.
pub const Item = struct {
    /// A symbol before the label, in a slot of its own, so labels line up
    /// whatever the icons' widths.
    icon: ?[]const u8 = null,
    /// The icon's color, selected or not, for a place whose icon says how
    /// it stands (a source that is failing), used as given; null takes
    /// the row's.
    icon_color: ?ui.Color = null,
    /// What a screen reader says of the row after its label ("failing"),
    /// for what its icon shows; narrowed to its icons, the tooltip says it
    /// after the label too.
    value_text: []const u8 = "",
    /// A number at the end: how many there are.
    count: ?usize = null,
    /// The count's color; null takes the theme's muted text, or with
    /// `.pill`, the selection's tint, shaded until the theme's accent text
    /// reads on it at 4.5:1. A pill's figure on a given color is in the
    /// theme's text where that reads better than its accent's.
    count_color: ?ui.Color = null,
    /// The count as muted text, or as a filled pill that stands out, for
    /// what waits to be seen (unread mail).
    count_style: CountStyle = .plain,
    /// A spinner in the count's place, as its count isn't known yet: a
    /// count still loading never reads as 0, so `count` is ignored.
    /// On only while a request for it is out: off when nothing
    /// was asked and when the request failed. While it is on, nanoui
    /// draws the window at every refresh of the display.
    loading: bool = false,
    /// Shown dimmed, it can't be chosen, and the keys pass it by: a place
    /// that is there but not now (an account offline).
    disabled: bool = false,

    pub const CountStyle = enum { plain, pill };
};

/// Opens a sidebar keyed `id`, `selected` the key of the row shown: add
/// its rows and headings, then `end` it. It takes the room left in its
/// parent, and scrolls when its rows need more. Its rows are keyed by
/// strings; `sidebarOf` keys them by another type.
pub fn sidebar(c: *ui.Context, id: []const u8, selected: ?[]const u8, opts: Options) Sidebar {
    return sidebarOf(c, []const u8, id, selected, opts);
}

/// A sidebar's rows keyed by strings.
pub const Sidebar = SidebarOf([]const u8);
pub const Group = GroupOf([]const u8);

/// Opens a sidebar whose rows are keyed by `Key`, as `sidebar` opens one
/// keyed by strings: an enum of the app's screens, or a tagged union for
/// a page under a screen (`union(enum) { home, tool: Tool }`). A key is
/// compared and hashed as it is, so it holds no pointers. Groups' keys
/// stay strings, as nothing selects them.
pub fn sidebarOf(c: *ui.Context, comptime Key: type, id: []const u8, selected: ?Key, opts: Options) SidebarOf(Key) {
    const k = opts.scale;
    const t = theme.tokens(c);
    // Keyed by `id`, so the keyboard, where its keys are and what was
    // typed stay as boxes before it come or go; `c.focusNext` just before
    // names its place, which gives it the keyboard.
    const named = c.peekId(null);
    ui.key(c, id);
    const outer = ui.div(c).column().wFull().grow().scrollY();
    c.node(outer.index).style.min_height = 0;
    var kept = state(c).*;
    // Keyed by the entry at the keys, as the keyboard moves with them. One
    // that had no rows the last frame doesn't take Tab.
    const own = focus.takeAt(c, named, hadRows(c).rows, if (kept.cursor != 0) kept.cursor else if (selected) |s| keyHash(Key, s) else 0);
    // A list of options to a screen reader, its rows and headings elements
    // of their own.
    ui.access.describe(c, outer.index, .{ .role = .listbox, .label = opts.label });
    const inner = ui.div(c).column().wFull().gap(opts.gap * k);
    if (!own.focused) {
        kept.cursor = 0;
        kept.start = false;
    }
    var sb: SidebarOf(Key) = .{
        .focused = own.focused,
        .c = c,
        .opts = opts,
        .selected = selected,
        .outer = outer,
        .inner = inner,
        .inner_rect = c.rects.get(c.node(inner.index).id),
        .kept = kept,
        .own = own.id,
        .pressed = own.clicked,
        .entries = .empty,
    };
    // The marker first, so the rows draw over it: behind the selected row,
    // where it was laid out last frame. As the sidebar narrows or widens,
    // where it was is no longer the row's place: the row tints itself
    // until it has been laid out in the new shape, and the marker then
    // starts there at once.
    sb.was_narrow = kept.narrow;
    sb.kept.narrow = opts.icons_only;
    if (kept.known and kept.measured_narrow != opts.icons_only) {
        sb.kept.snap = true;
    } else if (kept.known) {
        ui.key(c, "marker");
        const f = motion.frame(c, .{ .target = .{ .y = kept.y, .height = kept.h }, .transition = if (kept.snap) .instant else .{ .spring = design.motion.move } });
        const tint = opts.color orelse t.primary;
        ui.div(c).absolute().wFull().rounded(radius(c, k)).bg(tint.alpha(design.wash.selected)).motion(f).end();
        sb.marked = true;
        sb.kept.snap = false;
    }
    return sb;
}

fn radius(c: *ui.Context, k: f32) f32 {
    return shape_mod.corner(@max(0, theme.tokens(c).radius - 2)) * k;
}

/// A sidebar whose rows are keyed by `Key` (`sidebarOf`).
pub fn SidebarOf(comptime Key: type) type {
    comptime checkKey(Key);
    return struct {
        const Sb = @This();
        const Entry = EntryOf(Key);

        /// It has the keyboard.
        focused: bool,
        /// The key of a row right-clicked (or Control-clicked on the Mac) this
        /// frame, as `end` returns: open a menu for it. It doesn't choose
        /// the row.
        secondary_clicked: ?Key = null,

        // The rest is the sidebar's own.
        c: *ui.Context,
        opts: Options,
        selected: ?Key,
        outer: ui.Div,
        inner: ui.Div,
        inner_rect: ?ui.Rect,
        /// Its `Kept`, read at the start and written back at the end.
        kept: Kept,
        /// The box that has the keyboard, and a screen reader's press on
        /// it, on the entry at the keys (`focus.atKeys`).
        own: u64,
        pressed: bool = false,
        /// The rows and headings drawn this frame, in order, for the keys.
        entries: std.ArrayList(Entry),
        /// The marker is drawn: the selected row leaves its tint to it.
        marked: bool = false,
        /// It was narrowed the last frame, which laid the rows out.
        was_narrow: bool = false,
        /// The selected row was drawn this frame.
        found: bool = false,
        /// The selected row was drawn this frame, or a folded branch it is in:
        /// what a branch around them keeps it holds.
        seen: bool = false,
        /// The branch or group whose rows are being drawn, by its entry.
        parent: ?usize = null,
        /// The rows being drawn are folding away: they can't be reached.
        folding: bool = false,
        /// How many branches the rows being drawn are in, for their indent.
        depth: u8 = 0,
        /// A row chosen this frame.
        chosen: ?Key = null,

        /// A row keyed `key`, reading `label`.
        pub fn item(sb: *Sb, key: Key, label: []const u8, opts: Item) void {
            keyRow(Key, sb.c, key);
            _ = sb.row(key, label, opts, null, false);
        }

        /// A branch: a row keyed `key`, reading `label`, with rows under it,
        /// as `group` has. Draw them, then `end` the group, while it returns
        /// one; they are indented a step, and can be branches in turn.
        /// `open.*`, kept by the caller, says whether they show. The chevron
        /// at its end folds and opens it; a click elsewhere on it chooses it,
        /// and opens it if folded. A disabled branch isn't chosen, but still
        /// folds.
        ///
        /// With `open` null, the branch is fixed: its rows always show, it has
        /// no chevron, and it doesn't fold. A tree that doesn't fold is all
        /// fixed branches; it always returns a group.
        pub fn branch(sb: *Sb, key: Key, label: []const u8, opts: Item, open: ?*bool) ?GroupOf(Key) {
            const c = sb.c;
            keyRow(Key, c, key);
            const wrap = ui.div(c).column().wFull().gap(sb.opts.gap * sb.opts.scale);
            const o = open orelse {
                const at = sb.row(key, label, opts, null, false);
                return sb.fold(wrap, true, at, true);
            };
            // Folded, it shows the selected row is in it, if it was when open.
            const s = sb.selected;
            const holds = !o.* and s != null and !sameKey(Key, s.?, key) and held(c).of == keyHash(Key, s.?);
            const at = sb.row(key, label, opts, o, holds);
            return sb.fold(wrap, o.*, at, true);
        }

        /// The left of a row or heading, indented a step for each branch it
        /// is in: an icon's slot and the gap after it, so a row's icon sits
        /// under its branch's label.
        fn inset(sb: *const Sb) f32 {
            const k = sb.opts.scale;
            const text = design.text(sb.opts.size);
            const pad = @round(text * 0.8) * k;
            if (sb.opts.icons_only) return pad;
            return pad + @as(f32, @floatFromInt(sb.depth)) * (@round(text * 1.3) + @round(text * 0.6)) * k;
        }

        /// Draws a row, or with `open` a branch's, and adds it for the keys:
        /// its entry, if it has one. `holds`: a folded branch the selected row
        /// is in, which shows it in the selection's tint.
        fn row(sb: *Sb, key: Key, label: []const u8, opts: Item, open: ?*bool, holds: bool) ?usize {
            const c = sb.c;
            const k = sb.opts.scale;
            const t = theme.tokens(c);
            const size = sb.opts.size;
            const text = design.text(size);
            const narrow = sb.opts.icons_only;
            const on = sb.isSelected(key);
            const hash = keyHash(Key, key);
            // A disabled branch is still reached by the keys, to fold it.
            const reached = !opts.disabled or open != null;
            const at_cursor = sb.focused and reached and (sb.cursorIs(hash, on) or sb.isStart());
            const tint = sb.opts.color orelse t.primary;
            const pad = @round(text * @as(f32, if (narrow) 0.3 else 0.8)) * k;
            var row_box = ui.div(c).row().wFull().itemsCenter().gap(@round(text * 0.6) * k).px(pad).pl(if (narrow) pad else sb.inset()).h(design.height(size) * k).rounded(radius(c, k));
            if (narrow) row_box = row_box.justifyCenter();
            // A disabled row still shows its tooltip, but takes no clicks.
            var it = if (opts.disabled) parts.still(c, row_box) else row_box.interaction();
            if (opts.disabled) {
                it.clicked = false;
                it.secondary_clicked = false;
            } else if (it.hovered) core.hand(c, true);
            if (at_cursor and sb.pressed and !opts.disabled) it.clicked = true;
            var at: ?usize = null;
            if (!sb.folding and reached) {
                // A row that can't be added is left out for the keys.
                if (sb.entries.append(c.alloc(), .{ .hash = hash, .key = key, .label = label, .open = open, .choosable = !opts.disabled, .parent = sb.parent, .index = row_box.index })) |_| {
                    at = sb.entries.items.len - 1;
                } else |_| {}
            }
            // A wash eases in under the pointer, and on the row the keys are on
            // when they don't choose as they move.
            const wash = motion.number(c, "wash", if (!on and !opts.disabled and (it.hovered or (at_cursor and sb.opts.choose_on_enter))) 1 else 0, .{ .tween = .{ .duration = design.motion.quick } });
            if (on and !sb.marked) {
                row_box = row_box.bg(tint.alpha(design.wash.selected));
            } else if (wash > 0.001) {
                const base = sb.opts.background orelse t.foreground.alpha(0);
                row_box = row_box.bg(base.mix(t.foreground.alpha(0.07), wash));
            } else if (sb.opts.background) |bg| row_box = row_box.bg(bg);
            if (at_cursor and focus.showRing(c, true)) row_box = row_box.border(focus.ringIn(c, tint.alpha(design.wash.ring))).borderW(focus.ringWidth(c));
            if (opts.disabled) c.node(row_box.index).style.opacity = focus.dimmed;
            defer row_box.end();
            if (holds) sb.seen = true;
            const count_col = count_mod.countColor(t, opts, on, tint);
            {
                const slot = ui.div(c).w(@round(text * 1.3) * k).h(text * k).center();
                defer slot.end();
                if (opts.icon) |name| ui.icon(c, name, .{ .size = (text - 0.5) * k, .color = opts.icon_color orelse if (on or holds) tint else t.muted.mix(t.foreground, wash * 0.5) });
                if (narrow) count_mod.badge(c, opts, text, k, count_col);
            }
            if (narrow) {
                tips.showAt(c, it, at_cursor and focus.showRing(c, true), if (opts.value_text.len > 0) c.print("{s} — {s}", .{ label, opts.value_text }) else label, .{ .placement = .right });
            } else {
                const style: ui.TextStyle = .{
                    .size = text,
                    .weight = if (on) .semibold else .regular,
                    .color = if (on) t.foreground else if (holds) tint else t.foreground.alpha(0.85).mix(t.foreground, wash),
                    .truncate = .ellipsis,
                };
                ui.text(c, label, style);
                // Whole in a tooltip, when the last frame cut it short.
                var tip = it;
                tip.hovered = it.hovered and measure.cutOff(c, label, style);
                tips.show(c, tip, label, .{ .placement = .right });
                ui.spacer(c);
                count_mod.count(c, opts, text, k, count_col);
                // A branch's chevron, which folds and opens it: a box of its
                // own, so its click isn't the row's.
                if (open) |o| {
                    // Its icon at the row's end, as a group heading's is.
                    const chev = ui.div(c).row().w(@round(text * 1.1) * k).h(text * k).itemsCenter().justifyEnd();
                    defer chev.end();
                    const ci = chev.interaction();
                    if (ci.hovered) core.hand(c, true);
                    ui.icon(c, if (o.*) "chevron.down" else "chevron.right", .{ .size = (text - 3.5) * k, .color = if (ci.hovered) t.foreground else t.muted });
                    ui.access.hide(c, chev.index);
                    if (ci.clicked) {
                        o.* = !o.*;
                        c.changed = true;
                        c.focusId(sb.own);
                        sb.kept.cursor = hash;
                    }
                }
            }
            // An option to a screen reader; in a branch, at its level.
            ui.access.describe(c, row_box.index, .{
                .role = .option,
                .label = label,
                .value = count_mod.value(c, opts, sb.opts, if (open) |o| o.* else null),
                .selected = on,
                .enabled = !opts.disabled,
                .level = if (sb.depth > 0) sb.depth +| 1 else 0,
            });
            if (at_cursor) focus.atKeys(c, sb.own, row_box.index);
            if (it.clicked) {
                c.focusId(sb.own);
                sb.kept.cursor = hash;
                if (!on) sb.choose(key);
                if (open) |o| if (!o.*) {
                    o.* = true;
                    c.changed = true;
                };
            }
            if (it.secondary_clicked) sb.secondary_clicked = key;
            if (on and !sb.folding) {
                sb.found = true;
                sb.seen = true;
                if (it.rect) |r| if (sb.inner_rect) |br| {
                    sb.kept.y = r.y - br.y;
                    sb.kept.h = r.h;
                    sb.kept.known = true;
                    sb.kept.measured_narrow = sb.was_narrow;
                    // The marker is drawn from the next frame: ask for it.
                    if (!sb.marked) c.animationFrame();
                };
            }
            return at;
        }

        /// A heading over the rows that follow ("Mailboxes"): text, which takes
        /// no clicks. With an empty title it is a gap between rows, which a
        /// screen reader passes.
        pub fn heading(sb: *Sb, title: []const u8) void {
            const c = sb.c;
            const k = sb.opts.scale;
            const t = theme.tokens(c);
            const text = design.text(sb.opts.size);
            const h = ui.div(c).row().wFull().px(@round(text * 0.8) * k).pl(sb.inset()).pt(@round(text * 0.7) * k).pb(@round(text * 0.2) * k);
            defer h.end();
            // Narrowed, a line where the heading was.
            if (sb.opts.icons_only) {
                ui.div(c).wFull().h(1).bg(t.border).end();
            } else ui.text(c, title, .{ .size = text - 1.5, .weight = .semibold, .color = t.muted });
            if (title.len > 0) {
                ui.access.describe(c, h.index, .{ .role = .static_text, .label = title, .header = true });
            } else ui.access.hide(c, h.index);
        }

        /// A heading that folds the rows under it: draw them, then `end` the
        /// group, while it returns one. `open.*`, kept by the caller, says
        /// whether they show; clicking the heading, or Left and Right on it,
        /// folds and opens it. The rows ease closed, drawn until they are.
        /// Narrowed, it is as tall as a row, and at least 24 points.
        pub fn group(sb: *Sb, key: []const u8, title: []const u8, open: *bool) ?GroupOf(Key) {
            const c = sb.c;
            const k = sb.opts.scale;
            const t = theme.tokens(c);
            const text = design.text(sb.opts.size);
            const hash = entryHash(true, key);
            const at_cursor = sb.focused and (sb.cursorIs(hash, false) or sb.isStart());
            // Apart from a row of the same key, as the keys know it.
            ui.keyInt(c, hash);
            const wrap = ui.div(c).column().wFull().gap(sb.opts.gap * k);
            var at: ?usize = null;
            {
                var head = ui.div(c).row().wFull().itemsCenter().gap(6 * k).px(@round(text * 0.8) * k).pl(sb.inset()).rounded(radius(c, k));
                head = if (sb.opts.icons_only) head.px(sb.inset()).h(@max(24, design.height(sb.opts.size)) * k) else head.pt(@round(text * 0.7) * k).pb(@round(text * 0.2) * k);
                defer head.end();
                var it = head.interaction();
                if (it.hovered) core.hand(c, true);
                if (at_cursor and sb.pressed) it.clicked = true;
                if (at_cursor and focus.showRing(c, true)) _ = head.border(focus.ringIn(c, (sb.opts.color orelse t.primary).alpha(design.wash.ring))).borderW(focus.ringWidth(c));
                if (it.clicked) {
                    open.* = !open.*;
                    c.changed = true;
                    c.focusId(sb.own);
                    sb.kept.cursor = hash;
                }
                if (!sb.folding) {
                    if (sb.entries.append(c.alloc(), .{ .hash = hash, .key = null, .label = title, .open = open, .choosable = false, .parent = sb.parent, .index = head.index })) |_| {
                        at = sb.entries.items.len - 1;
                    } else |_| {}
                }
                const col = if (it.hovered) t.foreground else t.muted;
                // Narrowed, the chevron alone, centered, its title in a tooltip.
                if (sb.opts.icons_only) {
                    _ = head.justifyCenter();
                    tips.showAt(c, it, at_cursor and focus.showRing(c, true), title, .{ .placement = .right });
                } else {
                    ui.text(c, title, .{ .size = text - 1.5, .weight = .semibold, .color = col });
                    ui.spacer(c);
                }
                ui.icon(c, if (open.*) "chevron.down" else "chevron.right", .{ .size = (text - 3.5) * k, .color = col });
                ui.access.describe(c, head.index, .{ .role = .button, .label = title, .value = if (open.*) sb.opts.expanded_text else sb.opts.collapsed_text, .header = true });
                if (at_cursor) focus.atKeys(c, sb.own, head.index);
            }
            return sb.fold(wrap, open.*, at, false);
        }

        /// The rows under a group's heading or a branch, in `wrap` after it:
        /// a box that is the share of their height the fold has eased to.
        /// `at` is the heading's or branch's entry; `indent` steps the rows in.
        fn fold(sb: *Sb, wrap: ui.Div, open: bool, at: ?usize, indent: bool) ?GroupOf(Key) {
            const c = sb.c;
            // How far open, easing: the rows' box is that share of their height.
            const shown = motion.number(c, "fold", if (open) 1 else 0, .{ .tween = .{ .duration = design.motion.fold, .ease = .ease_in_out } });
            if (!open and shown < 0.001) {
                wrap.end();
                return null;
            }
            const body = ui.div(c).column().wFull().clip();
            // The rows' box, as the last frame laid it out: the body's only child.
            if (shown < 0.999) if (c.rects.get(c.peekId(null))) |r| {
                c.node(body.index).style.height = .{ .px = r.h * shown };
                c.node(body.index).style.opacity = shown;
            };
            const rows = ui.div(c).column().wFull().gap(sb.opts.gap * sb.opts.scale);
            const g: GroupOf(Key) = .{ .sb = sb, .wrap = wrap, .body = body, .rows = rows, .parent = sb.parent, .folding = sb.folding, .depth = sb.depth, .branch = indent, .seen = sb.seen };
            if (at) |i| sb.parent = i;
            sb.folding = sb.folding or !open;
            if (indent) sb.depth +|= 1;
            return g;
        }

        /// Ends the sidebar: the key of a row chosen this frame, by a click or
        /// the keys, if one was.
        pub fn end(sb: *Sb) ?Key {
            // A selected row folded away, or gone: no marker until it shows.
            if (!sb.found) sb.kept.known = false;
            if (sb.focused) keys_mod.keys(sb);
            sb.inner.end();
            state(sb.c).* = sb.kept;
            const rows = sb.entries.items.len > 0;
            const had = hadRows(sb.c);
            if (had.rows != rows) sb.c.changed = true;
            had.rows = rows;
            sb.outer.end();
            return sb.chosen;
        }

        /// Whether the keys have nothing to start from and the entry about to
        /// be added is the first: it shows the ring.
        fn isStart(sb: *const Sb) bool {
            return sb.kept.start and !sb.folding and sb.entries.items.len == 0;
        }

        /// Whether the keys are on `hash`: the entry they moved to, or, while
        /// they follow the selection, the selected row.
        fn cursorIs(sb: *const Sb, hash: u64, on: bool) bool {
            if (sb.kept.cursor != 0) return sb.kept.cursor == hash;
            return on;
        }

        /// Chooses the row keyed `key`, as a click on it does: `end` returns it.
        pub fn choose(sb: *Sb, key: Key) void {
            sb.chosen = key;
            sb.c.changed = true;
        }

        /// The row keyed `key` is the one selected.
        pub fn isSelected(sb: *const Sb, key: Key) bool {
            return if (sb.selected) |s| sameKey(Key, s, key) else false;
        }
    };
}

/// A group's or a branch's rows, while it returns one: draw them, then
/// `end` it.
pub fn GroupOf(comptime Key: type) type {
    return struct {
        sb: *SidebarOf(Key),
        wrap: ui.Div,
        body: ui.Div,
        rows: ui.Div,
        /// The sidebar's, as they were before: what `end` puts back.
        parent: ?usize,
        folding: bool,
        depth: u8,
        /// A branch's rows, not a group's.
        branch: bool,
        /// The selected row, or a folded branch it is in, was drawn before
        /// these rows.
        seen: bool,

        /// Ends the group's or branch's rows, and puts back what the sidebar
        /// had before them.
        pub fn end(g: @This()) void {
            const sb = g.sb;
            const shown = !sb.folding;
            const holds = !g.seen and sb.seen;
            sb.parent = g.parent;
            sb.folding = g.folding;
            sb.depth = g.depth;
            g.rows.end();
            g.body.end();
            // Open, a branch keeps whether the selected row is among its rows.
            if (g.branch and shown) held(sb.c).of = if (holds) keyHash(Key, sb.selected.?) else 0;
            g.wrap.end();
        }
    };
}

test {
    _ = @import("sidebar_tests.zig");
}
