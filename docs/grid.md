[nanoui-controls](../README.md) › [Docs](README.md)

# grid

Rows of cells under a header of column titles, each column lined up from row to row.

```zig
const controls = @import("nanoui_controls");

const columns = [_]controls.GridColumn{
    .{ .title = "Name", .sortable = true },
    .{ .title = "Size", .width = 80, .alignment = .end, .sortable = true, .descending_first = true },
};

// Kept by the caller, across frames.
var sort: controls.GridSort = .{};
var selected: ?usize = null;

// In the frame:
var g = controls.grid(c, &columns, .{ .count = files.len, .sort = &sort, .selected = &selected });
if (g.sorted) sortFiles(files, sort);
while (g.next()) |row| {
    if (row.opened) openFile(files[row.index]);
    g.cell();
    ui.text(c, files[row.index].name, .{});
    g.cell();
    ui.text(c, files[row.index].size, .{});
}
g.end();
```

- **Columns** are fixed-width (`width`) or share the room the fixed ones leave (`width = null`), by their `flex` and never narrower than their `min_width`. Their contents and titles sit at the `start`, in the `center`, or at the `end`, where numbers line up.
- **Resizing:** with `widths`, an array the caller keeps (one width a column, starting at 0), dragging the edge after a title resizes its column, from the width it has on screen, and a double click fits it to its widest title or cell in view; a column resized or fitted keeps its width in `widths` from then on, and one that isn't stays 0. A 0 is the column's own: its `width`, or sharing the room by `flex`. As an edge is dragged, the flexible columns before it keep their widths, so it follows the pointer; without `scroll_x`, it stops where the other columns would go under their `min_width`. When no column is left sharing the room, the last takes what is left, so the rows span the grid. A double click on the header past the last title, or `g.fitAll()` before the rows, fits every column in view; `g.resetWidths()` writes the 0s back. A hidden column keeps its width for when it shows again. Keep `widths` across launches to keep the user's columns.
- **Reordering:** with `order`, an array the caller keeps (the column numbers in the order they show), dragging a title moves its column. Cells keep their column numbers, so the code that builds them doesn't change.
- **Scrolling sideways:** with `scroll_x`, columns that don't fit keep their widths and scroll sideways, with the wheel's or trackpad's sideways scroll or the bar under the rows; `freeze_first` keeps the first column in place, as a spreadsheet's names are.
- **Tooltips:** a cell whose text is cut off shows all of it when the pointer rests on it (`tooltips`, on by default).
- **Sorting:** clicking a `sortable` column's title sorts by it, and clicking again reverses it. `g.sorted` says the sort changed this frame, so the caller sorts its rows before building them.
- **Selection:** with `selected`, a click selects a row and it is drawn highlighted. The grid takes the keyboard as a text field does: a click in it or Tab gives it the keyboard (`g.focused`), and `c.focusNext(false)` just before `grid` gives it the keyboard at the start. While it has the keyboard, Up and Down move the selection a row, Page Up and Page Down a view, and Home and End to the ends, scrolling it into view. Enter or a double click opens it (`row.opened`). The selection is grey while something else has the keyboard, so two grids in a window, or a grid under a search field, take the keys in turn. The selection is a row index; for rows that change under it, give `keys` (below).
- **Several rows:** with `selection` too, one flag a row kept by the caller, Cmd-click (Ctrl-click on Windows and Linux) adds or takes away a row, Shift-click and Shift with the keys select a run of rows, and Cmd+A (Ctrl+A) selects them all.
- **Selection by key:** with `keys`, one string a row as long as `count`, headings' too (an id, a path, a number printed), the selection stays on its rows when they change under it: re-sorted, filtered, refreshed. The grid remembers the selected row's key and writes the index it is at now into `selected`. A key no row has leaves nothing selected and is kept, so its row is selected again when it comes back, as when a filter is cleared; a group folded over it selects its heading. `selection` follows its rows' keys too, and drops rows that are gone. Setting `selected` replaces the key the grid follows. With `selection`, the grid reads every key each frame to see whether the rows changed; without it, only the selected row's, or every key while its row is gone.
- **A selection the app keeps as a key:** `selected_key`, in place of `selected` and with `keys`, points at the app's own `?[]const u8`, for a selection kept as an id and set from anywhere: a link, a search, a notification, Escape, an inspector's close button. Each frame the grid finds the row whose key it is, and keeps nothing of it, so it holds across pages that come and go and grids drawn in the same place. Clicks, the keys, typing, `jump` and folding move the selection as they move `selected`, and after `end`, `g.chosen` is the key of the row the grid selected, null when it didn't move; it points into `keys`, so the app copies it. A key no row has selects nothing until its row comes back; a heading's key selects the heading, and a group folded over the selected row chooses its heading's key. Another key than the grid last chose scrolls its row into view; rows that re-sort under the same key keep the scroll. With `selection`, Shift selects from the key's row. `selected_key` without `keys`, or with `selected`, panics.

