//! The grid's selection: a row picked alone, added, or a run of rows
//! from where the selection started, by clicks and the keys; jumping to
//! a row; a row held and moved to drag the selection out; the selection
//! kept on its rows' keys as the rows change; and the selection kept by
//! the caller as a key.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const grid_mod = @import("grid.zig");
const Grid = grid_mod.Grid;
const Options = grid_mod.Options;
const keys = @import("grid_keys.zig");
const lay_mod = @import("grid_layout.zig");
const groups_mod = @import("grid_groups.zig");
const core = @import("core.zig");

/// A selection past the rows shown moves back to the last of them. A
/// caller's key there stays the caller's: no row is selected while it
/// is hidden, and nothing is chosen.
pub fn limit(c: *ui.Context, opts: Options) void {
    const shown = lay_mod.rowsShown(opts);
    if (opts.selected) |s| if (s.*) |i| if (i >= shown) {
        if (opts.selected_key != null) {
            s.* = null;
        } else {
            s.* = if (shown > 0) shown - 1 else null;
            c.changed = true;
        }
    };
}

/// A row held down: which, where the pointer went down, and whether it
/// has moved far enough to drag. In a keyed grid, the box held down in
/// the row (the row itself or one of its controls) and the row's key.
pub const Press = struct {
    row: ?usize = null,
    x: f32 = 0,
    y: f32 = 0,
    dragging: bool = false,
    held: u64 = 0,
    key: u64 = 0,
};

/// The pointer still names the last painted box on the release frame.
/// Cancel its press before any control in a moved row can take it.
pub fn held(c: *ui.Context, opts: Options) Press {
    if (c.input.pressed or !(c.input.down or c.input.released)) return .{};
    const press = lay_mod.state(c, Press).*;
    if (press.held != 0) {
        const i = press.row.?;
        if (i >= lay_mod.rowsShown(opts) or opts.keys == null or keyHash(opts.keys.?[i]) != press.key) {
            core.cancelPress(c, press.held);
            return .{};
        }
    }
    return press;
}

/// Keep a held control only while it stays in view. One hidden or
/// scrolled away needs a fresh press.
pub fn keepPress(g: *Grid) void {
    if (g.press.held != 0 and !core.madeId(g.c, g.press.held, g.box.index)) {
        core.cancelPress(g.c, g.press.held);
        g.press = .{};
    }
    lay_mod.state(g.c, Press).* = g.press;
}

/// Follows row `i` held down: true once it has moved far enough to
/// drag, when the row is selected unless it is already.
pub fn pressDrags(g: *Grid, i: usize) bool {
    const m = g.c.input.mouse;
    if (g.press.row != i) {
        g.press = .{ .row = i, .x = m.x, .y = m.y };
        return false;
    }
    if (g.press.dragging or @abs(m.x - g.press.x) + @abs(m.y - g.press.y) < 4 * g.opts.scale) return false;
    g.press.dragging = true;
    if (!g.isSelected(i)) g.pick(i, .only);
    g.c.changed = true;
    return true;
}

/// Starts dragging `text` out of the grid, with the row being built as
/// what is seen dragged: in the frame `Row.drag_started` says so.
pub fn dragOut(g: *Grid, text: []const u8) void {
    const r = g.row orelse return;
    g.c.startDrag(r.index, text);
}

/// Selects row `i` alone, if rows select, and scrolls it into view:
/// where `typed` leads. The grid is drawn again to show it.
pub fn jump(g: *Grid, i: usize) void {
    if (i >= lay_mod.rowsShown(g.opts)) return;
    g.pick(i, .only);
    g.jump_to = i;
    g.c.changed = true;
}

/// Row `i` is selected: among `selection`'s, or `selected` without it.
pub fn isSelected(g: *const Grid, i: usize) bool {
    if (g.opts.selection) |m| return m[i];
    return if (g.opts.selected) |s| s.* == i else false;
}

pub const Pick = enum { only, toggle, extend };

