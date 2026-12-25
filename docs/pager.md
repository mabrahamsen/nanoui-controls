[nanoui-controls](../README.md) › [Docs](README.md)

# pager

Numbered pages: the first and the last, the ones around the current page, and an ellipsis for the rest. The caller keeps the page, counted from 0.

It is made of the controls' own buttons, with the keyboard, a name for each button that a screen reader says ("Previous page", "Page 5", "Next page"), and `around`.

```zig
var page: usize = 0;

// In the frame:
if (controls.pager(c, &page, pages, .{})) loadPage(page);
```

- Clicking a number goes to its page, and the arrows to the page before or after; past the ends they are disabled.
- Clicking a page or an enabled arrow gives the pager the keyboard even with keyboard-only rings. Once it has the keyboard (a click on it, or Tab), Left and Right move a page, and Home and End go to the first and last; the keys it moves by are its own.
- `previous_text`, `next_text` and `page_text` are what a screen reader calls its buttons, in English by default, and it hears them in a list named by `label` ("Search results").
- When the pages grow fewer than the current page, as after a search, the pager moves it to the last and returns true, so a caller that loads a page on a change loads that one.
- It keeps its width from page to page, so the arrows stay under the pointer: it always shows as many numbers and ellipses (near an end, the pages run on where an ellipsis would be), each as wide as the widest number. Only a change in the number of pages changes its width.
- `around` sets how many pages either side of the current one are numbered, `size` is the buttons' size (`.sm` by default), and `scale` multiplies its lengths, its buttons' and their arrows too, for apps that zoom their layout with `c.setZoom`.
- With a grid's `max_rows`, it shows a page at a time: the grid's rows are the page's.
