//! A command palette: ⌘K, a few letters and Enter, to go to anything or
//! do anything an app offers by name. It opens over the window, which
//! dims behind it, with the keyboard in its query; what is typed finds
//! the items loosely, the likeliest first, and Up, Down and Enter choose
//! one. With nothing typed the items are listed under their groups'
//! headings.
//!
//! The caller keeps the palette (`CommandPalette`) and builds its items
//! only while it is shown; the palette returns the index of the item
//! chosen, which the caller pairs with what it does:
//!
//!     const modal = s.palette.modal(c);
//!     defer modal.end();
//!     const items: []const controls.CommandPaletteItem = if (s.palette.isShown()) s.paletteItems(c) else &.{};
//!     if (controls.commandPalette(c, &s.palette, items, .{ .placeholder = "Go to or do…" })) |i| s.run(i);
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const design = @import("design.zig");
const labels = @import("labels.zig");
const parts = @import("parts.zig");
const focus = @import("focus.zig");
const core = @import("core.zig");
const surface = @import("surface.zig");
const shape_mod = @import("shape.zig");
const measure = @import("measure.zig");
const modal_mod = @import("command_palette_modal.zig");
const match = @import("command_palette_match.zig");
const letters = @import("letters.zig");
const keys_mod = @import("command_palette_keys.zig");
const Surface = surface.Surface;

/// The palette, kept by the caller.
pub const CommandPalette = struct {
    /// Open: `show`, `close` and `toggle` set it, and the palette clears
    /// it as an item is chosen or it is closed from its keys or a click.
    open: bool = false,
    /// What is typed into it.
    query: ui.TextBuffer = .{},

    // The rest is the palette's own.
    /// Its screen reader scope for this build, if the view opened one.
    scope: ?modal_mod.State = null,
    /// The highlighted item, by its id, and its place among the items
    /// that can be chosen, where the highlight goes if the item goes.
    active: ?u64 = null,
    place: usize = 0,
    /// An input method's composition in the query.
    composition: keys_mod.Composition = .{},
    /// Drawn in the last frame, open or fading out.
    drawn: bool = false,
    /// Open as the last frame ended: the frame it opens and the frame it
    /// closes are told by it.
    was_open: bool = false,
    /// Where the keyboard was before it opened, given back as it closes.
    before: u64 = 0,
    /// The query the list was last made for, by its hash: another starts
    /// at the top.
    asked: u64 = 0,
    /// Where the pointer was in the last frame: a row takes the highlight
    /// as the pointer moves over it, not as the list moves under it.
    pointer: [2]f32 = .{ 0, 0 },
    /// The highlighted row's top and bottom in the list's content, and the
    /// list's height, in the last frame: the list scrolls to the row again
    /// as they change, and not as the wheel scrolls it away.
    lit: ?[3]f32 = null,

    /// Call before drawing the window and defer the scope's `end` until
    /// after drawing it, to keep a screen reader in the open palette.
    pub fn modal(p: *CommandPalette, c: *ui.Context) modal_mod.Scope {
        return modal_mod.begin(p, c);
    }

    /// Opens it, empty, with the keyboard in the query.
    pub fn show(p: *CommandPalette) void {
        p.open = true;
        p.query.clear();
        p.query.focus();
        p.active = null;
        p.place = 0;
    }

    /// Closes it: it fades out, and the keyboard goes back where it was.
    pub fn close(p: *CommandPalette) void {
        p.open = false;
    }

    /// Opens it if it is closed, and closes it if it is open.
    pub fn toggle(p: *CommandPalette) void {
        if (p.open) p.close() else p.show();
    }

    /// Whether it is drawn, open or fading out: the caller builds its
    /// items only then.
    pub fn isShown(p: *const CommandPalette) bool {
        return p.open or p.drawn;
    }

    /// Frees the query's text.
    pub fn deinit(p: *CommandPalette) void {
        p.query.deinit();
    }
};

