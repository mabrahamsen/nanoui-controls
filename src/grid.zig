//! A grid: rows of cells under a header of column titles, each column
//! lined up from row to row. Clicking a sortable column's title sorts by
//! it, and clicking it again sorts the other way. Only the rows in view are
//! built, as with `ui.list`, so a long grid costs what a screenful does.
//!
//! The grid fills the room left in its parent, which needs a bounded
//! height: a pane in a window, not something that scrolls itself. Given
//! `max_rows`, it shows at most that many instead, without scrolling, and takes only
//! their height.
//!
//! Columns can hide, in narrow windows or when the caller says so, and
//! keep their numbers. `cell` opens a hidden one's cell without drawing
//! it; `cellAt` skips it, and what would be drawn in it.
//!
//! Given `selected`, a click selects a row, and the grid takes the
//! keyboard as the pager does: a click in it or Tab gives it the keyboard
//! (`focused`), and `c.focusNext` before `grid` does at the start. While
//! it has it, Up and Down move the selection a row, Page Up and Page
//! Down a view, and Home and End to the ends, scrolling it into view;
//! the selection is grey while something else has it. Two grids in a
//! window take the keys in turn.
//! Enter or a double click opens the row (`Row.opened`). Given `selection`
//! too, Cmd-click (Ctrl-click off the Mac) adds or takes away a row,
//! Shift-click and Shift with the keys select a run of rows, and Cmd+A
//! (Ctrl+A) selects them all. Given `keys`, what each row is, the
//! selection stays on its rows as they re-sort, filter or refresh; with
//! `selected_key` in place of `selected`, the caller keeps it as a key,
//! set from anywhere, and copies in `chosen` after `end`.
//!
//! Typing while the grid has the keyboard jumps to a row: the grid keeps
//! the text (`typed`), the caller finds the first row it begins, and
//! `jump` selects that row and scrolls to it.
//!
//! Rows can be grouped under headings that fold (`groups`, with
//! `GridGroups`), and drawn as cards (`rows = .cards`), and the grid can
//! be in a card itself (`card`). While the rows load, `loading` sketches
//! them, or with rows in, draws a thin progress line. `back` and
//! `escaped` report Backspace (or Cmd+Up) and Escape.
//!
//! Given `widths`, dragging the edge after a title resizes its column, a
//! double click fits it to its contents, and one past the last title fits
//! them all (`fitAll`, and `resetWidths` back). Given `order`, dragging a
//! title moves its column. With `scroll_x`, columns that don't fit scroll
//! sideways, the first staying in place with `freeze_first`. A cell whose
//! text is cut off shows all of it on hover.
//!
//!     const columns = [_]controls.GridColumn{
//!         .{ .title = "Name", .sortable = true },
//!         .{ .title = "Size", .width = 80, .alignment = .end, .sortable = true, .descending_first = true },
//!     };
//!     var g = controls.grid(c, &columns, .{ .count = files.len, .sort = &sort });
//!     if (g.sorted) sortFiles(files, sort);
//!     while (g.next()) |row| {
//!         g.cell();
//!         ui.text(c, files[row.index].name, .{});
//!         g.cell();
//!         ui.text(c, files[row.index].size, .{});
//!     }
//!     g.end();
const std = @import("std");
const builtin = @import("builtin");
const nanoui = @import("nanoui");
const shape_mod = @import("shape.zig");
const ui = nanoui.ui;
const kit = nanoui.kit;
const keys = @import("grid_keys.zig");
const lay_mod = @import("grid_layout.zig");
const Layout = lay_mod.Layout;
const header = @import("grid_header.zig").header;
const groups_mod = @import("grid_groups.zig");
const loading_mod = @import("grid_loading.zig");
const rows = @import("grid_rows.zig");
const cells = @import("grid_cells.zig");
const widths_mod = @import("grid_widths.zig");
const select = @import("grid_select.zig");
const parts = @import("parts.zig");
const surface = @import("surface.zig");
const Surface = surface.Surface;

