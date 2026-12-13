[nanoui-controls](../README.md) › [Docs](README.md)

# notice

What a pane shows in place of its content when it is empty, stopped or waiting: a large icon, a title and a description, centered in a panel. The kit's `empty` with a status, a spinner, and room for a button.

```zig
controls.notice(c, .{ .icon = "tray", .title = "No snapshots yet", .description = "They show here once the first backup runs." });

const n = controls.noticeOpen(c, .{ .icon = "network", .title = "Server stopped", .status = .warning });
if (kit.button(c, "Start", .{ .variant = .primary }).clicked) start();
n.end();
```

- `status` colors the icon and title; `color` and `icon_color` go over it. `loading` puts a spinner where the icon goes, without moving the title. It means an answer on its way: set it only while a request is out, not when nothing was asked or when the request failed (show the failure instead). While it is on, the spinner asks for 10 frames a second (none under Reduce Motion), so one left on keeps an idle window drawing.
- A short description sits on one line; a long one wraps into lines of about one length, centered. A long title wraps within the notice's width, centered too.
- A screen reader hears the title as a heading, then the description; `announce` says them once when it appears or changes, joined with what else the controls say in that frame.
- `noticeOpen` leaves room for the caller's button under the description. The kit's buttons aren't reached by Tab in nanoui yet, so a kit button there is for the pointer.
- `card` goes over the panel's look, with 32 points of room above and below by default; `mono`, `size` or `text_size`, `icon_size` and `scale`.