/// Something to go to or do.
pub const Item = struct {
    title: []const u8,
    /// A muted line after the title.
    detail: []const u8 = "",
    /// The heading it is listed under while nothing is typed; with a
    /// query, its row names it at its end.
    group: []const u8 = "",
    /// A nanoui icon before the title; empty for none.
    icon: []const u8 = "",
    /// A key that does the same, written as the platform writes keys:
    /// "⌘R" on a Mac, "Ctrl+R" elsewhere.
    key: ?ui.Shortcut = null,
    /// Other words that find it, not shown: "sign in log on".
    keywords: []const u8 = "",
    /// Listed, dimmed, but not chosen: the keys pass it.
    disabled: bool = false,
    /// What it does, its target and its operation, the same each frame
    /// it does the same: the highlight follows it as the list is built
    /// again, and goes when it means something else ("Turn on" become
    /// "Turn off"). Null takes its group, title and detail, and items
    /// alike are told apart by their order, for items that don't change.
    /// Two items with one id are a panic in a debug build.
    id: ?u64 = null,
};

pub const Options = struct {
    placeholder: []const u8 = "",
    /// What a screen reader calls the query; empty takes the placeholder.
    label: []const u8 = "",
    /// What a screen reader calls the list.
    results_text: []const u8 = "Results",
    /// Said and shown when a query finds nothing.
    empty_text: []const u8 = "Nothing matches",
    /// Under the list when more items match than `max_results`: `{}` is
    /// how many more.
    more_text: []const u8 = "{} more",
    /// The rows shown before the list scrolls; fewer when the window is
    /// short.
    max_rows: usize = 8,
    /// The most items listed; the rest are counted in `more_text`.
    max_results: usize = 100,
    /// The key that opens and closes it: ⌘K, which is Ctrl+K off the Mac,
    /// as nanoui reads ⌘ there. Null when the app opens it itself, with
    /// `show`.
    shortcut: ?ui.Shortcut = .{ .key = 'k', .cmd = true },
    /// The panel: the theme's popover fill and border, corners a little
    /// rounder than the theme's, a shadow, 560 points wide, narrower in a
    /// narrow window. A width in points is multiplied by `scale`.
    card: Surface = .{},
    /// The text's size on the type scale: the title's; the query's a point
    /// larger, and the detail's and the groups' smaller.
    size: theme.Size = .md,
    /// The footer's words after its keys; all three empty leave the
    /// footer out.
    move_text: []const u8 = "to move",
    choose_text: []const u8 = "to choose",
    close_text: []const u8 = "to close",
    /// Multiplies the palette's lengths, for an app that zooms its layout
    /// along with `c.setZoom`, which zooms text, as the grid's does.
    scale: f32 = 1,
};

/// Over popovers (layer 20), under toasts and tooltips.
const layer_dim = design.layer.dim;
const layer_panel = design.layer.palette;