/// Makes row `i` the selected one, and changes `selection` as `how` says:
/// `i` alone, `i` added or taken away, or every row from the anchor
/// to `i`.
pub fn pick(g: *Grid, i: usize, how: Pick) void {
    if (g.sorting != null) afterSort(g);
    const s = g.opts.selected orelse return;
    s.* = i;
    const m = g.opts.selection orelse return;
    switch (how) {
        .only => {
            @memset(m, false);
            m[i] = true;
            g.anchor = i;
        },
        .toggle => {
            m[i] = !m[i];
            g.anchor = i;
        },
        .extend => {
            const from = g.anchor orelse i;
            g.anchor = from;
            @memset(m, false);
            @memset(m[@min(from, i) .. @max(from, i) + 1], true);
        },
    }
}

/// Follows the keys with `selection`: the row they moved to alone, or with
/// Shift the rows from the anchor to it.
pub fn useKeys(g: *Grid, before: ?usize, k: keys.Keys) void {
    // Enter opens the row the keys are on while it is selected: not one
    // Cmd-click (Ctrl-click) took out of the selection.
    g.opened = if (k.opened) |i| (if (g.isSelected(i)) i else null) else null;
    const s = g.opts.selected orelse return;
    const i = s.* orelse return;
    if (i != before) g.pick(i, if (k.extend) .extend else .only);
}

/// What the grid keeps between frames to follow its selection by key
/// (`Options.keys`): the selected row's key and where it was, and with
/// `selection`, the anchor's key, the keys' print and how many rows were
/// selected, their keys kept in `Marked`s.
const KeyFollow = struct {
    key: u64 = 0,
    at: ?usize = null,
    anchor: u64 = 0,
    print: u64 = 0,
    marked: u32 = 0,
};

/// The keys of four rows selected together and the rows they were at,
/// as many as a state holds, in the rows' order.
const Marked = struct { keys: [per_marked]u64 = @splat(0), at: [per_marked]u32 = @splat(0) };
const per_marked = 4;

/// The rows selected together when their keys were last kept, as one
/// number, the frame they were kept in, and how many rows there were.
const Marks = struct { print: u64 = 0, frame: u64 = 0, rows: usize = 0 };

/// The keys of the headings over the selected row while it shows, the
/// nearest first: its group's heading, then those of the groups it is
/// in. A row folded away selects the nearest of them that shows.
const Over = struct { keys: [6]u64 = @splat(0) };

/// How many frames the kept keys stand without being kept again: fewer
/// than the 120 after which nanoui forgets a state no one asked for.
const keep_for = 60;

/// A key as the grid keeps it: never 0, which is none.
pub fn keyHash(key: []const u8) u64 {
    return std.hash.Wyhash.hash(0, key) | 1;
}

/// The keys in order, as one number: it changes when the rows do.
fn keysPrint(ks: []const []const u8) u64 {
    var h = std.hash.Wyhash.init(0);
    for (ks) |key| {
        h.update(std.mem.asBytes(&key.len));
        h.update(key);
    }
    return h.final() | 1;
}

fn find(ks: []const []const u8, key: u64) ?usize {
    for (ks, 0..) |x, i| if (keyHash(x) == key) return i;
    return null;
}

/// Keys that have to follow the caller's in-place sort between `grid`
/// and the first `next`. Only built on a frame that changed the sort.
pub const Sorting = struct {
    selected: u64 = 0,
    anchor: u64 = 0,
    marked: std.AutoHashMapUnmanaged(u64, void) = .empty,
};

/// Keeps the selection as it stands after this frame's keys, even if
/// the caller changes the rows before drawing them.
pub fn beforeSort(g: *const Grid) ?Sorting {
    const ks = g.opts.keys orelse return null;
    const s = g.opts.selected orelse return null;
    var old: Sorting = .{};
    if (s.*) |i| old.selected = keyHash(ks[i]);
    if (g.anchor) |i| old.anchor = keyHash(ks[i]);
    if (g.opts.selection) |m| {
        for (m, ks) |on, key| if (on) {
            old.marked.put(g.c.alloc(), keyHash(key), {}) catch @panic("grid: out of memory");
        };
    }
    return old;
}

