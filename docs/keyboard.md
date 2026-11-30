[nanoui-controls](../README.md) › [Docs](README.md)

# The keyboard's ring

A control that has the keyboard draws a ring, in the app's `c.focus_ring` if it sets one, else in the accent. By default the ring shows whenever a control has the keyboard, as nanoui rings a focusable box. An app can show it only while the keyboard is in use, as on a Mac, by calling this once, where it sets `focus_ring`:

```zig
controls.setFocusRingShows(.keyboard);
```

Then a key shows the ring and the pointer hides it, as nanoui's `c.keyboard_modality` says, and the ring nanoui draws round the controls' own boxes comes off with it. A click on a control that is a button (the stat button, a bar list's row, the form's link rows and folding headings) acts and leaves the keyboard where it was, such as in a text field being typed in; Tab still reaches it. A control with keys of its own (the grid, the sidebar, the swatches, the pager, the charts, the splitter) still takes the keyboard on a click, so its keys work at once, and rings once a key is used.