```zig
var g = controls.grid(c, &columns, .{ .count = files.len, .keys = ids, .selected_key = &app.selected_id });
// ...rows...
g.end();
if (g.chosen) |id| app.select(id); // copies it
```
- **Typing to jump:** typing while the grid has the keyboard gives `g.typed`, the text so far (a pause of a second starts it afresh), for this frame only: copy it to keep it. The caller finds the first row it begins, as only it knows what the rows hold, and `g.jump(i)` selects that row and scrolls to it.
- **Dragging rows out:** with `drag_rows`, a row held and moved a few points reports `row.drag_started`, and `g.dragOut(text)` drags that text out of the window, for the rows selected (the row is selected first, unless it is already). nanoui drags text out on macOS so far.
- **Context menus:** `row.secondary_clicked` is a right-click (or Control-click on the Mac) on a row, for the app's menu. It selects the row, unless the row is already selected, so the menu acts on the selection.
- **Screen readers** hear the rows as rows, read as their cells' text, with the selected ones marked, and the column titles as headers, the sortable ones saying which way the rows are sorted and what a click does, in the caller's words if wanted (`ascending_text`, `descending_text`, `sort_hint_text`).
- **Long lists** cost what a screenful does: only the rows in view are built. The grid fills the room left in its parent, which needs a bounded height, and can be shorter than its rows, which then scroll. In a row beside another pane, put it in a column that shares the row and is as tall as it (`.w(0).grow().hFull()`).
- **Loading as it scrolls:** `g.first` and `g.last` are the rows in view, so a caller whose rows come from a server fetches those pages, and the ones around them, and draws placeholders until they arrive. `scroll_to` brings a row into view.
- **Empty:** `empty` is text shown under the titles when there are no rows, once they have loaded.
- **Loading:** `loading` (`GridLoading`: a `label`, and `done` of `total` pages or sources) tells loading apart from empty. With no rows yet, the grid shows a spinner, the label and a progress bar over rows sketched in its columns, which pulse gently (still with reduced motion); with rows in, a thin progress line under the titles that doesn't move them. While `total` is 0 the bars sweep, as how far along isn't known. A screen reader hears the label as loading starts.
- **Groups that fold:** with `groups`, a `GridGroups` made each frame from the groups' sizes (`GridGroup`, with a `depth` for a group in a group) and their open flags, kept by the caller, rows sit under headings. `groups.at(i)` says whether row `i` in view is a heading or which group's row it is, and `count` is `groups.count()`. Draw a heading's row with `g.heading(.{ .title, .detail })`: a chevron, the title and a muted detail across the columns, or with `cells` the title in the first column's cell and the caller's `cellAt` in the others, for a group's totals; with `cells_after = n` the title runs across the columns up to where column `n` starts, and the caller's `cellAt` fills that column and those after it, for a title too long for the first column with a total under its column (end the heading before them). `chevron = .well` draws the heading's chevron in a round well. Rows step in a level in the first column. A click on a heading folds or opens it, and its rows fade in as it opens; Left on an open heading folds it, and on a row goes to its heading; Right opens a folded heading, and on an open one goes to its first row; Enter or Space folds or opens one. The selection stays on its row as groups above it fold, and goes to the nearest heading over it when it is folded away; `selection`, one flag a row in view, doesn't go with `groups`, and the grid says so. A grid of many grouped rows costs what its groups do. `singles = false` shows a group of one row without its heading. `g.headingOpen(opts)` draws the heading and leaves it open after its detail for the caller's content, such as tags counting what is in the group, then ended by the caller; a click on the content folds the group, unless the content takes the click, as a button does. A screen reader hears a heading with its detail, or its `label` where the content says more, and whether it is open (`expanded_text`, `collapsed_text`). For a heading drawn the app's way, `g.headingRow(opts)` makes the row a heading with nothing in it, placed as `heading` places its own, and returns its `box`, whether the group is `open` (after this frame's click) and its `depth`; the caller draws its chevron, title and anything else, a second line too with `lines = 2`, and ends `box`. The grid still folds it on a click and with the keys, selects it, and says `opts`' title and detail, or `label`, to a screen reader. `indent_step` (18) is how far each level steps in, and `fade_in = false` shows a group's rows at once as it opens.
- **Two lines:** `lines = 2` makes rows tall enough for two lines of text, and `g.twoLines(title, detail, .{})` draws a title over a muted detail in a cell, each cut short with an ellipsis and whole in the cell's tooltip. `GridTwoLines` sets the title's `size`, `weight` and `mono`, the detail's `detail_size` (a point and a half under the title's by default), `detail_color` and `mono_detail`, and the `gap` between them.
- **Cards:** `rows = .cards` draws each row as a card, in the theme's surface with a border and its corners and room between them, the selected one tinted in the accent. `header = false` leaves out the column titles. `card`, a `Surface`, puts the whole grid in a box as `panel` draws one, the header and the rows inside its padding and the columns laid out in the room within. `row.status(.danger)` tints a row's edge in a status's color: a card's border, or a bar at a plain row's leading edge.
- **Back and Escape:** while the grid has the keyboard, Backspace or Cmd+Up (Alt+Up on Windows and Linux) sets `g.back`, for a browser to go to the parent folder, and Escape sets `g.escaped`, for an app that clears a search or closes a pane.
- **A set number of rows:** `max_rows = 5` shows at most five, without scrolling, and takes only their height.
- **Tables to read:** `clickable = false` makes rows that take no clicks, don't light up and show no pointing hand, for a summary or comparison; a screen reader still hears them as rows, and a cut-off cell still shows its tooltip.
- **A list to a screen reader:** the grid is heard as a list, named by `label` ("Pull requests"), its column titles and rows in it.
- **Hiding columns:** a column with `min_window_width` hides in narrower windows, one with `min_grid_width` while the grid itself is narrower, as when a pane beside it narrows it, and `hidden` hides columns on the caller's say. Build cells with `g.cellAt(i)`, which returns false for a hidden column, so columns keep their numbers.
- **Lines:** `row_lines` draws a line between rows, which then meet it square, and `column_lines` one down the middle of each gap between columns, through the titles. With `freeze_first`, the frozen column has a line at its edge while the others are scrolled.
- **Look:** `striped`, `hover`, `padding`, `header_line`, `row_height` and the gaps, `title_style` (`GridTitleStyle`) for the column titles, and `scale` for apps that zoom their layout with `c.setZoom`. The grid takes `scale` rather than the kit's `size`, as the pager does, because the kit has no sizes for a grid: `scale` multiplies all its lengths. Colors come from the theme unless set.

See the doc comments in [`src/grid.zig`](../src/grid.zig), or build the API docs.
