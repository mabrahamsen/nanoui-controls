[nanoui-controls](../README.md) › [Docs](README.md)

# sidebar

Rows to pick what a window shows: a mail app's mailboxes, a settings window's panes. Each row has an optional icon, a label and an optional count, under headings, in groups that fold, and, if wanted, in branches: rows with rows under them, to any depth. One row is selected by a key the caller keeps, never by position, so the selection stays on its row as rows come and go.

```zig
var sb = controls.sidebar(c, "nav", selected, .{});
sb.heading("Mailboxes");
sb.item("inbox", "Inbox", .{ .icon = "doc.text", .count = unread });
sb.item("sent", "Sent", .{ .icon = "arrow.up" });
if (sb.group("folders", "Folders", &folders_open)) |g| {
    for (folders) |f| sb.item(f.id, f.name, .{ .icon = "folder" });
    g.end();
}
if (sb.branch("archive", "Archive", .{ .icon = "folder" }, &archive_open)) |g| {
    for (years) |y| sb.item(y.id, y.name, .{});
    g.end();
}
if (sb.end()) |key| selected = key;
```

- `end` returns the key chosen this frame, by a click or the keys. Keep it: it must outlive the frame, as the rows' keys usually do.
- **Keys of the app's type:** `sidebarOf(c, Key, id, selected, opts)` keys rows by `Key` instead of strings: an enum of the app's screens, or a tagged union for a page under a screen, so a key that doesn't exist is a compile error rather than a row that can't be chosen. `item` and `branch` take a `Key`, and `end` and `secondary_clicked` give one back; groups keep their string keys, as nothing selects them. Rows, groups and the sidebar's own boxes are keyed apart, so a group and a row may share a key, and no key collides with the sidebar's own. A key is compared and hashed as it is, so it holds no pointers. `sidebar` is `sidebarOf(c, []const u8, ...)`.

  ```zig
  const Screen = union(enum) { overview, tool: Tool, page: struct { tool: Tool, page: Page } };
  var sb = controls.sidebarOf(c, Screen, "nav", screen, .{});
  sb.item(.overview, "Overview", .{ .icon = "square.grid.2x2" });
  sb.item(.{ .tool = .git }, "Git", .{});
  if (sb.end()) |s| screen = s;
  ```
- It takes the room left in its parent, and scrolls when its rows need more, keeping the keys' row in view.
- **Branches:** `branch` is a row with rows under it, as `group` is a heading with rows under it: draw them, then `end` the group it returns. It has an `item`'s options, can be chosen and selected, and has a chevron at its end; its rows are indented a step, so their icons sit under its label, and can be branches, headings or groups in turn. The caller keeps whether it is open. A click on the chevron folds or opens it without choosing it; a click elsewhere on it chooses it and opens it if folded. Folded with the selected row in it, it shows in the selection's tint, so the selection can be found. A disabled branch can't be chosen, but still folds.
- **Fixed trees:** with `null` for `open`, a branch is fixed: its rows always show, it has no chevron, and it doesn't fold, so there is nothing for the caller to keep. A tree of only fixed branches is a fixed tree, such as a docs site's contents; fixed and folding branches can also be mixed. Right and Left still move into and out of a fixed branch.
- **Motion:** the selection slides from row to row, a row eases into a wash under the pointer, and a group opens to its rows' height and closes back. Reduced motion moves at once.
- **Keyboard,** as the grid's: a click or Tab gives it the keyboard, and `c.focusNext` before it does at the start. Up and Down move between rows, branches and group headings, past folded rows; Home and End go to the ends. Left folds an open group or branch, or goes to the group or branch a row is in; Right opens a folded one, or goes from an open branch to its first row. The keys choose a row as they reach it, or with `choose_on_enter` only on Enter or Space, for an app where showing another view is slow. Space chooses or folds where Enter does, wherever it comes: as a key on the Mac, as a character on Windows and Linux. With nothing selected, Enter or Space chooses the first indicated row or folds or opens the first group heading. Typing a row's first letters moves to it, and a letter typed again to the next that begins with it, whatever its case ("å" finds "Ålesund"), and whatever its marks when none begins with it as typed; while a name is being typed, a Space goes on with it ("New Y" finds "New York"). The keys it acts on are its own, so an app's Enter doesn't fire too. A sidebar with no rows doesn't take Tab. Its `id` keys it, so it keeps the keyboard, the row at its keys and what was typed as boxes before it come and go, such as a notice over it.
- **Screen readers** hear the sidebar as a list, named by `label` ("Sources"), and in it each row as an option with its count as its value and its place among the rows, the selected one selected, and a row in a branch at its level; headings as headings, and a heading with no title, a gap between rows, not at all; group headings with whether they are open (`expanded_text`, `collapsed_text`), and branches as rows whose value is their count and whether they are open. As Tab gives it the keyboard and as the keys move, the row or group heading at the keys is where a screen reader finds the keyboard, so it hears it.
- `size` sets the rows' height and text on the type scale; `color` tints the selection, `background` goes behind the rows, and `scale` is for apps that zoom their layout with `c.setZoom`: it multiplies the rows' lengths and their icons and chevrons, which nanoui draws at the size they are given while it zooms text.
- A selected key that matches no row, or a row in a folded group, shows nothing selected until it shows; in a folded branch, the branch shows it.
- **Icons only:** with `icons_only`, rows show just their icons, centered, for a sidebar narrowed to a strip; labels show in tooltips, under the pointer and at the keys, and are still what a screen reader says. Headings become lines, a group's heading a chevron that folds it, as tall as a row and at least 24 points, and counts dots; a branch's rows aren't indented, and only the keys fold it. With a `splitter`, an app can switch to it when the sidebar is dragged narrow. One id serves both shapes: as it changes, the selection shows on its row at once, rather than sliding across from where the row was. A header over it narrows with it (`header`'s `narrow`).
- **Rows** can be `disabled`: dimmed, not chosen by a click, passed by the keys, and said as disabled. Enabling a row during a press leaves the selection unchanged on release. A label cut short shows whole in a tooltip. A count can be a filled pill in the selection's tint (`count_style = .pill`), for what waits to be seen, shaded as a chosen tab's count is until its figure reads at 4.5:1; in a `count_color` of the caller's, its figure is in whichever of the theme's accent text and its text reads better on it, at 4.5:1 where either does. A plain count on the selected row, and its dot with `icons_only`, take a shade of the muted text that reads at 4.5:1 on the selection's tint; a `count_color` is used as given. A row whose count isn't known yet is `loading`: a spinner where the count goes, so the label doesn't move when it comes and the count never reads as 0, at the icon's corner with `icons_only`; a screen reader hears `loading_text`. It means an answer on its way: set it only while a request is out, not when nothing was asked or when the request failed (show the failure instead). While it is on, the spinner asks for 10 frames a second (none under Reduce Motion), so one left on keeps an idle window drawing. A row's icon can say how its place stands in an `icon_color` of its own, selected or not and with `icons_only`, used as given; `value_text` says it in words ("failing"), to a screen reader after the label and in the narrowed row's tooltip.
- **Menus:** a right-click (Control-click on the Mac) on a row sets `secondary_clicked` to its key, for the app to open a menu; it doesn't choose the row.
