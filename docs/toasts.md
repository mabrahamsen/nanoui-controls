[nanoui-controls](../README.md) › [Docs](README.md)

# toasts

Short messages that come and go in a corner of the window, over everything else. The app keeps them (`Toasts`, in fixed buffers: showing one never allocates) and draws them once a frame, last.

```zig
_ = s.toasts.show("Moved to the Trash.", .{ .action = "Undo", .tag = undo, .payload = file_id });
// ...
if (controls.toasts(c, &s.toasts, .{})) |hit| if (hit.tag == undo) restore(hit.payload);
```

- `show(message, ToastShow)` adds one and returns its id: `status` (an icon and an edge in its color), `title`, `action` (a button's words), `seconds` (4; 0 stays until closed), `time_bar` (a thin bar along its foot in its status's color, emptying as its time runs, standing still while it is stopped, and a second at a time with reduced motion), and the caller's `tag` and `payload`. The same toast shown again starts its time again instead of showing twice. At most 6 are kept: a seventh pushes out one that is leaving, else the oldest whose time runs out, else the oldest, so a failure that stays isn't lost to a few that pass. Their texts are copied in and cut short past fixed lengths.
- `close(id)` slides one out, `dismiss(id)` removes it at once, and `items()` lists them.
- `toasts(c, &list, opts)` returns the toast whose action was clicked (`id`, `tag`, `payload`), which then closes. Clicks, the wheel and scrollbars over a toast stop at it, never reaching what is beneath. A toast's time doesn't run while the pointer rests on it, nor while its action or close button has the keyboard; they slide in and out, at once with reduced motion.
- The stack keeps within the window's height: the oldest show first. Even the first toast must fit. A close fit is measured out of sight. Until it fits between the margins it waits without taking Tab, starting its timer or announcing itself. It shows as soon as there is room, whatever makes it: a wider window or smaller text that leaves it, or one before it, on fewer lines, or less kept clear.
- A screen reader hears each toast once as it comes ("title. text"), after what else the controls say in that frame, cut at a character's edge if it runs past nanoui's 256 bytes. Tab reaches its action and its close button (`close_text`), and a click on either leaves the keyboard where it was, as the toast goes. Pressed from the keys, the keyboard goes to the next toast's button, or the one before it, and with none left, back to where it was before Tab reached the toasts.
- `corner` (top or bottom, left, center or right), `width` (narrowed to fit the window), `margin`, `insets`, `size` or `text_size`, `layer` (over popovers, under tooltips) and `scale`, which a toast's action and ✕ follow too.

## Over a footer

A toast in a bottom corner lies over what the window keeps there. One that stays until it is closed would keep a footer's buttons covered, so give the toasts the footer's height as `insets`, room kept clear at each edge of the window, past which `margin` starts:

```zig
if (controls.toasts(c, &s.toasts, .{ .insets = .{ .bottom = footer_height } })) |hit| s.act(hit);
```

They are in points as the frame lays them out, so a height measured from the footer's own box goes in as it is, and follows the footer as its buttons wrap; `scale` doesn't multiply them. The stack keeps within what is left, and a toast that doesn't fit there waits.

## With Undo in the Edit menu

A toast's Undo goes when the toast does. The Edit menu's can stay: say each frame what it would undo with nanoui's `c.offerUndo`, and take ⌘Z (Ctrl+Z off the Mac), which choosing it sends the view. The item then reads "Undo Delete File", and `null` disables it:

```zig
if (controls.toasts(c, &s.toasts, .{})) |hit| if (hit.tag == undo) s.restore();
c.offerUndo(.{ .undo = if (s.canRestore()) "Delete File" else null });
if (s.canRestore() and c.shortcut(ui.undoShortcut(.undo))) s.restore();
```

`restore` also closes the toast, with `close(id)`, so it doesn't offer what is already undone. While a text field has the keyboard, the menu and the key are its own typing's. The items are the Mac's menu bar's; elsewhere the key does the same.