pub const Column = struct {
    title: []const u8 = "",
    /// Its width in points; null takes a share of the room the fixed
    /// columns leave, as `flex` says.
    width: ?f32 = null,
    /// Its share of the room left, against the other columns without a
    /// width: 2 takes twice what 1 does.
    flex: f32 = 1,
    /// The narrowest it gets, taking room or resized, in points before
    /// `scale`.
    min_width: f32 = 40,
    /// Where its cells' contents and its title sit: numbers line up at
    /// the end, a mark or a short status may sit in the center.
    alignment: Alignment = .start,
    /// Clicking its title sorts by it.
    sortable: bool = false,
    /// Sorts by it largest or newest first, the first time it is clicked.
    descending_first: bool = false,
    /// Shown only in windows at least this wide, in points before `scale`.
    min_window_width: f32 = 0,
    /// Shown only while the grid itself is at least this wide, in points
    /// before `scale`: it gives way when a pane beside the grid narrows it,
    /// not only the window.
    min_grid_width: f32 = 0,

    /// As nanoui's names for where a row's contents go.
    pub const Alignment = enum { start, center, end };
};

/// The column the rows are sorted by, and which way.
pub const Sort = struct {
    column: usize = 0,
    descending: bool = false,
};

pub const Options = struct {
    /// How many rows.
    count: usize,
    /// A row's height, in points before `scale`.
    row_height: f32 = 28,
    /// Lines of text a row has room for: each past the first adds to
    /// `row_height`, for cells drawn with `twoLines`.
    lines: u8 = 1,
    /// Between rows, in points before `scale`.
    gap: f32 = 2,
    /// Between columns, in points before `scale`.
    column_gap: f32 = 10,
    /// The order the rows are in, which the header shows and changes.
    sort: ?*Sort = null,
    /// Rows light up under the pointer, when they are `clickable`; false
    /// keeps them still, for a grid whose rows take clicks but would
    /// rather not show it.
    hover: bool = true,
    /// Rows take clicks: they report them, select, light up under the
    /// pointer and show the pointing hand. False makes a table to read,
    /// whose rows do none of it (the keys still move `selected`, if
    /// given); a screen reader still hears them as rows.
    clickable: bool = true,
    /// Every other row is shaded.
    striped: bool = false,
    /// A line between rows, in the theme's border color; the rows then
    /// meet it square, without their rounded corners and `gap`.
    row_lines: bool = false,
    /// A line down the middle of the gap between columns, through the
    /// titles and the rows. With `freeze_first`, the frozen column has
    /// one at its edge whenever the others are scrolled.
    column_lines: bool = false,
    /// Shows this many rows at most, without scrolling, and takes only
    /// their height; null fills the room left and scrolls.
    max_rows: ?usize = null,
    /// Columns the caller hides, one flag a column, on top of their
    /// `min_window_width`.
    hidden: ?[]const bool = null,
    /// The selected row, kept by the caller, which clicks and keys
    /// change; a row past `count` moves back to the last. It is a row's
    /// index, so a caller that sorts finds its row again. Null, without
    /// `selected_key`: rows don't select.
    selected: ?*?usize = null,
    /// Rows selected together, one flag a row as long as `count`, kept by
    /// the caller; `selected` (or `selected_key`) is then the row the keys
    /// move, and is needed too. A click selects its row alone, Cmd-click
    /// (Ctrl-click off the Mac) adds or takes it away, Shift-click and
    /// Shift with the keys select every row from where the selection
    /// started, and Cmd+A (Ctrl+A) selects them all. Null: only the one
    /// row is.
    selection: ?[]bool = null,
    /// What each row is, one key a row as long as `count`, a heading's
    /// too: an id, a path, a number printed. The grid remembers the
    /// selected row's key, and when the rows change under it (re-sorted,
    /// filtered, refreshed), finds its row again and writes its index into
    /// `selected`. A key no row has leaves nothing selected and is kept,
    /// so its row is selected again when it comes back (a filter cleared);
    /// a group folded over it selects its heading, as without keys.
    /// `selection` follows its rows' keys too, dropping rows that are gone.
    /// Setting `selected` replaces the key. Null: the selection stays on
    /// its index.
    keys: ?[]const []const u8 = null,
    /// The selected row's key, kept by the caller, in place of `selected`
    /// and with `keys`: for a selection kept as an id and set from
    /// anywhere (a link, a search, Escape). Each frame the grid finds the
    /// row whose key it is and keeps nothing of it; clicks, the keys,
    /// typing, `jump` and folding move the selection as they move
    /// `selected`, and `Grid.chosen` says where to after `end`. A key no
    /// row has selects nothing until its row comes back; a heading's
    /// selects the heading. Another key than the grid last chose scrolls
    /// its row into view. A null key: no row is selected.
    selected_key: ?*const ?[]const u8 = null,
    /// Column widths the caller keeps, one a column, which dragging the
    /// edge after a title or fitting it changes, giving a column without
    /// a `width` the width it has on screen. A 0 is the column's own: its
    /// `width`, which it starts at, or else sharing the room by `flex`.
    /// When no column is left sharing the room, the last takes what is
    /// left. A hidden column keeps its width. Null: columns don't resize.
    widths: ?[]f32 = null,
    /// The order the columns show in, kept by the caller: column numbers,
    /// one a place, which dragging a title changes. Cells keep their
    /// numbers whatever the order. Null: the columns' own order, and
    /// titles don't move.
    order: ?[]usize = null,
    /// Columns that don't fit keep their widths, and the grid scrolls
    /// sideways (with the wheel's or the trackpad's x, or the bar under
    /// the rows) rather than cutting them off.
    scroll_x: bool = false,
    /// With `scroll_x`, the first column in the order stays in place as
    /// the others scroll, as a spreadsheet's names do.
    freeze_first: bool = false,
    /// A cell whose text is cut off shows all of it on hover.
    tooltips: bool = true,
    /// A row held and moved a few points starts a drag out of the grid
    /// (`Row.drag_started`), to which the caller gives what it carries
    /// with `dragOut`. The row is selected first, unless it is already,
    /// so the drag carries the selection. nanoui drags text out on macOS
    /// so far.
    drag_rows: bool = false,
    /// Scrolls the grid in this frame so this row is in view.
    scroll_to: ?usize = null,
    /// Shown under the titles when there are no rows, once they have
    /// loaded.
    empty: ?[]const u8 = null,
    /// The rows are loading: with none yet, a spinner, `label` and a
    /// progress bar over rows sketched in the columns; with rows in, a
    /// thin progress line under the titles. Set only while rows are
    /// being fetched: null when nothing was asked and when the request
    /// failed. While it is set, nanoui draws the window at every refresh
    /// of the display.
    loading: ?Loading = null,
    /// The rows are grouped under headings: what each row in view is.
    /// `count` is `groups.count()`. Draw a heading's row with `heading`.
    groups: ?groups_mod.Groups = null,
    /// How far in each level of a group goes, headings and rows, in
    /// points before `scale`.
    indent_step: f32 = 18,
    /// A group's rows fade in as it opens; false shows them at once, as
    /// reduced motion does.
    fade_in: bool = true,
    /// What a screen reader calls the grid ("Pull requests"): its rows are
    /// heard as a list by this name.
    label: []const u8 = "",
    /// What a screen reader says of a heading whose group is open, and
    /// folded.
    expanded_text: []const u8 = "expanded",
    collapsed_text: []const u8 = "collapsed",
    /// What a screen reader says of the sorted column's title, which way
    /// it sorts, and of a sortable title, what a click does.
    ascending_text: []const u8 = "sorted ascending",
    descending_text: []const u8 = "sorted descending",
    sort_hint_text: []const u8 = "Sorts the rows by this column",
    /// The column titles show; false leaves them out, and sorting by them.
    header: bool = true,
    /// Rows as plain rows, or as cards: the theme's surface, a border and
    /// its corners, with room between them.
    rows: RowLook = .plain,
    /// The grid in a box of its own, as `panel` draws one: the theme's
    /// surface, border and corners, 4 points of padding, the header and
    /// the rows inside it and the columns laid out in the room within.
    /// Null: no box.
    card: ?Surface = null,
    /// Multiplies the grid's lengths (widths, heights, gaps), for an app
    /// that zooms its layout along with `c.setZoom`, which zooms text. The
    /// kit sizes its controls with a `kit.Size`, as the pager does, but
    /// has no sizes for a grid.
    scale: f32 = 1,
    /// How far the header and the rows start their cells in, in points
    /// before `scale`.
    padding: f32 = 10,
    /// A line under the header.
    header_line: bool = true,
    title_style: TitleStyle = .{},
};

