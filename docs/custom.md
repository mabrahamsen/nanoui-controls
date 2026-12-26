[nanoui-controls](../README.md) › [Docs](README.md)

# Controls of your own

A control an app builds itself, beside these, can act and look as they do with the parts they are built with, in `controls.custom`:

```zig
var box = controls.custom.surface(c, opts.card, .{ .fill = t.surface, .px = 10, .py = 8 });
defer box.end();
const it = controls.custom.button(c, box.index, .{ .disabled = opts.disabled });
if (controls.custom.showRing(c, it.focused)) box = box.border(controls.custom.ring(c)).borderW(controls.custom.ringWidth(c));
if (opts.disabled) box = box.opacity(controls.custom.dimmed);
```

- `button` makes a box a button that Tab reaches and Enter or Space clicks; with `setFocusRingShows(.keyboard)`, a click on it leaves the keyboard where it was. Its options keep two things apart: `disabled` takes no activation of any kind (a click, a double, right, middle or secondary click, a key, a screen reader's press), stays hovered for a hint, and Tab passes it by (describe it with `.enabled = false`); `tab_stop = false` leaves it out of Tab and still takes a click. `showRing`, `ring`, `ringIn` and `ringWidth` draw the ring when and as the controls draw theirs, and `dimmed` is how they dim what is disabled. Disabling the box cancels a press already underway and any press begun while disabled.
- `take` and `takeIf` give a control a stop for Tab without its box taking the clicks meant for what is in it (rows, a scrollbar); a click passes the keyboard on with `focusOn(c, own.id)`, which is nanoui's `c.focusId`: it spends the key or typing that led to it, so the box doesn't take it too. `keysOf` takes the arrows, Home, End, the page keys, Enter, Escape or Backspace before the app's shortcuts see them, while the control has the keyboard.
- `lastSize` is a box's size as the last frame laid it out, drawing another frame when it changes, for what is drawn to fit it; `cutOff` says whether the text just drawn was cut short, for a tooltip with the whole of it.
- `announce(c, text)` says a message to a screen reader after the frame, joined with what the controls say in it (see [the keyboard and screen readers](keyboard.md)). Call it once, when the message comes; false says it didn't fit, to be said in the next frame.
- `surface` draws a box in the caller's `Surface` over the control's own look (`SurfaceOwn`), as the boxed controls take their `card`; `scaled` applies `scale` to a length in points.
- `tokens(c)` are the window theme's colors as the controls name and use them (`Tokens`: `surface`, `primary`, `muted`, `radius` and the rest), and `textSize(size)` is a `Size`'s text in points on the controls' type scale, and `controlHeight(size)` the height of a control at it, so a control's own text sits beside theirs and it stands as tall. `corner`, `glow` and `capsule` put a corner, a glow or a capsule's ends the control chooses itself in the app's shape, as theirs are (`corner(t.radius) * scale`; see [The app's shape](shape.md)). The rest of their design (how they move, how high they stand) stays theirs.

## Working with nanoui

The library uses a [private subset of nanoui's UI calls](../src/ui.zig) and keeps text editing, animation and the grid's virtual rows separate. A control you write in your app can use `nanoui.ui` directly. The boxes, text buffers and interactions it shares with these controls are the app's own nanoui types.