/// Draws the palette while it is shown, and reads its key while it is
/// not; returns the index in `items` of the item chosen, in the frame it
/// is chosen, as the palette closes.
pub fn commandPalette(c: *ui.Context, palette: *CommandPalette, items: []const Item, opts: Options) ?usize {
    // One slot even while closed, so later siblings keep their ids.
    ui.key(c, "command-palette-host");
    const host = ui.div(c).fixed().sizeFull();
    defer host.end();
    if (opts.shortcut) |s| if (c.shortcut(s)) {
        // Taking it asks for the frame to be built again, with the items.
        palette.toggle();
        return null;
    };
    const opening = palette.open and !palette.was_open;
    if (opening) palette.before = c.focusedId();
    defer settle(c, palette);
    const t = theme.tokens(c);
    const k = opts.scale;
    const live = palette.open;
    const press = modal_mod.enter(palette, c, host.index);

    // The keys, before the query takes them. While an input method
    // composes, Return, Escape, Up and Down are its own.
    var intent: ?keys_mod.Intent = null;
    if (live) {
        if (!palette.composition.begin(c, palette.query.last_id)) intent = keys_mod.keys(c, palette.query.last_id);
        // Return may have just submitted the field that opened us.
        if (opening) intent = null;
        keepTab(c, palette.query.last_id);
    }

    const dim = ui.motion.present(c, "command-palette-dim", live, .{ .initial = .{ .opacity = 0 }, .exit = .{ .opacity = 0 }, .transition = .{ .tween = .{ .duration = design.motion.dim } } });
    if (dim) |f| {
        const d = ui.div(c).fixed().offset(0, 0).w(c.size.w).h(c.size.h).layer(layer_dim).bg(t.overlay).occlude().motion(f);
        const it = parts.still(c, d);
        d.end();
        if (it.clicked and live) palette.open = false;
    }
    const f = ui.motion.present(c, "command-palette", live, .{
        .initial = .{ .opacity = 0, .scale = 0.96, .y = -8 * k },
        .exit = .{ .opacity = 0, .scale = 0.98 },
        .transition = .{ .spring = design.motion.move },
    }) orelse {
        palette.drawn = false;
        return null;
    };
    palette.drawn = true;

    const margin = 16 * k;
    const want = if (opts.card.width) |l| switch (l) {
        .px => |v| v * k,
        else => 560 * k,
    } else 560 * k;
    const w = @max(0, @min(want, c.size.w - 2 * margin));
    const top = @max(margin, c.size.h * 0.14);
    var card = opts.card;
    card.width = .{ .px = w / @max(k, 0.01) };
    const panel = surface.open(c, card, .{ .fill = t.popover, .border = t.border, .radius = t.radius + 4, .scale = k })
        .fixed().offset((c.size.w - w) / 2, top).layer(layer_panel)
        .shadow(design.dialog.of(t, k)).occlude().motion(f);
    // A press on it, on a heading or on a disabled row leaves the
    // keyboard in the query.
    _ = parts.still(c, panel);
    defer panel.end();
    const panel_size = measure.lastSize(c, panel.index);

    const text = design.text(opts.size);
    {
        const row = ui.div(c).row().wFull().itemsCenter().gap(10 * k).px(14 * k).py(12 * k);
        defer row.end();
        ui.icon(c, "magnifyingglass", .{ .size = text * k, .color = t.muted });
        // The keyboard stays in the query while it is open.
        if (live and (palette.query.last_id == 0 or c.focusedId() != palette.query.last_id)) palette.query.focus();
        _ = ui.textField(c, &palette.query, .{ .placeholder = opts.placeholder, .label = opts.label, .width = .fill, .size = text + 1, .bare = true });
        if (live) palette.composition.end(c, &palette.query);
    }
    rule(c);

    const listed = match.list(c, items, palette.query.text(), opts.max_results);
    const asked = std.hash.Wyhash.hash(0, palette.query.text());
    const fresh = opening or asked != palette.asked;
    palette.asked = asked;

    // The rows' ids, and those of the rows that can be chosen, in order.
    const ids = c.alloc().alloc(u64, listed.rows.len) catch return null;
    const choosable = c.alloc().alloc(u64, listed.rows.len) catch return null;
    var n_choosable: usize = 0;
    if (std.debug.runtime_safety) checkIds(c, items);
    for (ids, listed.rows, 0..) |*id, i, r| {
        id.* = idOf(items[i]);
        // Two items alike are told apart by their order.
        if (items[i].id == null) while (std.mem.indexOfScalar(u64, ids[0..r], id.*) != null) {
            id.* +%= 1;
        };
        if (!items[i].disabled) {
            choosable[n_choosable] = id.*;
            n_choosable += 1;
        }
    }
    const ok = choosable[0..n_choosable];
    if (fresh) palette.active = null;
    // The highlighted item gone or disabled as Enter is pressed: Enter is
    // taken, and the highlight it moved to shows before the next one acts.
    const lost = keys_mod.keep(&palette.active, ok, if (fresh) 0 else palette.place) and !fresh;
    if (lost) c.changed = true;

    var chosen: ?usize = null;
    var moved = false;
    if (intent) |i| switch (i) {
        .choose => if (!lost) if (palette.active) |id| {
            chosen = listed.rows[keys_mod.placeOf(id, ids).?];
        },
        .close => palette.open = false,
        else => {
            keys_mod.move(&palette.active, ok, i, @max(opts.max_rows, 2) - 1);
            moved = true;
            c.changed = true;
        },
    };
    palette.place = keys_mod.placeOf(palette.active, ok) orelse 0;

    const pointer: [2]f32 = .{ c.input.mouse.x, c.input.mouse.y };
    const pointer_moved = !opening and !std.meta.eql(pointer, palette.pointer);
    palette.pointer = pointer;

    // The list: the rows, under their groups' headings while nothing is
    // typed, each place worked out as it is laid out, so the list can
    // scroll to the highlighted row.
    const row_h = @round(text * 2.5) * k;
    const head_h = @round(text * 2.1) * k;
    const more_h = @round(text * 2) * k;
    const pad = 6 * k;
    if (listed.rows.len == 0) {
        if (listed.typed) {
            const empty = ui.div(c).row().wFull().justifyCenter().py(18 * k);
            defer empty.end();
            parts.announceOnce(c, opts.empty_text);
            ui.text(c, opts.empty_text, .{ .size = text, .color = t.muted });
        }
    } else {
        var content: f32 = 0;
        var active_y: ?[2]f32 = null;
        for (ids, 0..) |id, r| {
            const head = !listed.typed and startsGroup(items, listed.rows, r);
            if (head) content += head_h;
            if (palette.active == id) active_y = .{ if (head) content - head_h else content, content + row_h };
            content += row_h;
        }
        if (listed.more > 0) content += more_h;
        ui.key(c, "command-palette-list");
        const box = ui.div(c).column().wFull().scrollY().p(pad);
        const box_id = c.node(box.index).id;
        // The room the window leaves under what else is in the panel.
        const chrome = if (panel_size) |ps| if (measure.lastSize(c, box.index)) |ls| ps.h - ls.h else 110 * k else 110 * k;
        const room = @max(row_h, c.size.h - top - margin - chrome - 2 * pad);
        const view_h = @min(content, @min(@as(f32, @floatFromInt(@max(opts.max_rows, 1))) * row_h, room));
        c.node(box.index).style.height = .{ .px = view_h + 2 * pad };
        if (fresh) ui.setScrollOffset(c, box_id, .y, 0);
        // Scrolled to the highlighted row, its heading too when it is the
        // first of its group: as the palette opens or the query changes,
        // as the keys move the highlight or it goes to another item, and as
        // the row moves in the list or the list's height changes.
        const shown: ?[3]f32 = if (active_y) |y| .{ y[0], y[1], view_h } else null;
        const placed = !std.meta.eql(shown, palette.lit);
        palette.lit = shown;
        if (fresh or lost or moved or placed) if (active_y) |y| {
            const off = ui.scrollOffset(c, box_id, .y);
            if (y[0] < off) ui.setScrollOffset(c, box_id, .y, y[0]) else if (y[1] > off + view_h) ui.setScrollOffset(c, box_id, .y, y[1] - view_h);
        };
        ui.access.describe(c, box.index, .{ .role = .listbox, .label = opts.results_text });
        const ink = parts.readableOn(t, t.primary, &.{ t.popover, t.surface_hover });
        for (listed.rows, ids, 0..) |i, id, r| {
            if (!listed.typed and startsGroup(items, listed.rows, r)) heading(c, items[i].group, head_h, text, k);
            const item = items[i];
            const on = palette.active == id;
            ui.key(c, c.print("command-palette-row:{x}", .{id}));
            var b = ui.div(c).row().wFull().h(row_h).itemsCenter().gap(10 * k).px(10 * k).rounded(shape_mod.corner(t.radius - 1) * k).control();
            if (on) b = b.bg(t.surface_hover);
            if (item.disabled) b = b.opacity(focus.dimmed);
            const it = parts.still(c, b);
            defer b.end();
            ui.access.describe(c, b.index, .{
                .role = .option,
                .label = item.title,
                .value = item.detail,
                .selected = on,
                .enabled = !item.disabled,
                .position = @intCast(@min(r + 1, std.math.maxInt(u32))),
                .set_size = @intCast(@min(listed.rows.len, std.math.maxInt(u32))),
            });
            if (item.icon.len > 0) ui.icon(c, item.icon, .{ .size = text * k, .frame = (text + 4) * k, .color = if (on) t.foreground else t.muted });
            // Before its row is laid out, the room the panel leaves it.
            const words_w = w - 2 * pad - 20 * k - if (item.icon.len > 0) (text + 14) * k else 0;
            words(c, item, listed.words, words_w, text, k, ink);
            if (listed.typed and item.group.len > 0) ui.text(c, item.group, .{ .size = text - 1.5, .color = t.muted });
            if (item.key) |s| labels.keys(c, keyText(c, s));
            if (!live or item.disabled) continue;
            if (it.hovered and pointer_moved and !on) {
                palette.active = id;
                palette.place = keys_mod.placeOf(id, ok) orelse palette.place;
                c.changed = true;
            }
            if (!opening and (it.clicked or (press != 0 and press == it.id))) chosen = i;
        }
        if (listed.more > 0) {
            const more = ui.div(c).row().wFull().h(more_h).itemsCenter().px(10 * k);
            defer more.end();
            ui.text(c, moreText(c, opts.more_text, listed.more), .{ .size = text - 1.5, .color = t.muted });
        }
        box.end();
        if (live) ui.access.controls(c, palette.query.last_id, box_id);
    }

    if (opts.move_text.len > 0 or opts.choose_text.len > 0 or opts.close_text.len > 0) {
        rule(c);
        const foot = ui.div(c).row().wFull().itemsCenter().gap(14 * k).px(14 * k).py(8 * k);
        defer foot.end();
        // What the keys do is for the eye: a screen reader has the list.
        ui.access.hide(c, foot.index);
        hint(c, &.{ "↑", "↓" }, opts.move_text, text, k);
        hint(c, &.{"Enter"}, opts.choose_text, text, k);
        hint(c, &.{"Esc"}, opts.close_text, text, k);
    }

    if (!live) return null;
    if (chosen != null) palette.open = false;
    return chosen;
}