/// How far along loading rows is.
pub const Loading = struct {
    /// What is being waited for ("Asking the server…").
    label: []const u8 = "",
    /// How many of `total` pages or sources have answered; with `total`
    /// 0, how far along isn't known.
    done: usize = 0,
    total: usize = 0,
};

pub const RowLook = enum { plain, cards };

pub const Heading = rows.Heading;
pub const HeadingRow = rows.HeadingRow;
pub const HeadingChevron = rows.Chevron;
pub const TwoLines = rows.TwoLines;

/// The look of the column titles; null takes the theme's.
pub const TitleStyle = struct {
    size: f32 = 11,
    mono: bool = false,
    /// Null: medium, and semibold for the sorted column.
    weight: ?ui.Weight = null,
    color: ?ui.Color = null,
    /// The sorted column's title and arrow.
    sorted_color: ?ui.Color = null,
};

/// A row being built.
pub const Row = struct {
    index: usize,
    clicked: bool,
    hovered: bool,
    /// It is the selected row.
    selected: bool = false,
    /// Double-clicked, or Enter pressed while it is selected: open what
    /// it shows.
    opened: bool = false,
    /// Right-clicked, or Control-clicked on the Mac: show its context
    /// menu. It selects the row, unless it is selected already, so the
    /// menu acts on the selection.
    secondary_clicked: bool = false,
    /// It was held and moved far enough to drag: give `dragOut` what the
    /// drag carries, in this frame.
    drag_started: bool = false,
    grid: *Grid,

    /// Tints the row's edge in `s`'s color, a card's border or a plain
    /// row's leading edge: a failed run, a warning. Call it before the
    /// row's cells.
    pub fn status(r: Row, s: kit.Status) void {
        rows.rowStatus(r.grid, s);
    }
};

