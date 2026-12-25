//! The grid's options: its columns, its sort, how its rows load, and
//! the look of its rows and its titles. Part of `grid.zig`, which
//! re-exports them, not a control of its own.
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");
const groups_mod = @import("grid_groups.zig");
const Surface = @import("surface.zig").Surface;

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
    lines_per_row: u8 = 1,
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
    /// index. With `keys`, the grid finds its row after a sort. Null, without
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
    /// What each row is, one distinct key a row as long as `count`, a
    /// heading's too: an id, a path, a number printed. The row and its
    /// controls keep their identity by key. When `sorted`, reorder the
    /// keys with the data before the first `next`. The grid remembers the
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
    empty_text: ?[]const u8 = null,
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
    row_style: RowStyle = .plain,
    /// The grid in a box of its own, as `panel` draws one: the theme's
    /// surface, border and corners, 4 points of padding, the header and
    /// the rows inside it and the columns laid out in the room within.
    /// Null: no box.
    card: ?Surface = null,
    /// Multiplies the grid's lengths (widths, heights, gaps), for an app
    /// that zooms its layout along with `c.setZoom`, which zooms text. It
    /// takes no `theme.Size`, unlike the pager: the type scale has no
    /// sizes for a grid.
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

/// How rows are drawn: plain, or as cards.
pub const RowStyle = enum { plain, cards };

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
