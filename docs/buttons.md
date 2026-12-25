[nanoui-controls](../README.md) › [Docs](README.md)

# Buttons, hints and loading

The controls' own buttons, the hint they show under the pointer and at the keyboard, and what they show while something is awaited, for an action in an open control (a Retry in a callout, an Export in a panel's head) or beside the controls. They are drawn in the controls' look, so an app's action looks as the close button beside it does.

```zig
var notice = controls.calloutOpen(c, "Couldn't refresh.", .{ .status = .danger, .closable = true });
const retry = controls.button(c, "Retry", .{ .disabled = refreshing });
controls.hint(c, retry, if (refreshing) "Refreshing already" else "", .{});
if (refreshing) controls.spinner(c, .{ .label = "Refreshing" });
const dismissed = notice.end();
if (dismissed) hideError();
if (retry.clicked) refresh();
```

## button

- `button(c, title, opts)` returns the button's interaction: `clicked` by a click, or by Enter or Space while it has the keyboard. Tab reaches it, its ring shows as `setFocusRingShows` says, and a screen reader hears its name: its `label`, else its title, else its `tooltip`. A `tooltip` that isn't its name is heard once, as its hint.
- `iconButton(c, icon, opts)` shows only an SF Symbol, square. It needs a `label` or a `tooltip`, which names it; without either it panics, as a screen reader would hear the symbol's name, and so does `button` with no title.
- `variant`: `.default` (the surface, edged), `.primary` (the accent), `.ghost` (clear until the pointer is on it) or `.danger` (the theme's danger, for an action that destroys, its verb in the title; confirming it is the app's). Left out, a button with words is `.default` and one with only an icon `.ghost`; given, either is drawn as given. `size`, `icon` before the title, `tooltip` under the pointer and at the keyboard, and `scale` for an app that zooms.
- `disabled` dims it, and it takes no activation of any kind (a click, a double, right, middle or secondary click, a key, a screen reader's press); Tab passes it by, and it is still hovered, for its tooltip or a `hint`. A button disabled at any point from press to release needs a fresh click once enabled.
- `tab_stop = false` leaves it out of Tab, for a control that moves through its buttons itself; a click still clicks it. `keep_keyboard` leaves the keyboard where it was after a click, whatever `setFocusRingShows` says, so a field beside it keeps typing; Tab still reaches it, and Space or Enter presses it there. `selected` says to a screen reader that it is the one chosen, and `fill` makes it as wide as the box it is in.
- Hover and a press move a filled button away from its words, darker under light words, so they read at least as well; a press gives a little and it springs back, held still under Reduce Motion.

## hint

- `hint(c, interaction, text, opts)` explains what a box is or why it can't be used now: `text` shows beside it once the pointer rests on it, or the keyboard is on it with its ring showing (`delay`, 0.5 s), wraps at 280 points and keeps to the window, and goes on a press. A screen reader hears it in the box's hint before either comes.
- A button's own `tooltip` and `hint` mean the same: shown under the pointer and at the keyboard, heard as the hint, gone on any press of the box, whether or not the press acts (a disabled button's), and heard just once. A hint matching the box's name or a whole comma-separated part of its hint still shows. A shorter phrase inside a longer one counts as a separate hint.
- Escape hides a visible tooltip until the pointer moves and rests again, or the keyboard comes back. The dialog around the control still receives Escape.
- Call it after the call that made and described the box, such as `button`'s: it adds no box that takes the pointer or Tab. A row of the app's own made with `controls.custom.button` is described with `ui.access.describe` first, as a button with its name; without that the hint shows, and a screen reader doesn't hear it. Empty text shows nothing, so a hint can be given only while it applies.
- `placement`: `.top` (the default), or `.right` for a box in a narrow column.

## spinner, progress and placeholder

- `spinner(c, opts)`: eight dots in a ring, the bright one running round. `size` (16), `color` (the theme's muted text), and `label`, which a screen reader hears as a progress indicator ("Refreshing"); empty leaves it out, for a spinner beside words that say so.
- `progress(c, value, opts)`: a bar `value` (0 to 1) full in the theme's accent, easing there; null, a part of it running back and forth, as how far along isn't known. `height`, `width`, `color` (the theme's accent by default), and `label`, heard as a progress indicator with how far along it is ("Downloading, 40%"). A click over the bar goes to the control around it, even while the bar moves.
- `placeholder(c, opts)`: a box where content will be, breathing between full and 45% every 1.6 s. `width`, `height` and `radius`, which follows the app's shape.
- Each moves in steps, asking for the frame its next step is drawn in: a spinner 10 frames a second, a bar not yet known 30, a placeholder 24, rather than one at every refresh of the display. Under Reduce Motion nothing moves and they ask for no frames: the spinner's bright dot stays at the top, and the bar stands lit in its middle.
- Show one only while a request is out, not when nothing was asked or when the request failed: while it is on, the window draws its steps, so one left on keeps an idle window drawing.