/// As the frame ends: an open palette that closed gives the keyboard
/// back where it was before it opened, if that is still there.
fn settle(c: *ui.Context, palette: *CommandPalette) void {
    defer palette.was_open = palette.open;
    if (!palette.was_open or palette.open) return;
    c.changed = true;
    const there = c.wasFocusable(palette.before);
    if (there) c.focusId(palette.before) else if (c.focusedId() == palette.query.last_id) c.focusId(0);
}

/// Keeps Tab and Shift-Tab in the query, whose id is `query`: as a key, a
/// shortcut or an editing command for it, none goes on.
fn keepTab(c: *ui.Context, query: u64) void {
    if (c.input.key == .tab) core.takeKey(c);
    if (c.input.shortcut) |s| if (s.key == ui.Shortcut.tab and !s.cmd and !s.ctrl and !s.alt) {
        _ = core.takeShortcut(c, s);
    };
    core.dropCommand(c, query, .insert_tab);
}

/// Whether row `r` is the first of its group, which a heading leads.
fn startsGroup(items: []const Item, rows: []const usize, r: usize) bool {
    const group = items[rows[r]].group;
    if (group.len == 0) return false;
    return r == 0 or !std.mem.eql(u8, items[rows[r - 1]].group, group);
}

/// An item's id, from its `id` or else its texts: the same item has it
/// however the list is filtered or ordered.
fn idOf(item: Item) u64 {
    if (item.id) |id| return std.hash.Wyhash.hash(0x636d6469, std.mem.asBytes(&id));
    var h = std.hash.Wyhash.init(0x636d64);
    h.update(item.group);
    h.update("\x00");
    h.update(item.title);
    h.update("\x00");
    h.update(item.detail);
    return h.final();
}