/// Finds the same rows before the first row is drawn. Sorting changes
/// the positions, never the choice reported to the caller.
pub fn afterSort(g: *Grid) void {
    const old = g.sorting.?;
    g.sorting = null;
    const ks = g.opts.keys.?;
    const s = g.opts.selected.?;
    if (old.selected != 0) s.* = find(ks, old.selected);
    if (g.opts.selected_key) |sk| {
        if (sk.*) |key| g.key_at = rowOf(ks, key, g.key_at);
        if (g.key_at) |i| s.* = i;
    }
    limit(g.c, g.opts);
    if (old.anchor != 0) g.anchor = find(ks, old.anchor);
    if (g.opts.selection) |m| {
        for (m, ks) |*flag, key| flag.* = old.marked.contains(keyHash(key));
        g.print = keysPrint(ks);
    }
}

/// What following the keys found: the key of a selected row that is
/// gone, the keys' print, and where the anchor went when the rows changed.
pub const Followed = struct {
    lost: u64 = 0,
    print: u64 = 0,
    anchor: ??usize = null,
};

/// Keeps the selection on its rows' keys when the rows changed under it
/// (`Options.keys`), at the start of the grid. A caller that moved the
/// selection itself keeps its own; with `selected_key`, `key_moved` says it
/// did (`ByKey.moved`).
pub fn followKeys(c: *ui.Context, opts: Options, key_moved: bool) Followed {
    const ks = opts.keys orelse return .{};
    const s = opts.selected orelse return .{};
    const was = lay_mod.state(c, KeyFollow).*;
    if (opts.selection) |m| return followMarked(c, ks, s, m, was, opts.selected_key == null, key_moved);
    // With `selected_key`, the caller's key says where the selection is.
    if (opts.selected_key != null) return .{};
    if (s.* != was.at or was.key == 0) return .{};
    if (s.*) |i| if (i < ks.len and keyHash(ks[i]) == was.key) return .{};
    if (find(ks, was.key)) |j| {
        s.* = j;
        c.changed = true;
        return .{};
    }
    // Gone. A group folded over it selects its heading, as without keys.
    if (opts.groups) |gs| if (foldedOver(gs, ks, lay_mod.state(c, Over).*)) |j| {
        s.* = j;
        c.changed = true;
        return .{};
    };
    if (s.* != null) c.changed = true;
    s.* = null;
    return .{ .lost = was.key };
}

/// The keys of the headings over row `i` in view, the nearest first, as
/// many as `Over` holds.
fn headingsOver(gs: groups_mod.Groups, ks: []const []const u8, i: usize) Over {
    var over: Over = .{};
    if (i >= gs.count() or i >= ks.len) return over;
    // A heading is under its group's parent; a row, under its group.
    var g: ?usize = switch (gs.at(i)) {
        .heading => |h| if (gs.groups[h.group].depth > 0) gs.parent(h.group) else null,
        .row => |r| r.group,
    };
    var n: usize = 0;
    while (g) |x| {
        if (n == over.keys.len) break;
        const p = gs.place[x] orelse break;
        const sh = gs.shown[p];
        // A group of one shown as its row alone has no heading.
        if (!sh.single and sh.start < ks.len) {
            over.keys[n] = keyHash(ks[sh.start]);
            n += 1;
        }
        g = if (gs.groups[x].depth > 0) gs.parent(x) else null;
    }
    return over;
}

/// Where the heading is that a row gone from view was under, when a
/// group folded over it: of the headings that were over it (`over`), the
/// nearest that shows, found by its key, when its group is folded. Null
/// when none shows, or the nearest that does is open, as when the row is
/// gone from its group.
fn foldedOver(gs: groups_mod.Groups, ks: []const []const u8, over: Over) ?usize {
    if (over.keys[0] == 0) return null;
    var nearest: usize = over.keys.len;
    var found: ?groups_mod.Groups.Shown = null;
    for (gs.shown) |sh| {
        if (sh.single or sh.start >= ks.len) continue;
        const h = keyHash(ks[sh.start]);
        for (over.keys[0..nearest], 0..) |k, n| {
            if (k == 0) break;
            if (k != h) continue;
            nearest = n;
            found = sh;
            break;
        }
        if (nearest == 0) break;
    }
    const sh = found orelse return null;
    return if (gs.open[sh.group]) null else sh.start;
}