/// Opens the grid's box, which takes the room left in its parent, and
/// draws the header: build the rows with `next` and `cell`, then `end`.
pub fn grid(c: *ui.Context, columns: []const Column, given: Options) Grid {
    lay_mod.check(columns, given);
    // With `selected_key`, `selected` points at its row for this frame.
    var opts = given;
    const t = kit.tokens(c);
    const k = opts.scale;
    var card: ?ui.Div = null;
    if (opts.card) |s| {
        var d = surface.open(c, s, .{ .fill = t.surface, .border = t.border, .px = 4, .py = 4, .scale = k });
        if (opts.max_rows == null) {
            d = d.grow();
            c.node(d.index).style.min_height = 0;
        }
        card = d;
    }
    var box = ui.div(c).column().wFull();
    if (opts.max_rows == null) {
        box = box.grow();
        // It can be shorter than its rows, in a column that grows, and
        // scrolls them.
        c.node(box.index).style.min_height = 0;
    }
    const by = select.byKey(c, &opts);
    const followed = select.followKeys(c, opts);
    if (opts.keys == null) rows.follow(c, opts);
    // A selection past the rows shown moves back to the last of them.
    const shown = lay_mod.rowsShown(opts);
    if (opts.selected) |s| if (s.*) |i| if (i >= shown) {
        s.* = if (shown > 0) shown - 1 else null;
        c.changed = true;
    };
    const own = keys.take(c, box, opts.selected != null);
    // A list to a screen reader, its titles and rows elements of their own.
    ui.access.describe(c, box.index, .{ .role = .list, .label = opts.label });
    if (opts.selection) |m| if (own.focused and shown > 0 and c.shortcut(.{ .key = 'a', .cmd = true })) @memset(m[0..shown], true);
    // Copied in here and written back by `end`.
    const kept = lay_mod.state(c, Kept).*;
    const press: Press = if (c.input.down) lay_mod.state(c, Press).* else .{};
    const opening = lay_mod.state(c, rows.Opening).*;
    if (opts.loading) |l| if (!kept.loading and l.label.len > 0) ui.access.announce(c, l.label);
    const lay = lay_mod.layout(c, columns, opts, box, kept.sx);
    const head: @import("grid_header.zig").Head = if (opts.header) header(c, columns, opts, lay) else .{};
    if (opts.header and opts.header_line) ui.div(c).wFull().h(1).bg(t.border).end();
    if (opts.loading) |l| if (opts.count > 0) loading_mod.line(c, opts, l);
    var g: Grid = .{ .c = c, .box = box, .columns = columns, .opts = opts, .lay = lay, .anchor = kept.anchor, .press = press, .sorted = head.sorted, .focused = own.focused, .own = own.id, .fit = head.fit, .titles = head.titles, .card = card, .lost = followed.lost | by.lost, .print = followed.print, .key_at = by.at };
    if (followed.anchor) |a| g.anchor = a;
    if (by.moved) g.anchor = by.at;
    rows.fadeFrom(&g, opening);
    const row_gap = lay_mod.rowGap(opts);
    if (g.anchor) |a| if (a >= opts.count) {
        g.anchor = null;
    };
    const pitch = (lay_mod.rowHeight(opts) + row_gap) * k;
    const before = if (opts.selected) |s| s.* else null;
    rows.groupKeys(&g);
    keys.otherKeys(&g);
    // A page of sketched rows, while there are none to show yet.
    var sketched: usize = 0;
    if (opts.max_rows) |n| {
        g.rows_end = @min(n, opts.count);
        g.last = g.rows_end;
        select.useKeys(&g, before, keys.useKeys(c, own.focused, opts.selected, g.rows_end, n));
        g.plain = ui.div(c).column().wFull().gap(row_gap * k).pt(row_gap * k);
        sketched = n;
    } else {
        // The list's scroll and height as the last frame left them, to
        // page by a view, keep a row in it and say which rows it shows.
        const id = c.peekId(null);
        const view_h = if (c.rects.get(id)) |r| r.h else c.size.h;
        select.useKeys(&g, before, keys.useKeys(c, own.focused, opts.selected, opts.count, @max(1, @as(usize, @intFromFloat(view_h / pitch)))));
        var want = opts.scroll_to;
        if (kept.jump_to) |i| want = i;
        if (by.moved) if (by.at) |i| {
            want = i;
        };
        // Until the view is laid out, its height is a guess: the selected
        // row is scrolled to again in the next frame, once it is.
        if (by.moved or kept.jump_to != null) if (want) |i| if (c.rects.get(id) == null) {
            g.jump_to = i;
            c.frameIn(0);
        };
        if (opts.selected) |s| if (s.* != before) if (s.*) |i| {
            want = i;
        };
        const count: f32 = @floatFromInt(opts.count);
        var offset = ui.scrollOffset(c, id, .y);
        var scroll_to: ?f32 = null;
        if (want) |i| if (i < opts.count) {
            const top = @as(f32, @floatFromInt(i)) * pitch;
            const bottom = top + pitch + row_gap * k;
            if (top < offset) scroll_to = top else if (bottom > offset + view_h) scroll_to = bottom - view_h;
        };
        if (scroll_to) |y| offset = y;
        offset = std.math.clamp(offset, 0, @max(0, pitch * count - view_h));
        const pad = row_gap * k;
        g.first = @min(opts.count, @as(usize, @intFromFloat(@floor(@max(0, offset - pad) / pitch))));
        g.last = @min(opts.count, @as(usize, @intFromFloat(@ceil(@max(0, offset + view_h - pad) / pitch))));
        g.list = ui.list(c, .{ .count = opts.count, .row_height = lay_mod.rowHeight(opts) * k, .gap = row_gap * k, .padding = .{ .top = pad, .right = lay_mod.scrollbar_gutter }, .scroll_to = scroll_to });
        sketched = @max(1, @as(usize, @intFromFloat(@ceil(view_h / pitch))));
    }
    g.typed = keys.useTyping(c, own.focused, lay_mod.state(c, keys.Typing), opts.count);
    if (opts.count == 0) {
        if (opts.loading) |l| {
            loading_mod.sketch(c, columns, opts, lay, l, sketched);
        } else if (opts.empty) |text| {
            const d = ui.div(c).wFull().px(opts.padding * k).py(8 * k);
            defer d.end();
            ui.text(c, text, .{ .size = 13, .color = t.muted });
        }
    }
    return g;
}