/// Panics when two items have one `id`.
fn checkIds(c: *ui.Context, items: []const Item) void {
    var seen: std.AutoHashMapUnmanaged(u64, usize) = .empty;
    for (items, 0..) |item, i| if (item.id) |id| {
        const was = seen.fetchPut(c.alloc(), id, i) catch return;
        if (was) |w| std.debug.panic("commandPalette: items {d} and {d} have the id {d}", .{ w.value, i, id });
    };
}

/// A group's heading over its rows.
fn heading(c: *ui.Context, title: []const u8, h: f32, text: f32, k: f32) void {
    const box = ui.div(c).row().wFull().h(h).itemsEnd().px(10 * k).pb(5 * k);
    defer box.end();
    ui.text(c, title, .{ .size = text - 2.5, .weight = .semibold, .color = theme.tokens(c).muted });
    ui.access.describe(c, box.index, .{ .role = .static_text, .label = title, .header = true });
}

/// A row's title, the letters the words typed found lit in `ink`, and its
/// detail after it, muted: the title takes the room it needs, the detail
/// what is left, each cut short where its room ends, `room_w` before the
/// row is laid out.
fn words(c: *ui.Context, item: Item, typed: []const []const u8, room_w: f32, text: f32, k: f32, ink: ui.Color) void {
    const t = theme.tokens(c);
    const title_style: ui.TextStyle = .{ .size = text, .color = t.foreground, .truncate = .ellipsis };
    const detail_style: ui.TextStyle = .{ .size = text - 1.5, .color = t.muted, .truncate = .ellipsis };
    const gap = 8 * k;
    const room = ui.div(c).row().w(0).grow().itemsCenter().gap(gap);
    defer room.end();
    const space = if (measure.lastSize(c, room.index)) |s| s.w else room_w;
    const title_w = @min(@ceil(measure.textWidth(c, item.title, title_style)) + 1, space);
    {
        const box = ui.div(c).row().w(title_w);
        defer box.end();
        ui.richText(c, item.title, lit(c, item.title, typed, ink), title_style);
    }
    const left = space - title_w - gap;
    if (item.detail.len > 0 and left > 12 * k) {
        const box = ui.div(c).row().w(left);
        defer box.end();
        ui.text(c, item.detail, detail_style);
    }
}