/// Follows `selection` and `selected` by key, when the rows changed: each
/// row selected before is selected again where it is now, and one that is
/// gone is dropped. Flags the caller only added since the grid last left
/// `selection` stand beside them, and a selection it set itself is left
/// as it is (`Change`); `selected` too when the caller changed it, or
/// without `own`, when the caller keeps it as a key. When it changed no
/// flag, one past the rows there were is left over from when there were
/// more, and is cleared, unless the caller moved the selection to a row
/// there that it flagged, as when it adds rows and selects them: those
/// stand.
fn followMarked(c: *ui.Context, ks: []const []const u8, s: *?usize, m: []bool, was: KeyFollow, own: bool, key_moved: bool) Followed {
    const print = keysPrint(ks);
    if (was.print == 0 or print == was.print) return .{ .print = print };
    var at: std.AutoHashMapUnmanaged(u64, usize) = .empty;
    const a = c.alloc();
    at.ensureTotalCapacity(a, @intCast(ks.len)) catch @panic("grid: out of memory");
    for (ks, 0..) |key, i| at.putAssumeCapacity(keyHash(key), i);
    const rows = @min(lay_mod.state(c, Marks).rows, m.len);
    const change = changeOf(c, m, was, rows, &at);
    if (change == .none) {
        const moved = if (own) s.* != was.at else key_moved;
        const added = if (s.*) |i| moved and i >= rows and i < m.len and m[i] else false;
        @memset(if (added) m[0..rows] else m, false);
    } else if (change == .added) {
        // Off where they were, before any is on where it is now.
        var n: usize = 0;
        while (n < was.marked) : (n += per_marked) {
            const chunk = lay_mod.stateAt(c, Marked, n / per_marked).*;
            for (chunk.at[0..@min(per_marked, was.marked - n)]) |i| if (i < rows) {
                m[i] = false;
            };
        }
    }
    if (change != .set) {
        var n: usize = 0;
        while (n < was.marked) : (n += per_marked) {
            const chunk = lay_mod.stateAt(c, Marked, n / per_marked).*;
            for (chunk.keys[0..@min(per_marked, was.marked - n)]) |key| if (at.get(key)) |i| {
                m[i] = true;
            };
        }
    }
    if (own and s.* == was.at) s.* = if (was.key != 0) at.get(was.key) else null;
    c.changed = true;
    return .{ .print = print, .anchor = if (was.anchor != 0) at.get(was.anchor) else null };
}

/// What the caller did to `selection` since the grid last kept its keys:
/// nothing; it only turned flags on, beside those the grid left; or it
/// set the selection itself, for the rows as they are now: it turned one
/// of the grid's off, or has flagged the rows they moved to already, as a
/// caller does that keeps the flags with its rows.
const Change = enum { none, added, set };

/// The `Change` among the first `rows`, those there were and are, with
/// `at` where each key is now.
fn changeOf(c: *ui.Context, m: []const bool, was: KeyFollow, rows: usize, at: *const std.AutoHashMapUnmanaged(u64, usize)) Change {
    // The rows the grid left selected among them, each still selected.
    var left: usize = 0;
    // Whether each that moved is flagged where it is now, and one of them
    // where none was before: the caller moved the flags.
    var carried = true;
    var fresh = false;
    const before = c.alloc().alloc(bool, m.len) catch @panic("grid: out of memory");
    @memset(before, false);
    var n: usize = 0;
    while (n < was.marked) : (n += per_marked) {
        const chunk = lay_mod.stateAt(c, Marked, n / per_marked).*;
        const len = @min(per_marked, was.marked - n);
        for (chunk.at[0..len]) |i| {
            if (i < rows) {
                if (!m[i]) return .set;
                left += 1;
                before[i] = true;
            }
        }
    }
    n = 0;
    while (n < was.marked) : (n += per_marked) {
        const chunk = lay_mod.stateAt(c, Marked, n / per_marked).*;
        const len = @min(per_marked, was.marked - n);
        for (chunk.keys[0..len], chunk.at[0..len]) |key, i| {
            const now = at.get(key) orelse continue;
            if (now == i) continue;
            if (!m[now]) carried = false else if (!before[now]) fresh = true;
        }
    }
    var on: usize = 0;
    for (m[0..rows]) |x| on += @intFromBool(x);
    if (on == left) return .none;
    return if (fresh and carried) .set else .added;
}

