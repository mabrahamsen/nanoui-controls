[nanoui-controls](../README.md) › [Docs](README.md)

# The app's shape

The controls take their colors from the app's theme, and their shape from this: how round the corners they choose themselves are, how strongly what glows in them glows, and whether a capsule's ends are round or take those corners. An app whose theme has square corners or no glows sets it once, or each frame from its theme:

```zig
controls.setShape(.{ .corner = 0.35, .glow = 1.4, .capsule = .corners });
```

`corner` scales every corner a control chooses itself, a fixed one or one taken from the tokens' `radius` (a segmented group, a tab, the sidebar's selected row, a panel, a toast, a bar's ends, and what the controls draw for themselves: their buttons, the pager's among them, a tag, a key cap, a tooltip and the rows a grid sketches while it loads); `glow` every glow it chooses itself, a pill's dot, a focused `inputBox` and a `gauge`'s ticks. 0 is square, or no glow. A number the app passes (a `Surface`'s `radius` or `glow`, a `glow` option set at the call) draws as given, so an app scales its own presets. `controls.shape()` says what is set.

`capsule` is how a capsule's ends are drawn: `.round`, as they come, or `.corners`, the corners a box of its size takes in the shape, square where `corner` is 0. It is a pill's (`.shape = .capsule`), a filter chip's, a segmented control's or a tab's count, the sidebar's count pill, a tag drawn as a pill (a stat's change) and a progress bar's track and fill. What is round by what it is stays round: a dot, a swatch, a switch's knob, a chip's ✕.

## A flat theme

A shadow under a box is not a glow: the controls draw theirs (a button's, a tooltip's, a toast's, the command palette's) in the window theme's shadow color, at an opacity of their own. A theme that draws nothing floating makes that color clear, and the controls lie flat, with nanoui's own shadows:

```zig
c.theme.shadow = c.theme.shadow.alpha(0);
```

A fainter alpha makes the shadows fainter. nanoui gives the window's theme once a frame, but builds the view again in the same frame when a build changed what it shows (a click), so a change made from `c.theme` itself, as a fainter alpha or a mixed color is, starts each build from the theme as the frame gave it, or it is made again on top of itself for that frame: the gallery's [`look.zig`](../examples/gallery/look.zig) keeps it (`Given`). A value set outright, as the clear color here, needs nothing. A toast keeps its border in its status's color, and the command palette its border and the dimmed window behind it, so they still read as over the page.

## One for every window

The shape is the app's, one for every window, where the colors are each window's (`c.theme`). An app whose windows have different themes sets it with each window's theme, as it draws that window, as at the start of a frame.

A control of the app's own takes the shape as these do, through `controls.custom` (`corner`, `glow`, `capsule`): see [Controls of your own](custom.md).