/// What the grid keeps between frames: where Shift-click and Shift with
/// the keys select from, the row `jump` scrolls to next, how far the
/// columns are scrolled sideways, and whether it was loading.
const Kept = struct { anchor: ?usize = null, jump_to: ?usize = null, sx: f32 = 0, loading: bool = false };

/// A row held down: which, where the pointer went down, and whether it
/// has moved far enough to drag.
const Press = struct { row: ?usize = null, x: f32 = 0, y: f32 = 0, dragging: bool = false };

pub const Grid = struct {
    /// The rows in view this frame, from `first` up to but not including
    /// `last`: a caller that loads rows as they come into view fetches
    /// these, and the ones around them.
    first: usize = 0,
    last: usize = 0,
    /// The header changed the sort this frame: sort the rows before
    /// building them.
    sorted: bool,
    /// What has been typed to jump to a row, with this frame's typing;
    /// null when nothing was typed this frame. The caller finds the first
    /// row it begins (ignoring case, as Finder does) and `jump`s to it.
    typed: ?[]const u8 = null,
    /// The grid has the keyboard: its arrows, Enter, Cmd+A and typing are
    /// its. A click in it or Tab gives it the keyboard, and so does
    /// `c.focusNext` called just before `grid`.
    focused: bool,
    /// Backspace, or Cmd+Up (Alt+Up off the Mac), was pressed while the
    /// grid has the keyboard: a browser goes to the parent folder.
    back: bool = false,
    /// Escape was pressed while the grid has the keyboard, for an app that
    /// clears a search or closes a pane on it.
    escaped: bool = false,
    /// With `selected_key`, after `end`: the key of the row the grid
    /// selected this frame, by a click, the keys, typing, `jump` or a
    /// fold, which the caller copies into its own state, as it does what
    /// `sidebar`'s `end` returns. It points into `keys`. Null when the
    /// selection didn't move.
    chosen: ?[]const u8 = null,

    // The rest is the grid's own: callers read the fields above, and use
    // the methods.
    c: *ui.Context,
    box: ui.Div,
    /// The box round the grid, with `opts.card`.
    card: ?ui.Div = null,
    columns: []const Column,
    opts: Options,
    /// The id of the box that takes the keyboard for the grid; 0 without
    /// `selected`.
    own: u64,
    /// Where the columns go this frame.
    lay: Layout,
    /// Where Shift-click and Shift with the keys select from, and the row
    /// held down, kept by `end` for the next frame.
    anchor: ?usize,
    press: Press,
    /// The rows built; null with `opts.max_rows`, which builds them in
    /// `plain` from `next` up to `rows_end`.
    list: ?ui.ListRows = null,
    plain: ?ui.Div = null,
    next_row: usize = 0,
    rows_end: usize = 0,
    /// The row Enter opened this frame.
    opened: ?usize = null,
    /// The row `jump` scrolls to, in the next frame.
    jump_to: ?usize = null,
    /// The widths of the columns being fitted this frame, each the widest
    /// of its title and its cells in view (`grid_widths.fits`), and the
    /// titles' boxes.
    fit: ?[]f32 = null,
    titles: ?[]const u32 = null,
    /// The row and the cell being built, ended by the next or by `end`;
    /// the box past the frozen column that cuts the row's other cells
    /// off; and whether the row is under the pointer.
    row: ?ui.Div = null,
    cut: ?ui.Div = null,
    cell_box: ?ui.Div = null,
    cell_column: usize = 0,
    column: usize = 0,
    /// The cell open is a hidden column's, opened by `cell`; and the
    /// column a heading's title is in, which `cellAt` skips.
    cell_hidden: bool = false,
    title_column: ?usize = null,
    row_hovered: bool = false,
    /// The row being built: its index, whether it was clicked, and how
    /// many group levels in it is.
    row_index: usize = 0,
    row_clicked: bool = false,
    row_depth: u8 = 0,
    /// The group whose rows fade in, as it opened, and how far they are;
    /// and the group opened this frame, which `end` keeps.
    fade_group: ?usize = null,
    fade: f32 = 1,
    opened_group: ?usize = null,
    /// With `opts.keys`: the key of a selected row that is gone, kept
    /// until it comes back, and the keys' print (`grid_select.zig`).
    lost: u64 = 0,
    print: u64 = 0,
    /// With `opts.selected_key`: the row of the caller's key.
    key_at: ?usize = null,

    /// Opens the next row in view, or null when the view is full.
    pub fn next(g: *Grid) ?Row {
        cells.endRow(g);
        const i = if (g.list) |*l| l.next() orelse return null else blk: {
            if (g.next_row >= g.rows_end) return null;
            g.next_row += 1;
            break :blk g.next_row - 1;
        };
        const t = kit.tokens(g.c);
        const k = g.opts.scale;
        const cards = g.opts.rows == .cards;
        const item: ?groups_mod.Item = if (g.opts.groups) |gs| gs.at(i) else null;
        const is_heading = if (item) |it| it == .heading else false;
        // Its cells are placed by the layout, in the columns' order.
        var r = ui.div(g.c).wFull().h(lay_mod.rowHeight(g.opts) * k);
        if (cards) {
            r = r.rounded(shape_mod.corner(t.radius)).bg(t.surface).border(t.border);
        } else if (!g.opts.row_lines) r = r.rounded(shape_mod.corner(@max(0, t.radius - 2)));
        if (item) |it| if (g.fade < 1) if (g.fade_group) |f| {
            const gs = g.opts.groups.?;
            if (gs.within(it.group(), f) and !(is_heading and it.group() == f)) g.c.node(r.index).style.opacity = g.fade;
        };
        var it: ui.Interaction = .{ .id = 0, .rect = null, .hovered = false, .pressed = false, .clicked = false, .focused = false };
        // A row that isn't clickable still knows the pointer is over it,
        // for its cells' tooltips, without the hand or a click.
        if (g.opts.clickable) it = r.interaction() else if (g.opts.tooltips) it.hovered = parts.still(g.c, r).hovered;
        if (it.secondary_clicked) {
            // The menu's keys go to the grid, as a click's do.
            if (g.own != 0) g.c.focus = g.own;
            if (!g.isSelected(i)) g.pick(i, .only);
        } else if (it.clicked) {
            const in = g.c.input;
            const adds = if (builtin.os.tag.isDarwin()) in.cmd else in.ctrl;
            g.pick(i, if (in.shift) .extend else if (adds) .toggle else .only);
        }
        if (it.clicked or it.secondary_clicked) g.c.changed = true;
        const drag_started = g.opts.drag_rows and it.pressed and select.pressDrags(g, i);
        const selected = g.isSelected(i);
        // The selection is the accent's color while the grid has the
        // keyboard, and grey while something else does.
        const lit = g.focused or g.own == 0;
        if (selected) {
            const accent = if (lit) t.primary else t.muted;
            if (cards) {
                r = r.bg(t.surface.mix(accent, 0.1)).border(if (lit) accent else accent.alpha(0.6));
            } else r = r.bg(if (lit) t.primary.alpha(0.18) else t.muted.alpha(0.2));
        } else if (g.opts.striped and !cards and i % 2 == 1) r = r.bg(t.surface.alpha(0.35));
        // A selected row stays the selection's color under the pointer.
        if (g.opts.hover and g.opts.clickable) r = r.hover(if (selected) (if (lit) t.primary.alpha(0.26) else t.muted.alpha(0.28)) else if (cards) t.surface_hover else t.surface_hover.alpha(0.6));
        // A row to a screen reader, read as its cells' text; a heading
        // describes itself.
        if (!is_heading) ui.access.describe(g.c, r.index, .{ .role = .row, .selected = selected });
        g.row = r;
        g.row_hovered = it.hovered;
        g.row_index = i;
        // The second click of a double click is a click too: a heading
        // folds or opens on the first only.
        g.row_clicked = it.clicked and !it.double_clicked;
        g.row_depth = if (item) |x| x.depth() else 0;
        g.column = 0;
        g.title_column = null;
        return .{ .index = i, .clicked = it.clicked, .hovered = it.hovered, .selected = selected, .opened = !is_heading and (it.double_clicked or g.opened == i), .secondary_clicked = it.secondary_clicked, .drag_started = drag_started, .grid = g };
    }

    /// Starts dragging `text` out of the grid, with the row being built as
    /// what is seen dragged: in the frame `Row.drag_started` says so.
    pub const dragOut = select.dragOut;

    /// Selects row `i` alone, if rows select, and scrolls it into view:
    /// where `typed` leads. The grid is drawn again to show it.
    pub const jump = select.jump;

    /// Row `i` is selected: among `selection`'s, or `selected` without it.
    pub const isSelected = select.isSelected;
    pub const Pick = select.Pick;
    pub const pick = select.pick;

    /// Opens the row's next cell, ending the one before: what is drawn
    /// until the next `cell` goes in it. A hidden column's cell isn't
    /// drawn, but what goes in it still costs its drawing: `cellAt` skips
    /// it.
    pub const cell = cells.cell;

    /// Opens column `i`'s cell, ending the one before, and returns true;
    /// false when the column is hidden, with nothing to draw, or holds a
    /// heading's title. Columns go in order: `i` is past the cell before.
    pub const cellAt = cells.cellAt;

    /// Draws the row being built as its group's heading (`grid_rows.zig`).
    pub const heading = rows.heading;

    /// Draws the row being built as its group's heading, left open for
    /// the caller's content, which ends it (`grid_rows.zig`).
    pub const headingOpen = rows.headingOpen;

    /// The row being built as its group's heading with nothing drawn in
    /// it, for the caller's own, which ends it (`grid_rows.zig`).
    pub const headingRow = rows.headingRow;

    /// Fits every column in view to its contents; call it before the rows
    /// (`grid_widths.zig`).
    pub const fitAll = widths_mod.fitAll;

    /// Sends every column back to its own width or `flex`
    /// (`grid_widths.zig`).
    pub const resetWidths = widths_mod.resetWidths;

    /// Draws a title over a muted detail in the cell open
    /// (`grid_rows.zig`).
    pub const twoLines = rows.twoLines;

    /// Column `i` is shown this frame.
    pub fn isShown(g: *const Grid, i: usize) bool {
        return lay_mod.shown(g.c, g.columns, g.opts, i, g.lay.grid_w);
    }

    pub fn end(g: *Grid) void {
        cells.endRow(g);
        if (g.list) |*l| l.end();
        if (g.plain) |p| p.end();
        widths_mod.apply(g);
        if (g.opts.scroll_x and g.lay.maxScroll() > 0) lay_mod.sideBar(g.c, g.opts, &g.lay);
        lay_mod.state(g.c, Kept).* = .{ .anchor = g.anchor, .jump_to = g.jump_to, .sx = g.lay.sx, .loading = g.opts.loading != null };
        lay_mod.state(g.c, Press).* = g.press;
        select.keepKeys(g);
        g.chosen = select.chosen(g);
        if (g.opts.groups) |gs| {
            const sel = if (g.opts.selected) |s| s.* else null;
            lay_mod.state(g.c, rows.Follow).* = if (sel) |i| (if (i < gs.count()) .{ .item = gs.at(i), .at = i } else .{}) else .{};
            if (g.opened_group) |o| lay_mod.state(g.c, rows.Opening).* = .{ .group = o, .at = g.c.time };
        }
        // A press in the grid that left nothing with the keyboard (on a
        // row, a title, the scrollbar) gives the keyboard to the grid.
        const c = g.c;
        if (g.own != 0 and c.input.pressed and c.focus == 0) if (c.rects.get(c.node(g.box.index).id)) |r| if (r.contains(c.input.mouse)) {
            c.focus = g.own;
        };
        g.box.end();
        if (g.card) |d| d.end();
    }
};

test {
    _ = @import("grid_tests.zig");
    _ = @import("grid_columns_tests.zig");
    _ = @import("grid_select_tests.zig");
    _ = @import("grid_keys_tests.zig");
    _ = @import("grid_groups.zig");
    _ = @import("grid_more_tests.zig");
    _ = @import("grid_heading_tests.zig");
    _ = @import("grid_reorder_tests.zig");
    _ = @import("grid_follow_tests.zig");
    _ = @import("grid_key_tests.zig");
    _ = @import("grid_first_tests.zig");
}