/// Keeps the selected rows' keys for the next frame, in `Grid.end`. With
/// `selection`, they are kept again only when the rows or the selection
/// changed, or when they have stood a while; otherwise they stand, so a
/// long selection costs nothing while it stays.
pub fn keepKeys(g: *Grid) void {
    const ks = g.opts.keys orelse return;
    const s = g.opts.selected orelse return;
    const c = g.c;
    const was = lay_mod.state(c, KeyFollow).*;
    var kept: KeyFollow = .{ .at = s.*, .print = g.print };
    kept.key = if (s.*) |i| (if (i < ks.len) keyHash(ks[i]) else 0) else g.lost;
    if (g.opts.groups) |gs| lay_mod.state(c, Over).* = if (s.*) |i| headingsOver(gs, ks, i) else .{};
    if (g.opts.selection) |m| {
        if (g.anchor) |i| if (i < ks.len) {
            kept.anchor = keyHash(ks[i]);
        };
        const print = std.hash.Wyhash.hash(0, std.mem.sliceAsBytes(m)) | 1;
        const marks = lay_mod.state(c, Marks);
        if (marks.print == print and was.print == g.print and c.frame - marks.frame < keep_for) {
            kept.marked = was.marked;
            lay_mod.state(c, KeyFollow).* = kept;
            return;
        }
        marks.* = .{ .print = print, .frame = c.frame, .rows = m.len };
        var n: usize = 0;
        var chunk: Marked = .{};
        for (m, 0..) |on, i| {
            if (!on) continue;
            chunk.keys[n % per_marked] = keyHash(ks[i]);
            chunk.at[n % per_marked] = @intCast(i);
            n += 1;
            if (n % per_marked == 0) lay_mod.stateAt(c, Marked, n / per_marked - 1).* = chunk;
        }
        if (n % per_marked != 0) lay_mod.stateAt(c, Marked, n / per_marked).* = chunk;
        kept.marked = @intCast(n);
    }
    lay_mod.state(c, KeyFollow).* = kept;
}

/// What selecting by the caller's key (`Options.selected_key`) found at
/// the start of the grid.
pub const ByKey = struct {
    /// The row whose key it is; null when no row has it.
    at: ?usize = null,
    /// The caller set another key than the grid last chose, or the grid
    /// is new: its row is scrolled into view, and Shift selects from it.
    moved: bool = false,
    /// The key, when no row is selected, kept for the next frame.
    lost: u64 = 0,
};

/// With `Options.selected_key`, points `opts.selected` at a row index
/// kept for this frame, its key's row, so clicks, the keys, typing and
/// folding move it as they move `selected`; `Grid.end` says in `chosen`
/// where it went. A group folded over the key's row selects its heading,
/// while the key is the one the grid last had: another key the caller
/// sets is its own, and selects nothing when no row has it.
pub fn byKey(c: *ui.Context, opts: *Options) ByKey {
    const sk = opts.selected_key orelse return .{};
    const ks = opts.keys.?;
    const slot = c.alloc().create(?usize) catch @panic("grid: out of memory");
    opts.selected = slot;
    const key = sk.*;
    const was = lay_mod.state(c, KeyFollow).*;
    const at: ?usize = if (key) |want| rowOf(ks, want, was.at) else null;
    slot.* = at;
    const h: u64 = if (key) |want| keyHash(want) else 0;
    if (at == null and h != 0 and h == was.key) if (opts.groups) |gs| {
        slot.* = foldedOver(gs, ks, lay_mod.state(c, Over).*);
    };
    return .{ .at = at, .moved = h != was.key, .lost = if (slot.* == null) h else 0 };
}

/// The row whose key is `want`: the row selected last frame (`hint`) when
/// its key still is, so a selection that stays costs no scan of the rows;
/// else the first row with it.
fn rowOf(ks: []const []const u8, want: []const u8, hint: ?usize) ?usize {
    if (hint) |i| if (i < ks.len and std.mem.eql(u8, ks[i], want)) return i;
    for (ks, 0..) |x, i| if (std.mem.eql(u8, x, want)) return i;
    return null;
}

/// With `Options.selected_key`: the key of the row the grid selected
/// this frame, in `Grid.end`; null when the selection didn't move.
pub fn chosen(g: *const Grid) ?[]const u8 {
    if (g.opts.selected_key == null) return null;
    const i = g.opts.selected.?.* orelse return null;
    if (g.key_at == i) return null;
    return g.opts.keys.?[i];
}