/// The spans that light the letters of `title` the words typed found in
/// it, in `ink`, semibold.
fn lit(c: *ui.Context, title: []const u8, typed: []const []const u8, ink: ui.Color) []const ui.Span {
    if (typed.len == 0) return &.{};
    const a = c.alloc();
    const on = a.alloc(bool, title.len) catch return &.{};
    @memset(on, false);
    var at: [match.max_word]u16 = undefined;
    for (typed) |word| if (match.loose(word, title, &at)) |f| for (at[0..f.len]) |p| {
        on[p] = true;
    };
    var spans: std.ArrayList(ui.Span) = .empty;
    var i: usize = 0;
    while (i < title.len) {
        const n = std.unicode.utf8ByteSequenceLength(title[i]) catch 1;
        var end = @min(i + n, title.len);
        if (on[i]) {
            // A letter lit with the marks written after it.
            end = letters.pastMarks(title, end);
            const last = if (spans.items.len > 0) &spans.items[spans.items.len - 1] else null;
            if (last != null and last.?.end == i) last.?.end = @intCast(end) else spans.append(a, .{ .start = @intCast(i), .end = @intCast(end), .color = ink, .weight = .semibold }) catch break;
        }
        i = end;
    }
    return spans.items;
}

/// A rule across the panel.
fn rule(c: *ui.Context) void {
    ui.div(c).wFull().h(1).bg(theme.tokens(c).border).end();
}

