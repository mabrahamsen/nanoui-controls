[nanoui-controls](../README.md) › [Docs](README.md)

# The app's shape

The controls take their colors from the app's theme, and their shape from this: how round the corners they choose themselves are, and how strongly what glows in them glows. An app whose theme has square corners or no glows sets it once, or each frame from its theme:

```zig
controls.setShape(.{ .corner = 0.35, .glow = 1.4 });
```

`corner` scales every corner a control chooses itself, a fixed one or one taken from the tokens' `radius` (a segmented group, a tab, the sidebar's selected row, a panel, a toast, a bar's ends, and what the controls draw for themselves: their buttons, the pager's among them, a tag, a key cap, a tooltip and the rows a grid sketches while it loads); `glow` every glow it chooses itself, a pill's dot, a focused `inputBox` and a `gauge`'s ticks. 0 is square, or no glow. A number the app passes (a `Surface`'s `radius` or `glow`, a `glow` option set at the call) draws as given, so an app scales its own presets. Shapes that are round by what they are (a dot, a capsule pill, a count's badge) stay round, and a toast's shadow is not a glow. `controls.shape()` says what is set.
