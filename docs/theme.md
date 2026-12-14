[nanoui-controls](../README.md) › [Docs](README.md)

# The theme

The controls take their colors from the window's theme (`c.theme`) each frame, named for what they paint: the text and the muted text, the surface and the surface under the pointer, the border, the accent and the words on it, and a color for each status. They follow the app's theme, light or dark, and an app that sets its own colors (`warning`, `info`, `danger_text`) sees them in the controls.

What the controls draw for themselves, they draw in their own look: their buttons (a toast's action, an input box's ✕, the pager's pages), their tooltips, a spinner, a progress bar, the rows sketched while a grid loads, a stat's change and the command palette's keys. Their look is set in one place (`design.zig`) and held by the snapshot tests. Tab reaches a control's buttons and a screen reader hears their words, and a spinner or a sketched row moves in steps on frames it asks for, 10 or 24 a second, rather than one at every refresh of the display.

A color filled with words on it reads: a primary or danger button, a chosen segment, a chosen tab's count, a sidebar's pill count in the selection's tint and the current page take the theme's accent (or danger) where its words read on it at 4.5 to 1, and otherwise a shade of it away from the words, darker under light words, until they do. nanoui's own blue with white words reads at 3.65 to 1, so in its themes those fills are a little deeper; a theme whose pair reads keeps its color. Lines, bars and other accents without words keep the theme's. The figure on a count's plain badge, in a segmented control or a tab strip, takes a shade of the muted text that reads on the badge at 4.5 to 1.

A size and a status are the controls' own types:

```zig
const size: controls.Size = .sm;
controls.pill(c, "LIVE", .{ .status = .success, .size = size });
_ = controls.button(c, "Restart", .{ .size = size });
```

`controls.Size` (`xs` to `lg`) and `controls.Status` (neutral, info, success, warning, danger) are the controls' own, so one value sizes or colors any of them. A size's text and height are on the controls' type scale; a control of the app's own gets its text in points from `controls.custom.textSize(size)` (see [Controls of your own](custom.md)).