/// Keys as caps, and what they do; nothing when `what` is empty.
fn hint(c: *ui.Context, keys: []const []const u8, what: []const u8, text: f32, k: f32) void {
    if (what.len == 0) return;
    const box = ui.div(c).row().itemsCenter().gap(6 * k);
    defer box.end();
    for (keys) |key| labels.keys(c, key);
    ui.text(c, what, .{ .size = text - 2.5, .color = theme.tokens(c).muted });
}

/// `format` with `{}` as `n`.
fn moreText(c: *ui.Context, format: []const u8, n: usize) []const u8 {
    const at = std.mem.indexOf(u8, format, "{}") orelse return format;
    return c.print("{s}{d}{s}", .{ format[0..at], n, format[at + 2 ..] });
}

/// `s` written as the platform writes keys: the Mac's symbols, Control,
/// Option, Shift and Command in its order (⌃⌥⇧⌘K); elsewhere words
/// joined by `+`, Command as Control (Ctrl+Alt+Shift+K).
pub fn keyText(c: *ui.Context, s: ui.Shortcut) []const u8 {
    return keyTextOn(c, s, ui.keys.mac);
}

/// `keyText` as `mac` or another platform writes it.
pub fn keyTextOn(c: *ui.Context, shortcut: ui.Shortcut, mac: bool) []const u8 {
    var s = shortcut;
    if (!mac and s.cmd) {
        s.cmd = false;
        s.ctrl = true;
    }
    var key_buf: [8]u8 = undefined;
    const key = keyName(&key_buf, s.key, mac);
    if (mac) return c.print("{s}{s}{s}{s}{s}", .{ if (s.ctrl) "⌃" else "", if (s.alt) "⌥" else "", if (s.shift) "⇧" else "", if (s.cmd) "⌘" else "", key });
    return c.print("{s}{s}{s}{s}", .{ if (s.ctrl) "Ctrl+" else "", if (s.alt) "Alt+" else "", if (s.shift) "Shift+" else "", key });
}

/// A key's name on a cap: a letter as a capital, the arrows as arrows,
/// and the rest as the platform names them.
fn keyName(buf: *[8]u8, key: u21, mac: bool) []const u8 {
    const S = ui.Shortcut;
    return switch (key) {
        S.up => "↑",
        S.down => "↓",
        S.left => "←",
        S.right => "→",
        S.enter => if (mac) "↩" else "Enter",
        S.escape => "Esc",
        S.tab => if (mac) "⇥" else "Tab",
        S.backspace => if (mac) "⌫" else "Backspace",
        S.forward_delete => if (mac) "⌦" else "Delete",
        S.home => if (mac) "↖" else "Home",
        S.end => if (mac) "↘" else "End",
        S.page_up => if (mac) "⇞" else "PgUp",
        S.page_down => if (mac) "⇟" else "PgDn",
        S.insert => "Insert",
        ' ' => "Space",
        0xF704...0xF717 => std.fmt.bufPrint(buf, "F{d}", .{key - 0xF704 + 1}) catch "",
        else => blk: {
            if (key < 128) {
                buf[0] = std.ascii.toUpper(@intCast(key));
                break :blk buf[0..1];
            }
            const n = std.unicode.utf8Encode(key, buf) catch break :blk "";
            break :blk buf[0..n];
        },
    };
}

test {
    _ = @import("command_palette_match.zig");
    _ = @import("command_palette_tests.zig");
    _ = @import("command_palette_modal_tests.zig");
    _ = @import("command_palette_cases_tests.zig");
}
