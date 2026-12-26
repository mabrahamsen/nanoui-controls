# Changelog

The version is in `build.zig.zon`. While it is 0.x, a minor release may change the API and a patch release won't, as nanoui's own releases go.

## 0.24.0

Built on nanoui 0.16.2, which an app using these controls must pin too.

### Performance

- An empty command palette query groups only as many rows as it lists and counts the rest. Items alike without an `id` keep their own place without searching the other rows again for each one.

### Changed

- The controls share field setup and animations. The grid calculates paging, scrolling and the visible range together. Apps keep using the same types.
- A grid takes the characters it reports in `typed`. Enter brings a selection scrolled out of view back to open it, and the loading line leaves the list at its scroll position.
- A `barList`'s label or detail cut short shows whole in a tooltip over its row, as a stat's does.
- A sidebar with nothing selected and a card choice whose card is gone act on the first available entry at the keys. A pager takes the keyboard on a click even with keyboard-only rings.

### Accessibility

- Form errors and required marks, details and groups on a highlighted command, and a bar list's badge labels take a shade that reads on their fills. An explicit `badge_color` stays as given.

### Fixed

- Even the first toast waits for room between the margins and insets. Scrolling sideways over a toast leaves a grid under it in place.
- A button, switch, option or row disabled at any point in a press needs a fresh click once enabled. Releasing the pointer could activate it even when the press began while it was disabled.
- A click over a moving progress bar reaches the control around it, as it did with a known value or under Reduce Motion.
- The point a screen reader chose on an interactive chart without `chosen`, and its tooltip, go once the keyboard, a click or the reader's next step goes to something else. They stayed until the pointer moved over the chart.
- A keyed grid keeps its cells' controls on their rows through a refresh, cancels presses on rows that move or disappear and follows the selection when the caller sorts the rows and keys in place.
- Tab skips buttons in hidden grid cells. A secondary click on a control in a cell that Tab reaches no longer opens the row's menu too.
- Folding headings with the same title in one form take the keyboard and fold apart. Tab passed the second, and Enter there folded the first.
- Bars with an automatic scale rise to their peak even when adding one to `min` rounds back to it, as for large byte counts.
- Interactive lines and trends skip gaps when stepped through or pointed at. A chart marked with the keyboard or a screen reader leaves the tooltip to what the pointer rests on.
- Showing or hiding a form row's hint or error keeps the keyboard on the same control in the rows below it.
- A form row's label and error go with the field in a `chipInput`, even with chips before it. The first × took the error, and the field could lose the keyboard as chips came and went.
- An `inputBox` reports `field.caret` at zero when Clear empties its buffer. It gave the position in the old text.
- A caption's `aside` too long for its line is cut short there, and shows whole in a tooltip. It ran past the line's end, and with `cut` it left the caption's own words no room.
- Return that opens a command palette leaves it open, and closing it gives the keyboard back even to a control drawn after it. A view can now use `CommandPalette.modal` to keep a screen reader and its presses in the open palette.
- `format.day` and `format.dayTime` and their buffer versions return `"?"` when either local time is past year 65535. Converting such a time could overflow the year.

## 0.23.1

Built on nanoui 0.16.1, which an app using these controls must pin too.

### Changed

- The guide shows a toast's Undo in the Edit menu too, with nanoui's new `c.offerUndo` (`docs/toasts.md`). The gallery's Feedback view does it.

### Fixed

- In an `inputBox` with `shown`, a click on the eye while an input method composes takes its unfinished draft out of the secret, and a hidden secret takes no draft. Before, the draft stayed in it as text.
- A field that hands the keyboard to an `inputBox` or a `chipInput` drawn after it keeps the key and the typing that did it to itself. Both read them before: a digit was typed into both, and Backspace took the last chip.

## 0.23.0

Built on nanoui 0.16.0, as 0.22.0 is.

### Added

- `checkbox` and `toggle`, a switch, in the controls' look. Either can be `disabled`, with a `tooltip` that says why, and a checkbox over others can be `mixed`. A form's row names one without a title. The edge and the knob stand out at 3:1 from what is behind them.
- `pillWidth(c, label, opts)` is how wide a pill lays out, before it is drawn.

### Changed

- With `icons_only`, a sidebar group's heading is as tall as a row, and at least 24 points before `scale`, its chevron in its middle. It was 19 points between rows of 28.

### Fixed

- A toast that waits for room shows once it fits as the window widens, an inset at a side goes, or the text or `scale` gets smaller. It kept the height it was first measured at, and could stay hidden and unsaid. With Reduce Motion, so could one behind a toast that got shorter.

## 0.22.0

Built on nanoui 0.16.0, as 0.21.0 is.

### Added

- `custom.announce` says an app's message to a screen reader joined with what the controls say in the same frame. With `ui.access.announce`, a toast in that frame replaced it.
- `custom.controlHeight` is the height of a control at a `Size`, beside `custom.textSize`.
- `ToastsOptions.insets` keeps room clear at the window's edges, such as a footer's height, so its buttons can be read and clicked under a toast that stays. The stack keeps within what is left.
- `editableText` takes `spelling`, as `inputBox` does: misspelled words are underlined while the text is edited, and a screen reader is told of them (checked on macOS).

### Changed

- A tooltip shows at the keyboard as it does under the pointer: half a second after the focus ring comes to a button with a `tooltip`, to what a `hint` explains, to a swatch, or to a row of a sidebar narrowed to its icons. Escape or a press puts it away, and the pointer's comes first.
- A seventh toast pushes out one that is leaving, else the oldest whose time runs out, and the oldest only when all of them stay. Before, it pushed out the oldest, even a failure shown until it is closed.

### Fixed

- `inputBox` with `shown` and `spelling` checked a secret's spelling while it was shown.
- The command palette and `editableText` leave typing that nanoui addresses to another field alone.
- In a grid with `selection`, Shift-click and Shift with the keys start from the row the app selected. They left it out, or started from the row last clicked.
- A row an app adds to a grid with `keys` and `selection`, selects and flags in one frame keeps its flag when nothing was selected before.
- In a grid with `keys` and `selection`, a flag an app adds in the frame the rows change left the rows selected before marked at their old places, on other rows. They follow their keys. An app that clears a flag, or moves them itself, sets the whole selection, as before.
- Typing in the sidebar finds a row by a letter outside ASCII in either case ("å" finds "Ålesund"), and the same letter typed again goes to the next. An accent is the same in one character with its letter or after it.
- On an interactive chart that takes `chosen`, Left with no point marked landed on the reading before the newest. It lands on the newest, as Right and End do.
- The README's and the guide's links to what the package leaves out (the gallery, the contributing guide, the tests' fonts) lead to the repository, so they work in the unpacked package too.

## 0.21.0

Built on nanoui 0.16.0, which an app using these controls must pin too.

### Added

- `inputBox` takes `spelling`: misspelled words are underlined while the field has the keyboard, and a screen reader is told of them (checked on macOS). A secret is never checked.

### Changed

- `custom.focusOn` is nanoui's `c.focusId`: it spends the key or typing that led to it, so the box given the keyboard doesn't take it too.
- The controls take a text field's name, the keyboard and the size of text and symbols from nanoui's public calls (`TextFieldOptions.label`, `c.focusedId`, `c.focusId`, `c.wasFocusable`, `ui.measureText`, `ui.measureIcon`), where they reached into nanoui before. Nothing else changes.
- With nanoui starting every build of a frame from the window's theme, a theme made from `c.theme` (a fainter shadow, a mixed color) needs nothing to keep it from being made twice in a frame. The gallery no longer keeps the window's theme for it, and the guide no longer warns of it.

## 0.20.0

### Added

- Interactive `line`, `bars` and `trend` charts take `keys` and `chosen` to follow a reading as the history moves and share it across charts. Shift+Left and Shift+Right step ten slots. Escape releases the point.
- `tick_figure = .size` labels a scale in bytes using the unit of its rounded top. The default `TickFigure` is `.number`.
- `Line.plot` and `Bars.plot` expose the plot for styling and drawing. The keyboard ring replaces its border while it shows. If you used the internal `Line.box` or `Bars.row` fields, switch to `plot`.

### Fixed

- A screen reader hears a hint once, even when it repeats the button's name. A phrase inside a longer hint can still be added on its own.
- Escape hides a tooltip until the pointer moves and rests again. The dialog around it still gets the key.
- Each window keeps its own announcements when showing another window partway through a frame.

## 0.19.0

The controls are built on nanoui's core (`nanoui.ui`) alone: nothing of `nanoui.kit` is left in them.

Calls that change, before and after:

| Before | After |
|---|---|
| `controls.Size`, nanoui's `kit.Size`, with `text()` and `height()` | `controls.Size`, the controls' own, `xs` to `lg`; its text and height from `design` |
| `controls.Status`, nanoui's `kit.Status` | `controls.Status`, the controls' own, `neutral` to `danger` |

### Changed

- `Size` and `Status` are the controls' own types, with the same names and values, so `.sm` and `.danger` are written as before. A value of the kit's types no longer passes for them.
- The command palette chooses with its own keys (`command_palette_keys.zig`), not `kit.picker`'s: Up and Down move the highlight round the list, Page Up and Page Down a page, Return chooses and Escape closes, and an input method composing keeps them, as before.
- The tests, the snapshots, the guide's examples and the gallery use the controls' own buttons, pills and colors and nanoui's slider, not the kit's; the gallery draws its own file menu.

### Added

- `Shape.capsule`, how a capsule's ends are drawn: `.round`, as before, or `.corners`, the corners a box of its size takes in the shape. A square theme's pills, filter chips, counts in a segmented control, a tab strip and the sidebar, a tag drawn as a pill (a stat's change) and a progress bar are square with its cards; a dot, a swatch and a chip's ✕ stay round.
- `controls.custom.corner`, `glow` and `capsule`: a control of the app's own takes the app's shape as the controls do.
- `ShapeCapsule`, the type of `Shape.capsule`.
- The gallery, now called Gallery, shows every control by family (Data, Charts, Input, Status, Navigation and layout), each view a page under a title, with an Overview of the families and new views for text, feedback and layout. Its Theme view sets what a theme can, live, from five looks (Standard, Square, Instrument, Paper, High contrast); the look at the sidebar's foot and ⌘⇧L re-theme any view.

### Fixed

- A chip input deleted the last chip when a letter and a Backspace came in one frame. A Backspace now takes a chip back only when it comes alone to an empty field; with other typing it is the field's. A separator an input method is composing (`ab,` marked) no longer ends a chip until the input method commits it.
- A grid's refresh overrode what its caller set. A key the caller sets to one no row has stays the caller's, with no row selected, though the old row's group folds in that frame; a fold after the groups are reordered selects the heading the row was under, found by its key, not the group at its old place; and marks the caller sets in the frame the rows change stand, where before the old marks replaced them, so the key and the marks named different rows. Unchanged marks still follow their rows by key, as a sort moves them.
- The command palette scrolled to its lit row only after a key moved it: after the items were ordered again, or when the first item that can be chosen was far down, Return ran a command that wasn't shown. It now scrolls to the lit row as it opens, as the query changes, as the highlight falls back and as the row's place changes; the wheel still scrolls away from it. A tab strip that narrowed kept its old scroll and hid the chosen tab; it now brings it back into view as its place or the strip's width changes.
- Counts that read under 4.5 to 1: the sidebar's pill count (white on nanoui's blue, 3.65) is shaded until its figure reads, as a chosen tab's count is, and a plain count in a segmented control or a tab strip reads on its own badge. A count color the caller gives is drawn as given.
- In their first frame, toasts not yet laid out put their buttons in the Tab order though a screen reader was told nothing of them; only the toasts shown are Tab stops now.
- The gallery flashed once as a look was chosen from the sidebar, and under High contrast or Instrument at any click: nanoui builds a frame's view again when a build changes what it shows, and the gallery put its look on the theme as the last build left it, so twice in that frame. Each build now starts from the theme the frame gave (`look.zig`'s `Given`), and `docs/shape.md` says so for an app that makes its theme from `c.theme` itself.

### Docs

- A flat theme: the controls' shadows are in the window theme's shadow color, so a theme makes them clear, or fainter, with its alpha (`docs/shape.md`). The shape is one for every window; an app with windows in different themes sets it with each window's theme.

## 0.18.0

Calls that change, before and after:

| Before | After |
|---|---|
| `l.current` on `line`, deprecated in 0.17.0 | `l.current_slot` |

### Added

- `segmentedWidth`, how wide a segmented control lays out before it is drawn, measured by the code that lays it out: for a row of them that wraps.
- `CommandPaletteItem.id`, what an item does, its target and its operation: the highlight follows the item by it as the items are built again, and leaves a command that comes to mean something else. Two items with one id are a panic in a debug build.

### Fixed

- Enter in the command palette could run another command than the one lit: two items alike were told apart by their order, so a list built again in another order moved the highlight to the other, and a detail that counted changed the item it stood for. With `id`, the highlight follows the command; and where the lit item goes, is disabled or means something else in the frame Enter comes, Enter chooses nothing, and the next chooses the item the highlight moved to, once it shows.
- The command palette's text grew twice in an app zoomed with `c.setZoom` that passed the same `scale`: its text was multiplied by `scale` as well, a title 38 points tall at 1.5 where a button's words were 25. `scale` now multiplies its lengths only, as the other controls take it.
- The command palette found nothing for a letter typed with its mark after it (e and U+0301, as some keyboards and pasted text give it): such marks are set aside in what is typed and in the items, as one written with its letter (é) is, and a letter found is lit with its marks.

### Changed

- A segmented control's labels take their room in semibold, chosen or not, so a change of choice moves nothing: the options not chosen are a little wider, their labels centered.
- A grid's `selected_key` is looked for first at the row it was at in the last frame, so a selection that stays costs no search of the rows: the last of 100,000 rows took 0.2 ms a frame to find.

## 0.17.0

Calls that change, before and after:

| Before | After |
|---|---|
| `l.current` on `line` | `l.current_slot` (`current` still works, deprecated) |
| `b.current` on `bars`, deprecated in 0.16.0 | `b.current_slot`, or with `readings`, `b.current_reading` |

### Added

- `.danger`, a button variant for an action that destroys, in the theme's danger and its words. `ProgressOptions.color`, the bar's fill. `Line.current_slot`, as `Bars` has it.
- `button` and `iconButton`, the controls' own buttons, public: for an action in an open control or beside the controls, reached by Tab and named for a screen reader, in the controls' look. An icon button needs a `label` or a `tooltip`.
- `hint`, words that explain what a box is or why it can't be used now: shown on hover, and heard by a screen reader before the pointer comes, with no box of its own.
- `spinner`, `progress` and `placeholder`, public, with a `label` a screen reader hears as a progress indicator on the spinner and the bar.

### Fixed

- A press on a disabled button, or on one that keeps the keyboard but isn't a Tab stop, took the keyboard from where it was: a field beside it stopped typing. A disabled button also showed the hand. Both now leave the keyboard where it was, as a disabled `custom.button` does.
- A button's `tooltip` beside its words is heard by a screen reader as its hint, and `hint` on a disabled button goes when it is pressed: the two explanations mean the same.
- A stat's change ("+8%") reads on its wash: its words take a shade of the status's color that reads at 4.5 to 1, as a pill's do. They were the color itself, a success's green at 1.8 to 1 in the light theme.
- A primary button under the pointer or pressed moves away from its words, darker under light words and lighter under dark ones: hover lightened it toward white, and white words on an accent that read at 5.4 to 1 fell to 4.4. Its words now read at least as well as at rest.
- A grid's `selected_key` whose row `max_rows` leaves out stays the app's: no row is selected and nothing is chosen until the user chooses, and it is selected again once its row shows. The selection moved to the last row shown and was reported in `chosen`, so a pane following it switched to another item.
- A disabled `custom.button` takes no right, middle or secondary click either: it reported them, so a disabled box could open its own menu. The controls' own buttons take none either.
- A progress bar not knowing how far along it is moves 30 steps a second, asking for each frame, where it drew the window at every refresh of the display: a grid loading with no total among them.

### Removed

- `Bars.current`, deprecated in 0.16.0: `current_slot`, or with `readings`, `current_reading`.

### Deprecated

- `Line.current`: `current_slot`, which it is. It goes in the next minor release.

### Changed

- A color filled with words on it reads at 4.5 to 1 in any theme: a primary or danger button, a chosen segment, a chosen tab's count and the current page shade the theme's accent (or danger) away from its words until they do, and keep it where they already read. In nanoui's own themes, whose blue and white read at 3.65 to 1, these fills are a little deeper.
- The controls' look is their own: their buttons, tooltips, spinners, progress bars, tags and key caps, and the type scale and colors they take, are no longer tested against nanoui's kit. Nothing looks different; a later change to the kit's look no longer follows here, nor ours there.

## 0.16.0

Calls that change, before and after:

| Before | After |
|---|---|
| `segmentedOf(c, E, &value, &choices, opts)` | `segmentedOf(c, E, &choices, &value, opts)` |
| `tabStripOf(c, E, &value, &tabs, opts)` | `tabStripOf(c, E, &tabs, &value, opts)` |
| `sidebarOf(Key, c, id, selected, opts)` | `sidebarOf(c, Key, id, selected, opts)` |
| `const r = calloutOpen(c, text, opts); …; r.end();` | `var r = calloutOpen(c, text, opts); …; if (r.end()) closed();` |
| `custom.button(c, index, !disabled)` | `custom.button(c, index, .{ .disabled = disabled })`, or `.{ .tab_stop = false }` for a button Tab passes |
| `b.current` on `bars` | `b.current_slot`, or with `readings`, `b.current_reading` (`current` still works, deprecated) |

### Changed

- The typed choices take their arguments in one order: the context, the type, the data, the binding, the options. `segmentedOf` and `tabStripOf` take their choices before the value, and `sidebarOf` the context before its key's type.
- A choice that is disabled, or has none that can be chosen, leaves its binding as it is, wherever it points, and returns false: `segmented`, `tabStrip` and `cardChoice` moved an index past the end to the last choice even then, and said it changed. Enabled, an index past the end still moves to the last that can be chosen, as a change. `cardChoice`'s optional index past the last card is none chosen and stays, until a click or a key chooses, as `swatches`'; the keys choose from the first card then.
- `calloutOpen` returns a `CalloutOpen`, whose `end()` draws the close button after what the caller drew, with `closable`, and returns true when it was clicked, as `callout` does. It took `closable` and `close_text` and drew no close button.
- `custom.button` takes `ButtonOptions`: `disabled` takes no click or key and Tab passes it by; `tab_stop = false` leaves it out of Tab and still takes a click. Its `focusable` flag took clicks even when false.

- The controls take their design from one place, as they take their colors from the theme: the type scale (the kit's sizes), how long things take to move and how they spring, how high a box stands, the overlays' layers, and how strongly a color is laid on what it marks are each named once, in `design.zig`. Nothing looks or moves differently. The grid's empty and loading text and its group headings, fixed at 13 and 12 points, are a point and two points under the `md` size's text: the same sizes, now following the type scale.
- What the controls take from nanoui beyond its public calls is in one file, `core.zig`, each reach tested against nanoui: where the keyboard is and giving it to a box, whether it is in use, measuring text, a box's children, the hand for one box and Reduce Motion among them. The tab strip reads and sets its sideways scroll through nanoui's public `scrollOffset`.
- Every control reads Reduce Motion the same way, from either of nanoui's two settings for it; a button's press and a grid row's fade read only one before.
- An app hands the library its own nanoui module (`controls.addImport("nanoui", nanoui)`, in the README), so both share one copy of nanoui whatever options the app makes it with. Without it, an app making nanoui with an option of its own got a second copy, and the build failed.

### Added

- `Bars.current_slot`, the slot pointed at, and `Bars.current_reading`, the reading in it with `readings`, numbered from the oldest. With 3 readings in 5 slots the first is slot 2 and reading 0; with 8, slot 0 and reading 3.
- `chipInput`'s `label`: what a screen reader calls its field, the same before the first chip and after. nanoui named it by the placeholder shown, which changes with the first chip.
- `custom.tokens`, `custom.Tokens` and `custom.textSize`: the theme's colors and the type scale as the controls use them, for a control of the app's own.
- `custom.focusOn`, which gives a custom control's box the keyboard, for a click it passes on.

### Deprecated

- `Bars.current`, which was the slot without `readings` and the reading with them: `current_slot` or `current_reading`. It goes in the next minor release.

### Fixed

- An edit in `editableText` could fail to start, or the app stop, when its tooltip and an error showed in the same frame: it held its state across calls that can move nanoui's store of state. It keeps a copy, and writes it back before it ends.
- An announcement that doesn't fit after the others in a frame asks for the next frame. In an idle window it waited for the next click or key.
- The pages of `stat`, `Choice`, `sidebar` and `notice` said a spinner draws the window at every refresh of the display; it asks for 10 frames a second, and none under Reduce Motion. The first example on `callout`'s page dropped its result, which doesn't compile.

## 0.15.0

### Added

- `controls.Size` and `controls.Status`: nanoui's kit's own types, exported here, so an app can name them without the kit. A value of either sizes or colors the kit's controls and these alike, as before.

### Changed

- The gallery of the controls runs with `zig build gallery`, which was `zig build example`. It has an icon of its own, and ⌘⇧L switches it to another look (square, without glows, a green accent) and back, to see every control in another design.
- The controls draw their own buttons, tooltips, spinners, progress bars, sketched rows, tags and key caps, in the kit's look, and take the theme's colors themselves, as the kit's do; they call none of the kit's controls. They look as before, box for box, in light and dark, and their buttons take the keyboard and are named as before. What changes:
  - A spinner and the rows a grid sketches while it loads move in steps, on frames they ask for: a spinner 10 a second, the rows 24, where the kit's drew a frame at every refresh of the display. Under Reduce Motion both hold still and ask for none.
  - A tooltip waits for the pointer to rest without drawing a frame each refresh meanwhile, and is drawn over everything once the view is built, so showing one doesn't change the boxes after it. It goes at once when the pointer leaves, where the kit's faded out. A screen reader doesn't hear it as an element of its own.

### Fixed

- A tooltip longer than its window has room for wraps to fit, at most 280 points wide, where it ran past the window's edge on one line. One that has too little room above what it explains goes below it.
- The buttons the controls draw (the pager's, a toast's, an input box's, a callout's ✕), a stat's tag, the command palette's key caps, tooltips and the rows a grid sketches while it loads take the app's shape, as the controls' other corners do: `setShape`'s `corner` scales them, and 0 squares them. A pill-shaped tag stays round. At the default shape they draw as before.
- Segmented and tab strip: an option's `tooltip` (why it is disabled, say) is heard by a screen reader in the option's hint, after a segmented group's `label`; it was only shown. A tooltip that says the option's label again isn't.

## 0.14.3

### Changed

- Built on nanoui 0.15.0, which an app using these controls must pin too. A theme can now set its warning and info colors, and the controls' warning and info take them: a notice's, a pill's, a callout's, an icon tile's, a panel's, a form section's and a grid row's. Nothing else changes.

## 0.14.2

### Fixed

- Line: the pointer resting on a point near either end picks that point. A line draws its points in from the chart's sides, while the pointer was measured across the whole width, so where readings are closer than about 7 points, the pointer on one of the first or last few dots picked the reading beside it, and the marker and the tooltip showed that one. `bars` is as before.
- Segmented: an option that alerts with no count has its dot in the accent's text color while it is chosen. A danger-colored dot on the accent was told from it by its hue alone, at about 1:1 in nanoui's light theme. Elsewhere, and on a tab strip, the dot is the danger color as before.

## 0.14.1

### Fixed

- Text inked to read at 4.5:1 reads on a hovered surface too: a pill's label given no color, a chip's, a stat's figure, a notice's title, a gauge's words, a panel's and a folding heading's tinted title and an editable text's problem were held over the background and a surface, while a hovered card row, stat, bar list row or editable text puts them on the theme's hovered surface, where they read at 3.7 to 4.5:1 in nanoui's themes. They are a shade nearer the theme's text there; a color that reads on all three is as it was. An alerting count's figure is held over its badge's own fill.
- Grid: the card at the keys keeps its ring over a row's `status`, whose border took the ring's place, so nothing showed where the keys were.
- Tab strip: with a box of the caller's after the tabs that grows too, such as a spacer before a button at the line's end, the chevrons no longer come and go each frame. The two boxes share the room the chevrons leave, so for tabs between the two widths the chevrons went, the tabs overflowed, they came back, and the window drew at the display's rate. They go once the strip has grown, or the tabs narrowed, since the tabs last overflowed without them.
- The charts page names `trend` among the charts that can be inspected, with `interactive` and its `tips`; it said to use `line` or `bars` for that.

## 0.14.0

### Added

- Editable text: `editableText`, a name or a title edited where it stands. A click, or Space or Enter once Tab reaches it, turns the text into a field in an accent frame, its text exactly where the text was and all of it selected; Return keeps the new text and Escape puts the old one back, the keyboard going back to the text either way, and leaving the field by Tab or a click elsewhere keeps it as Return does. It returns the new text, trimmed, once, and the caller changes its own text, so a text it refuses shows again by itself. An empty text goes back with a line saying so, unless `allow_empty`; `error_text` shows why the caller refused the last text, said once; `pending` shows the text sent with "Saving…" beside it until the caller answers. A screen reader hears a button named by `label`, its text the value and "Rename" its hint, and a text field named `label` while it is edited. The gallery's Status renames its server in place.
- Command palette: `commandPalette`, ⌘K (Ctrl+K off the Mac), a few letters and Enter, to go to anything or do anything an app offers by name. The caller keeps it (`CommandPalette`: `show`, `close`, `toggle`, `isShown`) and builds its items (`CommandPaletteItem`: a title, a detail, a group, an icon, a key shown as keycaps, keywords, disabled) only while it is shown; it returns the index of the item chosen. Each word typed finds items loosely in their titles, or whole in their keywords, groups and details, the best first, the letters found lit; with nothing typed they are listed under their groups' headings. Up, Down, Page Up, Page Down, ⌃N and ⌃P move a highlight that follows its item as the list changes, Enter chooses, Escape or a click on the dimming closes; the keyboard stays in the query, an input method's keys are its own, and the keyboard goes back where it was as it closes. A screen reader hears a field that controls a list box of options, each with its place. The gallery opens one with ⌘K, listing its views and a few actions.
- Grid: sorting from the keys. With `sort` and a sortable column shown, the header is a stop for Tab of its own, before the rows': Left and Right move among the sortable titles shown, scrolling the one they reach into view, and Space or Enter sorts by the one at the keys, as a click does, a second press reversing it. The title at the keys is ringed, and a screen reader hears it as the keys move, its title, how it sorts now and the sort hint, and its press sorts by it. A keyboard user couldn't sort at all, and a screen reader heard the hint but couldn't press the title. A grid without sortable columns, or without `sort`, has no header stop.
- Segmented and tabStrip: `alert_text` ("alert"), said after a count that alerts ("3, alert") or on its own. A choice that alerts with no count, or a count of 0, has a dot in the danger color after its label, 6 points across times `scale`; it showed nothing, so a tab couldn't ask for attention without a figure, and a screen reader never heard that one alerted.
- Form: `after_text` on `PropertyOptions`, the words of what a `propertyOpen` draws after the value, which a screen reader hears after it ("~/Library/LaunchAgents, 3 property lists"). What is drawn there was never heard; it still isn't read, as it could be a button's.

### Changed

- Input box: the clear button empties the buffer itself, and `field.changed` is true in that frame, so a filter that runs on a change runs on a clear. It set `cleared` and left the text, so every caller wrote `if (r.cleared) buffer.set("")`, and one that forgot it had a Clear button that did nothing. `cleared` is still set, for a caller that does more on a clear (wipes a secret, closes a search); one that still empties the buffer on it empties an empty one.

### Fixed

- `scale`: the icons nanoui draws at the size they are given, while it zooms text, are multiplied by it, as `tabStrip`'s, `segmented`'s, the grid's and the toasts' were: a sidebar row's icon, a branch's and a group's chevron; a form link's chevron, a label's ⓘ and the room kept for it, and a folding heading's chevron; a bar list's icons, and its rows' corners. The buttons inside controls follow it too, their boxes, corners and icons: an input box's eye, clear and Paste, a callout's ✕, and a toast's action and ✕; the pager's arrows, whose buttons scaled, do too. In a chart without an axis, a value line's and a tick's label keep their room over their line at it, where they sat on the line at 150%. A stat's unit sits at its figure's foot, and a loading stat's slot is as tall as its figure's line, at it. At a `scale` of 1, nothing changes.
- Sidebar: a pill count in a `count_color` of the caller's draws its figure in whichever of the theme's accent text and its text reads better on it, at 4.5:1 where either does: white on an amber read at about 2:1. A pill in the selection's tint is as before.
- Tab strip: a tab wider than the strip is scrolled to its start and counts as in view. Neither end of it was ever in view, so each frame scrolled it to the other end and asked for another, and the strip flickered between them while the window drew at the display's rate.
- Form: a row's text field is named by the row's label whatever its own name. nanoui names a field by its placeholder, so the field kept it and the label was heard on its own; now the placeholder, or an `inputBox`'s `label`, goes first in the field's hint, unless it is the label's, the ⓘ's text after it, and the label isn't heard twice. A control of another kind is heard as before.
- Sidebar: a `heading` with an empty title, a gap between rows, isn't described, and a screen reader no longer hears an empty heading.

## 0.13.2

### Changed

- Flow, chip input and legend: nanoui wraps their rows (`wrapRows`, nanoui 0.14.14) as it lays out the frame, at the width they have in it. They wrapped at the width the last frame laid out, and in their first frame at the window's, so a first frame drew them too wide for a narrower parent (a flow's cells on top of each other), and the frame a splitter was dragged or a pane folded drew them at the old breaks. Card choice and swatches with `wrap` wrap through a flow, and wrap as it does.
- Chip input and legend: a chip or an item that moves to another line is the same box, as a flow's cell is, so the keyboard on a chip's × stays on it, and a hover or tooltip goes on. Each line was a box of its own.
- Legend: `lines` counts the lines as the last frame laid them out, as a flow's `rows` does, and is 0 in the legend's first frame. An item wider than the legend is cut short to its line's width, its detail at the line's end.
- Flow: with `fill`, the cells stretch from the width the last frame laid out, as before; in the flow's first frame they keep `cell_width`.

## 0.13.1

### Changed

- Built on nanoui 0.14.17, which an app using these controls must pin too. A box rounded to half its height is drawn as a true capsule or circle, so the edges of pills, chips, swatches, counts and dots are smoothed by up to a pixel's shade; nothing moves.
- The keyboard's ring, by default: a control shows it when the keyboard or a screen reader gave it the keyboard (Tab, an arrow, a screen reader's press), and a click takes the keyboard without one until the next key, as nanoui 0.14.14 now rings its own focusable boxes. The controls rang whenever they had the keyboard, so after nanoui's change a click on a kit button or the stat button showed no ring while a click on the grid, the sidebar, the swatches, a chip or the pager did. An app that gives a control the keyboard itself, with `c.focusNext` or `c.focus`, shows no ring on it until a key is used. `setFocusRingShows(.keyboard)` is as before.

## 0.13.0

### Added

- Caption: `heading_level`, the caption's level as a heading, 2 by default, the level a screen reader assumed before. `captionOpen` and a panel's title take it through their caption options, a folding panel's head too, so an app can give its screen an outline: a pane's title 1, its sections 2, a panel inside one 3.
- Bar list, legend and pager: `label`. A screen reader hears the rows, the items or the page buttons as a list by that name, each in it; they were loose elements.
- Form: `key` on `link`, for links that share a label, such as two "Manage…" rows. A link is known by its label, and two with the same label in one form took the keyboard together, and Enter clicked both.
- Toasts: `time_bar` on `show`, a thin bar along the toast's foot in its status's color that empties as its time runs and stands still while it is stopped, so the user sees how long an action is offered. With reduced motion it empties a second at a time; a toast with `seconds = 0` has none.
- Bars, trend and line: `ticks`, the most lines to draw across at round values (steps of 1, 2, 2.5 or 5 times a power of ten), each labelled with its figure and `tick_units` ("50 ms", "50%") in the theme's muted color, in the `axis` when there is one. A top that rises grows on to the next step, so the top line has a label; `fixed_max` keeps its top and finds the steps inside it. Value lines are drawn over them, and a tick at a value line's value isn't drawn. A screen reader hears the scale once, as the chart's hint ("0 to 50 ms"). A chart whose scale rises with its data could say what its scale was only through value lines picked before the call.
- Bars and line: `top` and `bottom`, the values at the chart's top and bottom this frame, among the fields callers read, to show the scale elsewhere ("peak 42 ms") or place a value line at the top.
- Grid: `Row.tint`, the color the row is drawn in this frame, opaque: its fill, or its hover's while the pointer is on it, and the grid's background where it draws none. A cell that draws text in a color of its own picks its ink against it; `Row` said whether the row was selected, not what it looked like.

### Changed

- Sidebar, segmented and tabStrip choices, notice, stat and grid: the docs say when `loading` is on: only while a request is out, not when nothing was asked or when the request failed. While it is on, nanoui draws the window at every refresh of the display, so one left on keeps an idle window busy.
- The README is an overview: the controls in a table, installing, using one and what they share. How each control is used, its options, its keys and what a screen reader hears are in `docs/`, a page for each control or family and for what they share, which the package includes. The charts' page says how to box an inspectable chart's plot without hiding its keyboard ring.
- Format: `day`, `dayTime`, `dayBuf` and `dayTimeBuf` take `Offsets`, the zone's offset at the moment written (`at`) and at now (`now`), in place of one `offset`, and read each moment at its own. A moment on the other side of a change to or from summer time read an hour off, and near midnight a day off: in Oslo, 23:30 on the Saturday before summer time began read on the Monday as "Yesterday 00:30", and now reads "Sat 28 Mar 23:30". `.one(offset)` reads as before, so a call moves over with one change.
- Callout, pill and iconTile: `fill` and `edge`, the tint's and the border's opacity, are `tint_opacity` and `border_opacity`. `.fill = 0.1` set an opacity on a pill and wouldn't compile on a card, whose `fill` is a `Surface`'s color. They draw as before; a call that set them renames them.
- Swatches that `wrap`: Up and Down move a row, staying where no swatch is above or below, as `cardChoice`'s keys do. They moved one swatch, as Left and Right.
- Chips: a chip's × takes a click anywhere from the gap before it to the chip's end and the chip's whole height, 25 points across, where it took one in its 14-point circle. It looks as before.
- Trend: returns a `Trend`, its `top` and `bottom` this frame, as `Bars` and `Line` have them. It returned nothing, so a call that ignores it now needs `_ =`.
- Stat: options renamed to say what they are, beside `history_*` and `value_status`: `color` → `history_color`, and `status` → `change_status`.
- Grid: options renamed to say what they are: `lines` → `lines_per_row`, `rows: RowLook` → `row_style: RowStyle` (and `GridRowLook` → `GridRowStyle`), and `empty` → `empty_text`. `lines` read as a rule drawn, as `row_lines` and `column_lines` are, and `rows` as the rows themselves.
- Callout: its box is a `Surface`, `card`, as a panel's and a notice's are, so a look an app keeps as a preset is given to its callouts too. `px`, `py`, `gap`, `radius` and `width` are `card.px`, `card.py`, `card.gap`, `card.radius` and `card.width`; its own look is as before (12 points across and 8 down, 10 after the icon, the theme's radius, the parent's width). `tint_opacity`, `border_opacity`, `plain` and the status's colors stay, the card's `fill` and `border` going over the tint.
- CONTRIBUTING states the rules the open controls follow: when a control is named `*Open`, what it returns, when its `end` takes a pointer, and when its `card` is a `Surface`, `?Surface = null` or `?Surface = .{}`. Its naming rules say a control's `scroll_to` is counted in its own unit, `ui.list`'s in points and the grid's in rows.
- Grid and sidebar: a screen reader hears them as lists of options, where they were lists of rows and of tabs. A grid's row says its place among all the rows ("3 of 1,204"), counted from `count` though only the rows in view are built; a sidebar's row says its place, and in a branch its level. Headings stay headings.
- Grid, sidebar, swatches, segmented, tab strip and card choice: a screen reader hears the row, swatch, segment, tab or card at the keys as Tab gives the control the keyboard and as the arrows move: its name, that it is selected or chosen, and in the grid and the sidebar its place. The box that took the keyboard had no element, so nothing was heard as it came, and nothing as the keys moved. A screen reader's press on it acts on it, as a click does.
- Grid: while it has the keyboard, the row at its keys is ringed inside its edge, as the sidebar's is, when the ring shows: the selected row, or with none selected, the first row in view, which Down and Up now select (they selected the first row). Tab into a grid with nothing selected changed nothing on screen.
- Meter and gauge: on a range other than 0 to 1, a screen reader hears the value as a figure ("65"), `value_text` giving its units; a meter of 65 °C from 20 to 110 said "50%". On 0 to 1 they say the percentage, as before. Their doc comments describe the value against `min` and `max`.
- Tab strip and segmented: a count that alerts is in the danger color's tint, its figure in a shade of the danger color that reads at 4.5:1, where it was white on the danger color at 3.4 to 3.6:1.
- What the controls say to a screen reader in a frame (a callout's, a toast's, a form's error, the grid's loading) is joined in the order it was said ("Backup failed. The repository is locked. Disk almost full."), within nanoui's 256 bytes; one that doesn't fit after others is said in the next frame. nanoui keeps the last announcement of a frame, so a danger callout and a toast raised together lost the callout, and two callouts lost the first. An app's own `ui.access.announce` after the controls' still replaces them.
- Docs: the keyboard page says where a screen reader finds the keyboard in the controls that move among entries, how to key a control where boxes before it come and go, where the keyboard goes as a callout or a toast closes, and how announcements are joined; the callout and notice pages say a kit button in their open forms isn't reached by Tab.
- Docs: the surface page lists every control that takes a `card`; the charts page says each scale's default `max`; the toasts page says a toast's time stops while its buttons have the keyboard; and the callout and choices pages say what `calloutOpen` and `cardChoice` don't do, and why.

### Fixed

- Grid: with `order` or hidden columns, a group's rows step in in the first column shown, and a heading with `cells` puts its title in that column's cell, the caller's `cellAt` filling the others. They stepped in in column 0 wherever it was, and not at all when it was hidden, while headings stepped in at the left.
- Grid: `cell()` on a hidden column opens a cell that isn't drawn, laid out in a box of no size and not heard by a screen reader. It panicked, in a release build too, so a grid written as the docs show crashed when its window narrowed and a column with `min_window_width` hid. `cellAt` still skips the drawing.
- Grid: with `keys` and `selection`, the selected rows' keys are kept again only in a frame where the rows or the selection changed. Every frame wrote them all into nanoui's state, about 1,700 entries with 10,000 rows selected, while scrolling and while nothing changed.
- Grid: Backspace and Escape held with Cmd, Ctrl or Alt are left to the app, and don't set `back` or `escaped`: Cmd+Backspace is the Mac's Move to Trash.
- Sidebar: rows, groups and the sidebar's own boxes are keyed apart. A group and a row with the same key, or a row keyed as one of the sidebar's own boxes ("marker"), shared an id, and with it their size, hover and motion.
- Bars: with more readings than slots, the slots show the newest, as `trend` and `line` do, and `Slot.reading` and `current` number them from the oldest reading. They showed the oldest.
- Bar list and legend: a row's or an item's detail is drawn in the theme's muted text, or in the legend's labels' color. They were faded, under 4.5 to 1 on the theme's surfaces in light and dark.
- Sidebar: Space chooses a row and folds a group or branch on Windows and Linux, where it comes as a character; only the Mac's Space, offered as a shortcut, did. While a name is being typed, Space goes on with it ("New Y" finds "New York").
- Sidebar: its `id` keys the box that takes the keyboard, so it keeps the keyboard, the row at its keys and what was typed as a box before it comes or goes, such as a notice or a search field over it. Its place among its siblings keyed it, and the keyboard went to a box no longer there. The grid, swatches, segmented, tab strip and card choice keep a key the caller sets with `ui.key` just before them, and `c.focusNext` just before any of them gives it the keyboard, keyed or not; before, it didn't reach a grid in a `card`.
- Callout: closed from the keys, it leaves the keyboard on the stop for Tab before it, so the next Tab goes on to what followed it. The keyboard was dropped with the ✕, and the next Tab started at the window's top.
- Toasts: closed from the keys, by the ✕ or the action, a toast gives the keyboard to the next toast's button, or with none left back to where it was before Tab reached the toasts. It was dropped with the button. A toast's title and text said together are cut at a character's edge within nanoui's 256 bytes, where they could be cut in the middle of one.
- Sidebar: a plain count on the selected row, and its dot when narrowed, take a shade of the muted text that reads at 4.5:1 on the selection's tint, where it read at 4.05 to 4.38:1 in nanoui's light and dark themes. A `count_color` is used as given.
- Grid: on a selected or hovered row, the grid's own muted text (a `twoLines` detail without `detail_color`, a heading's detail) takes a shade that reads at 4.5:1 on the row's color, where it read at 3.06 to 4.77:1.
- Chips: an invalid chip's label and an inherited one's take a shade of the danger color and of the muted text that reads at 4.5:1 on their tint, where they read as low as 2.79:1 and 4.01:1.

## 0.12.1

### Changed

- Built on nanoui 0.14.13, which an app using these controls must pin too. The controls work as before.

## 0.12.0

### Added

- Pager: `scale`, multiplying its lengths and its buttons', as the other controls take it.
- Legend: `text_size`, its labels' size in points over `size`, the swatches going with it; a swatch on its own takes it too.
- Callout: `icon_color`, the icon's color apart from the tint, and `title_size`, the title's size in points.
- Format: `in`, how long until ("in 12 min", "in a moment"), with `TimeWords`' `in` and `soon`; `day`, a day near today in words or else its date ("Today", "2026-03-01"); and `dayTime`, a time of day with its day, a weekday and date further back, and the year when it isn't this one ("Mon 9 Nov 14:02"). Days are read in the zone the app gives, as an offset from UTC, with `DayWords` for their names.
- Grid: a heading's `cells_after`, its title across the columns up to where that column starts and the caller's cells from it on, where the grid lays them out as columns hide and scroll; and its `chevron`, `.well` drawing it in a round well (`GridHeadingChevron`).
- `controls.custom`, the parts the controls are built with, for a control of the app's own that acts and looks as they do: `button`, `take`, `takeIf` and `keysOf` for the keyboard, `showRing`, `ring`, `ringIn`, `ringWidth` and `dimmed` for its look, `lastSize` and `cutOff` for measuring, and `surface`, `SurfaceOwn` and `scaled` for a box in a `Surface`'s look.

### Fixed

- A box resized by the app's own state (a pane folded, a column hidden, a width option) is measured again at once: what is drawn to fit it (a legend's wrapping, a flow's cells, chips wrapping, the tab strip's chevrons, a form's stacking, a chart's value lines) stayed drawn for the old size until another event drew a frame. `lastSize` marks the box it measures for nanoui, which draws another frame whenever its size changes.

## 0.11.1

### Fixed

- Grid: a cell's text in a box that takes the room left beside a box of a fixed width (`w(0).grow()`, as beside a checkbox or an icon) is measured by its text. Fitting the column to its contents made it `min_width` wide and cut the text to nothing, and the text cut short showed no tooltip with the whole of it.

## 0.11.0

### Added

- Sidebar, tab strip and grid: `label`, what a screen reader calls them ("Sources", "Views", "Pull requests"). Each is now heard as a list, its rows, tabs, headings and column titles elements in it, as nanoui 0.14.11 lets a list keep them.
- Header: `heading_level`, the title's level as a heading to a screen reader, 1 by default, for a window's or a pane's title; it was heard at the level a reader assumes, 2.

### Changed

- Built on nanoui 0.14.11, which an app using these controls must pin too. The kit's buttons that are an icon alone center it by how it is drawn, so the pager's arrows, the close buttons of toasts and callouts, an input box's clear and show buttons and a stepper's − and + sit up to a pixel from where they were.

### Fixed

- Toasts: the wheel and a scrollbar's grab over a toast stop at it, as its clicks did, where they scrolled what was beneath; it takes them as the kit's own toasts do (`occlude`).

## 0.10.1

### Added

- Form: `min_row_height`, a row's least height in points in place of the kit's controls' height at `size`, 0 letting a row be as tall as what it holds, for a pane of facts; a label sits on the middle of its value's line, and of an open property's value beside a pill taller than the row. And `label_mono`, the labels in the monospaced font, plain or as captions, as `caption`'s `mono`.

## 0.10.0

### Added

- Stat: `value_status`, the figure in a status's shade that reads as text, `value_color` going over it; `text_size`, the figure's size in points; and `wrap`, the label and the detail wrapping where they were cut short.
- Form: `label_style = .caption` draws the labels as captions, for a pane of facts; `propertyOpen` leaves a property's row open after its value for pills (`FormProperty`, `FormLabelStyle`).
- Sidebar: an item's `icon_color`, used as given, selected or not, and `value_text`, how its place stands in words, said after its label and in the narrowed row's tooltip.
- Swatches: `wrap`, as wide as the parent, the swatches wrapping onto more rows.
- Grid: `selected_key`, the selection kept by the app as a row's key in place of `selected`, set from anywhere and found again each frame; after `end`, `chosen` is the key of the row the grid selected, null when it didn't move. Another key than the grid last chose scrolls its row into view.

### Changed

- Built on nanoui 0.14.8, which an app using these controls must pin too. Its text fields keep a password's text from screen readers themselves, and an input box now only gives its field its label as a name.
- A stat's label and detail cut short show whole in a tooltip.
- Form: a row's `err` is heard with its control, first in its hint, and said once when it appears or changes on the control that has the keyboard.
- Callout and notice titles wrap within their width, a notice's centered, where they ran past its edge on one line.
- Segmented controls and swatches say in their docs that they don't shrink, and run past a parent narrower than they are.

### Fixed

- A breakdown short of full, and so a bar list's bar, ended short of its value by its share of the gap before the rest of the track (a level at 30% of 200 points was 59.7 long). The gaps are now only between parts, and a level ends at its value.
- Legend: an item wider than the legend ran past its edge. It now has a line to itself, its label cut short with "…" and its detail kept, whole in a tooltip and to a screen reader.

## 0.9.2

### Changed

- Built on nanoui 0.14.6, which an app using these controls must pin too. The controls work as before.

## 0.9.1

### Fixed

- Tab strip: its state, kept between frames, is written back after the tabs and chevrons are drawn through a pointer taken again, where it wrote through one taken before them. What they drew could add state that moved nanoui's store of it, and the strip then wrote into freed memory: a crash in a debug build, memory corrupted in a release build.

## 0.9.0

### Added

- Tab strips scroll sideways when their tabs don't fit, by the wheel and the trackpad, between chevrons at the ends that page through them; the chosen tab is scrolled into view as it changes.
- `pill`'s `max_width` cuts a long label short with "…", whole in a tooltip.
- Grid: `keys`, what each row is, keeps the selection on its rows as they re-sort, filter or refresh, headings included: the grid finds the selected row's key again and writes its index into `selected`. A key whose row is gone leaves nothing selected until it comes back; a group folded over it selects its heading. `selection` follows its rows' keys too.
- Grid: `card`, a `Surface`, puts the grid in a box as `panel` draws one, the header and rows inside its padding.
- `GridTwoLines`: the title's `weight` and `mono`, the detail's `detail_size`, and the `gap` between the lines.
- Form: `card`, a `Surface`, gives a grouped form's cards the app's look; the headings and notes keep in line with the labels by its `px`, and its `border` goes over a danger heading's tint.
- Form: `propertyOpt` draws a property only when it has a value: null or empty draws no row, no line and takes no room in the labels' column.
- `sidebarOf` and `SidebarOf`: a sidebar whose rows are keyed by the app's own type, an enum or a tagged union, compared and hashed as it is; `sidebar` is `sidebarOf` strings.
- `header`: `title_mono`, and `narrow`, the tile alone, centered, its title in a tooltip and heard as a heading.
- Bar list: `padded`, `text_size`, `show_labels`, and `label_width = 0` leaving the label column out, for plain rows; an item's `icon_color` and `value_weight`.
- `setShape` and `shape`: how round the corners the controls choose themselves are, and how strongly their own glows glow, set for every control as a theme sets their colors. A number the app passes draws as given.
- `cardChoice`: one choice out of several, as cards of one width whose content is the app's, running on to new rows; one stop for Tab, heard as radio buttons, the arrows choosing by a card and Up and Down by a row, cards that can't be chosen passed; a choice that may be none.
- A pill's dot lead takes a `glow`: 0 draws a plain dot.

### Changed

- Text in a status's color reads at 4.5:1: a pill's label, a notice's title, a panel's caption, a form heading and a gauge's figure take a shade of the color, darker in the light theme (its success green was about 2:1), while dots, icons, tints and borders keep it. A `color` the caller gives a pill or a notice is used as given.
- A chip in `chipInput` is never wider than the field: a longer one is cut short, keeping its ×, and shows whole in a tooltip.
- Toasts keep within the window's height: one that doesn't fit after the others waits until they go, its time not running and not yet said.
- `inputBox`'s and `gauge`'s `glow` are `?f32`: null takes their own glow in the app's shape, and a number set at the call draws as before.
- `segmented`'s and `tabStrip`'s corners follow the kit's radius, as the sidebar's and the toasts' do: the same at its 8.
- A bar list's badge is a boxed `pill`, its corners and tint as a badge's anywhere else, and a bar's level rounds its ends with or without a glow, as its track does.

### Fixed

- Sidebar: as `icons_only` changes, the selection shows on its row at once, where its marker slid across from the row's old place.

## 0.8.2

### Fixed

- Form: a row names its control to a screen reader with its label stacked above it too (`stack_below`), where nanoui named it only from a label beside it; the ⓘ's text is the control's hint, and the label isn't read again. A control with a name of its own keeps it.
- Flow: a cell is the same box whatever row it falls in, so a button or field in it keeps the keyboard as the window narrows or widens and the flow wraps it onto another row.
- A control disabled while it has the keyboard takes no key in that frame: swatches moved their selection with an arrow key.
- Grid: a grid whose rows aren't `clickable` shows a cut-off cell's tooltip.
- `stat` and `statButton` say their `detail` to a screen reader, as the hint.
- A meter whose reading becomes unknown (NaN) lights no segment at once, as a gauge shows none, rather than fading as if to zero.

## 0.8.1

### Fixed

- Grid: the line showing where a dragged title would go sits in the gap before the column it would go before, scrolled sideways or not, and past a frozen column where the scrolled ones start; a column scrolled out of sight under the frozen one isn't a place to drop.
- Grid: fitting a column counts its icons, so a sorted column fitted to its title keeps room for its arrow; a box placed absolutely in a cell takes no room in the fit.
- Grid: Enter doesn't open a row that Cmd-click (Ctrl-click) took out of the selection.
- Charts: an interactive chart uses up the keys it moves by, even at an end, so they don't reach what comes after it; one with nothing to point at isn't a stop for Tab.
- `bars` on a scale all below zero (dBm, say) hang from its top, as long as their distance from it, where they were measured from zero, off the scale.
- `segmented` and `tabStrip`: options with the same label, or none, are told apart. An index past the last option moves to the last that can be chosen, and says it changed; a group whose options are all disabled doesn't take Tab.
- Toasts: one shown again takes its new `seconds` and is said again; its time stops while one of its buttons has the keyboard, as while the pointer rests on it.
- A callout or notice closed and shown again at once is said again; a notice without a title is said by its description alone.
- `chipInput`: a separator outside ASCII ends a chip without cutting other characters, and removing a chip by a click gives the field the keyboard, as by the keys.
- A click on what only shows a tooltip or is disabled (a disabled sidebar row or swatch, the form's ⓘ, a property cut short) leaves the keyboard where it was, and shows no pointing hand.
- `format.tildeBuf` gives "?" for a buffer too small, as the other `…Buf` functions do, and takes a home folder with a separator at its end.
- `stat`'s and `chipInput`'s `width` in points follow `scale`, and a stat's loading spinner fits its line at any `scale`.

### Changed

- Built on nanoui 0.14.4, which an app using these controls must pin too. Icons are drawn smoother in nanoui's own renderer, and on Windows a right-click reaches the grid's and the sidebar's menus.
- Grid: `widths` keeps 0 for a column not resized or fitted, where the grid wrote in its `width`: a 0 is the column's own, so a column whose `width` changes in a later version of the app takes the new one.

## 0.8.0

### Added

- `iconTile` and `iconTileOpen`: a symbol in a rounded square tinted in a status's color, lit or off (`icon_color` for an off one's icon), glowing if asked; an image named `label` to a screen reader, or a decoration.
- `header`: an icon tile, a title heard as a heading and a subtitle, left open for pills and buttons at its end; in a narrow pane the words are cut short, whole in a tooltip.
- `inputBox`: a text field in a frame of its own that glows while it has the keyboard, with a leading icon, a clear button, a Paste button, and for a secret dots and an eye; each button named and reached by Tab, a click giving the field the keyboard back; a `label` for a field without a placeholder, and a hidden secret's text kept from a screen reader.
- `segmented` and `segmentedOf`: one choice out of a few as one bordered group, one stop for Tab, the arrows, Home and End choosing and passing disabled options; heard as radio buttons.
- `tabStrip`, `tabStripOf` and `tabStripOpen`: tabs on a rule with counts in badges, a spinner while a count loads, and an alert, chosen as `segmented` is; heard as tabs. Both take `Choice`: a label, an icon, a count, loading, alert, disabled and a tooltip.
- `Toasts` and `toasts`: messages in a corner that the app keeps in fixed buffers, with a status, a title, an action, a time that pauses under the pointer, and a tag and a payload given back with the action; the same message shown twice shows once, each is said to a screen reader once, and a click on its buttons leaves the keyboard where it was.
- `chipInput`: a field of chips to type into, ended by a separator or Enter, several pasted at once, Backspace taking the last back, each × reached by Tab and named; chips flagged `invalid` in the danger color, and `inherited` ones muted.
- `chip`: an option shown as a chip that is on or off, heard as a checkbox, with a color swatch if wanted.
- `pill` and `pillOpen`: a short label tinted in a status's color, led by a glowing dot or an icon, as a capsule or a badge, with a tooltip and `value_text` for a screen reader; `pillLengths` measures one.
- `caption` and `captionOpen`: a small heading in muted capitals, heard as a heading, with an aside, an icon, a line left open for a count or a button at its end, and cutting short.
- `panel`: a bordered box that groups what is in it under a caption, tinted by a status, and folding with `open`, its head one button that Tab reaches and a screen reader hears as expanded or collapsed.
- `callout` and `calloutOpen`: an icon and wrapping text in a tinted box, with a title, a ✕ that Tab reaches and is named, and said to a screen reader once when a danger or a warning one appears.
- `notice` and `noticeOpen`: a large icon, a title and a centered description in a panel, for a pane that is empty, stopped or waiting, with a spinner while loading and room for a button.
- `Surface`, the look of a box a control draws itself in, which `panel`, `notice` and `stat` take as `card`; `over` lays one over another.
- `format`: sizes, rates, grouped figures, clocks, spans, how long ago and paths in the home folder, for the frame or into a buffer, with the words for time replaceable.
- `stat`: `mono`, and at `.xs` without a tile a compact reading, a caption over a figure; `Flow.stat` puts one in a flow's next cell.
- `setFocusRingShows(.keyboard)`, called once by an app, shows the controls' ring only while the keyboard is in use, as on a Mac: a key shows it and the pointer hides it, the ring nanoui draws round a control's box included. A click on a control that is a button (the stat button, a bar list's row, the form's link rows and folding headings) then leaves the keyboard where it was. Controls with keys of their own still take the keyboard on a click. The default, `.focused`, is as before.
- Grid: `g.headingRow(opts)` makes a group's heading row with nothing drawn in it, for the caller's own chevron, title and lines, and says whether the group is `open` and its `depth`; the grid keeps folding it, its keys, the selection and what a screen reader hears. `indent_step` sets how far each level steps in, and `fade_in = false` shows a group's rows at once as it opens.

### Changed

- `stat`'s `card` is a `?Surface`: `.{}` is the tile as before, any of its fields can be set, and `null` replaces `card = false`. A stat at `.xs` without a tile is now a compact reading, its figure a point over the kit's text rather than twice it.

## 0.7.4

### Changed

- Built on nanoui 0.14.2, which an app using these controls must pin too. The controls work as before.

## 0.7.3

### Changed

- Built on nanoui 0.14.1, which an app using these controls must pin too. The controls work as before. A drag on a column's edge or title, or on a splitter, no longer stops when another mouse button is pressed partway through, and the pager's buttons hold still under a press with Reduce Motion on.

## 0.7.2

### Added

- Grid: with `widths`, every column resizes, flexible ones too: dragging or fitting a column without a `width` gives it the width it has on screen, kept in `widths`, and a 0 still means the column's own width or sharing the room by `flex`. `g.fitAll()`, or a double click on the header past the last title, fits every column in view to its widest title or cell; `g.resetWidths()` sends them all back. A hidden column keeps its width for when it shows again.
- Grid: `g.headingOpen(opts)` draws a group's heading and leaves it open after its detail for the caller's content, such as tags; `Heading.label` replaces what a screen reader hears of it.
- Sidebar: `loading` on a row shows a spinner where its count goes, so a count still loading never reads as 0, at the icon's corner when narrowed to icons; a screen reader hears `loading_text`.
- `bars`: `baseline`, the shortest bar as a share of the height, so a reading of zero still shows, and `fade`, the leftmost slot's opacity, rising to 1 at the rightmost. `trend` draws with them, and looks as before.
- `stat`: `key`, a dot before the label in the color of the series it reads in a chart beside it.

### Changed

- Grid: the edge between two titles resizes the column on its left, whether it has a `width` or not, instead of the one on its right when the left has none; the flexible columns before it keep their widths as it is dragged, so the edge follows the pointer, and a click that doesn't move changes nothing. Without `scroll_x`, a drag stops where the other columns would go under their `min_width`. When no shown column is left sharing the room, the last one takes what is left, so the rows still span the grid.

### Fixed

- `stat`'s loading spinner follows `scale`, as the grid's does.

## 0.7.1

### Changed

- Built on nanoui 0.14.0, which an app using these controls must pin too.
- Enter and Space keep doing what each control says they do now that nanoui clicks a focusable box with them. The grid, the sidebar, the swatches, the charts, the pager and the splitter take those keys themselves or leave them for the app, as before. The stat button, a bar list's rows and the form's link rows and folding headings are clicked by nanoui.
- The keys a control takes are its own when nanoui offers them first as shortcuts, as it now does on the Mac for every key while no text field has the keyboard: Home, End, Page Up and Page Down, the arrows, Enter, Escape and Backspace, each where the control takes it. The app's shortcuts for them don't fire while a control with the keyboard takes them; with ⌘, ⌃ or ⌥ they are the app's, as before.
- An app that sets nanoui's `focus_ring` gets it on every control: the sidebar's, the swatches', the charts', the pager's, the splitter's, the form's, the stat button's and a bar list's rings take its color, and its width where the ring is a border, instead of the theme's accent.

## 0.7.0

### Changed: what callers write

- Every chart with a scale takes `min`, `max` and `fixed_max` the same way: `max` is where the top starts, rising to the data unless `fixed_max`, and a null `max` takes the data's largest. `line` and `trend` take `max: ?f32` (1 by default, as before); `bars` switches to units with `units = true`; a bar list's given `max` rises unless `fixed_max`.
- `breakdown`'s and `meter`'s `height`, and a bar list's `bar_height`, are a `ui.Length`: write `.height = .{ .px = 8 }`.
- A donut's and a gauge's `size` is `diameter`.
- `meter`'s `radius` is optional: null rounds the segments' ends, as `breakdown`'s does; a bar list's `bar_radius` means the same for its meters, which now have round ends.
- `gap = 0` on `bars` means no seams, the slots overlapping by a point, as on the other charts.
- A form row marked `required` says so in its control's name ("Name, required").
- `Grid.typed` lasts only for its frame: copy it to keep it.
- `selection` with `groups` panics, with a message saying so, instead of crashing when a group folds.

### Fixed

- A click on the pager gives it the keyboard. The pager, sidebar, splitter and a clickable bar list consume the keys they act on, so an app's own Enter or arrows don't fire as well.
- The sidebar's keys start at its first row when nothing is selected, and go back to the selected row when their own row is gone, instead of skipping the first row.
- A donut or gauge with no room no longer asks for a frame every frame.
- An interactive `line` with a short history no longer stops on empty slots.
- The grid: a heading's chevron follows `scale`; a double click on a heading folds it once; with `max_rows`, the selection and `jump` stay among the rows shown; sketched rows take cards' gap; an empty loading label isn't announced; `check` says what is wrong with a `scale` or row height of 0 or a `count` that isn't `groups.count()`.
- Meter zones keep their segments one width when they don't divide evenly; a meter with no value says nothing, not "0%".
- The swatches show where the keys start when the chosen index is past the colors; a form link keeps its keyboard when a row appears above it; `bars` on a fixed scale don't ask for frames as their data changes; a box's measured size is kept by the box.

### New

- Screen readers: an interactive chart is adjustable, so swipes step through its slots; grid column titles and sidebar group headings are headers; no fixed English (`ascending_text`, `descending_text`, `sort_hint_text` on the grid, `previous_text`, `next_text`, `page_text` on the pager, `chart_text` on interactive charts, `required_text` on the form).
- `meter` and `gauge` take `min` and `max`. `trend` takes `axis`, `start_text`, `end_text`, and `interactive` with `tips`. `Line.reading` gives a series' reading in a slot. `stat` takes `scale`, and its history a scale and a ramp. A legend's items take a `shape`.
- `splitter` takes `stacked`, `default` (a double click goes back to it), `big_step` (with Shift) and `disabled`; `swatches` take `disabled`, a `label`, and Up and Down. A sidebar with no rows and swatches with no colors don't take Tab.
- `flow` takes `fill`. Typing moves a sidebar's keys to the row it begins. A bar list item's `key` keeps its focus as the list re-sorts.
- Sidebar labels and form link values cut short show whole in a tooltip. Every control's focus ring looks the same.
- `FormAlign` and `SplitterPane` name the form's alignments and the splitter's pane. The legend's chip is `legendSwatch`.
- `GridGroups` costs what its groups do, not its rows.

### Grid groups, richer charts and sidebar branches

- `grid` groups that fold (`groups`, with `GridGroups`): headings with a chevron, a title and a detail, or the title in the first cell with the group's totals in the others; rows stepped in a level, groups in groups, and a group of one shown without its heading if wanted. A click folds or opens a group and its rows fade in; Left, Right, Enter and Space fold, open and move between a heading and its rows. The selection stays on its row as groups above it fold, and goes to its heading when folded away. A screen reader hears a heading with its detail and whether it is open.
- `grid` `loading`, told apart from empty: with no rows yet, a spinner, a label and a progress bar over sketched rows; with rows in, a thin progress line under the titles. A screen reader hears the label as loading starts.
- `grid` columns hide by the grid's own width (`min_grid_width`), so a pane beside the grid can make room.
- `grid` rows of two lines (`lines`, `twoLines`), rows as cards (`rows = .cards`), no titles (`header = false`), and a status on a row's edge (`row.status`).
- `grid` reports Backspace or Cmd+Up (`back`) and Escape (`escaped`) while it has the keyboard.
- `grid` can be shorter than its rows in a column that grows, without the caller setting its minimum height.
- The gallery has a Grouped view under Grid: pull requests in groups that fold, as cards or rows of two lines, reloading with sketched rows and loading more with a line under the titles. The file grid shows the line while its pages arrive.
- `bars` in units (`units`, `min`, `max`, `fixed_max`), on a scale that rises to the tallest bar unless fixed, with room below zero for a `min` under it; a history shorter than the slots at the right (`readings`, `slot.reading`), only its slots pointed at; and an `axis` with the value lines' labels in a gutter, overlapping ones left out, and `start_text` and `end_text` under the chart. `line` takes the same axis and texts.
- `barList` rows can lead with an `icon` or a `badge`, end with a `detail`, and color their figure; the list takes `min`, a `ramp`, `track`, `glow`, `bar_radius`, and `style = .meter` for levels read in steps.
- `stat` takes a `unit`, a `detail` line and `loading`, a spinner in place of the figure; `statButton` is a stat that can be clicked, with the pointer or the keys.
- `legend` can fit its items (`width = .fit`); `legendSwatch` draws a legend's swatch on its own, as a square, a dot or a line.
- `meter` without gaps rounds only its ends, and `zones` label runs of its segments.
- The gallery's Every chart shows each of these, and its Monitor uses units, axes and times under its charts. The Parts page no longer shows the histories too.
- `sidebar` branches (`branch`): a row with rows under it, to any depth, as an option. A branch has an item's icon, label and count, can be chosen and selected, and folds by the chevron at its end; its rows are indented a step, and ease open and closed as a group's do. A click on the chevron folds or opens it, and a click elsewhere chooses it and opens it if folded. Folded with the selected row in it, it shows in the selection's tint. Left and Right fold and open branches and move between a branch and its rows, at each level, as a tree's keys do. A screen reader hears a branch as a row, with its count and whether it is open. Groups and headings inside a branch are indented with it. With `null` for `open`, a branch is fixed: always open, without a chevron, for a tree that doesn't fold. A sidebar without branches looks and behaves as it did.
- The gallery puts the charts of histories and of parts under Every chart, a branch, and has a Sidebar view: the sidebar's options in a form, which the gallery's own sidebar takes as they change, fixed branches among them.

## 0.6.0

- `form`, a new control: rows with a label beside a control (`row`) or a value (`property`), the labels in one column as wide as the widest, so what follows lines up. Rows are the kit's controls' height for the form's `size`; a row can have a hint or an error under its control and mark its label as required, as the kit's `field`; `heading` heads the rows after it, with a description under its title and a status color if wanted; `foldingHeading` folds its rows, eased; `grouped` puts each heading's rows in a card under it; `control_align = .end` puts controls at the rows' ends; `link` is a row that leads somewhere; `note` says more under a section; and `row_lines` draws lines between rows. A row's label names its control to a screen reader. A row can say more in a tooltip on an ⓘ (`info`) and be dimmed (`disabled`); a property's value can be selectable, or kept to a line with the whole in a tooltip; and with `stack_below`, a narrow form puts its labels above their controls. A screen reader hears a property as one.
- `swatches`, a new control: a row of round colors to pick one from, by click or with Left, Right, Home and End once it has the keyboard, each named in a tooltip and to a screen reader as a radio button.
- `gauge`, a new chart: a ring of ticks lit up to a value, in one color or a ramp's, with a figure and a caption in its middle. It eases to a new value, and its ticks keep within its box at any size.
- `flow`, a new control: cells of one width, as many to a row as fit the parent's width, wrapping onto more rows as the window narrows.
- `stat` takes `value_color`, for a figure whose color says how something stands.
- Charts, flows and legends that measure their box ask for the frame that lays it out, instead of waiting for something else to draw one; a donut and a gauge draw in it as soon as they have a size.
- `sidebar` no longer crashes when what its rows draw, such as a row's tooltip, makes enough new state to move nanoui's store while the sidebar is open: it looks its state up when it needs it, as the grid does.

## 0.5.1

- Pins nanoui 0.13.0; an app using these controls pins the same release.

## 0.5.0

- `sidebar`, a new control: rows to pick what a window shows, with an icon, a label and a count, under headings and in groups that fold. The selected row is named by a key the caller keeps. The selection slides from row to row, rows ease into a hover, and groups open and close as the kit's do. It takes the keyboard as the grid does: Up, Down, Home and End move between rows and group headings, Left and Right fold and open groups, and the keys choose as they go or, with `choose_on_enter`, on Enter or Space. A screen reader hears each row, the selected one selected, and whether a group is open.
- `sidebar` rows can be shown as icons only (`icons_only`), their labels in tooltips, for a sidebar narrowed to a strip; be `disabled`; report a right-click (`secondary_clicked`) for a menu; and show a count as a pill (`count_style = .pill`).
- `splitter`, a new control: a handle between two panes that resizes one of them, by dragging within `min` and `max` or with Left, Right, Home and End, heard by a screen reader as a splitter it can step.
- Charts, new controls for figures that change, which nanoui's kit only shows one at a time (`progress`, `ring`):
  - `trend`: a history drawn as bars, right-aligned in its slots, scaled to its peak, the older bars fainter, in one color or by a ramp.
  - `line`: histories drawn as lines with `ui.canvas`, each filled under as an area if wanted; a reading that is not a number breaks its line.
  - `bars`: a row of slots for any bar chart, built with `next` as the grid's rows, each a bar of colored parts (`slot.bar`, `BarPart`), up from zero or, with room `below` it, down.
  - `breakdown`: a bar across in parts: a total by kind, the whole bar by source (`whole`), or a level that can glow.
  - `donut`: a ring of parts with a figure and a caption in its middle, drawn with `ui.canvas`.
  - `barList`: rows of a label, a bar and a figure, scaled to the largest, which can be clicked, or reached with Tab and clicked with Enter.
  - `meter`: a row of segments lit up to a value, in one color or by a ramp, that can glow; without gaps, a strip of colors in steps without seams.
  - `stat`: a figure in a tile, with how it changed (a kit tag colored by its status) and a trend of its history.
  - `legend`: what a chart's colors stand for, running on to new lines where its width ends, with a detail after a label (`itemDetail`) and text at the end (`trailing`).
- What the charts share:
  - Widths and heights are `ui.Length`, as `kit.progress`'s, colors come from the theme, and a `ramp` is a list of colors blended between (`rampColor`).
  - Histories can be kept in a ring, read from their oldest reading with `head`, and scaled from `min` to `max` or to their peak above it (`fixed_max` keeps the top).
  - `value_lines` draws lines across at values, with labels.
  - `interactive` bars and lines follow the pointer and take the keyboard (Left, Right, Home, End): `current` is the slot pointed at, and `tooltip` says what it shows, there and to a screen reader.
  - A chart with a `label` is one image to a screen reader, with its `value_text`; without one, it is left out as a decoration.
  - `breakdown`, `donut` and `meter` ease to new values, as the kit's progress bar does.
- The example is a gallery (`zig build example`): the library's `sidebar` picks the grid of files, a live system monitor of charts or a page of every chart. A `splitter` resizes the sidebar, which shows only its icons when dragged narrow, and a right-click on a row opens a menu.

## 0.4.0

- `pager` is made of the kit's buttons, as `kit.pagination` is: they ease on hover, give under a press, and fade when disabled. Screen readers still name each button.
- `pager` keeps its width from page to page, so its arrows stay under the pointer: it always shows as many numbers and ellipses, each as wide as the widest number. Near an end, it numbers more pages where an ellipsis would be.
- `pager` takes `size`, a `kit.Size` as the kit's buttons do, in place of `scale`.
- `grid` options renamed, to say what they are: `rows` is `max_rows`, `multi` is `selection`, `rule` is `header_line`, and `title` (the titles' look) is `title_style`. `Grid.shows` is `isShown`.
- `grid` columns can sit in the center: `GridColumn.alignment = .center` centers a column's cells and its title.
- `Grid` lists the fields callers read (`first`, `last`, `sorted`, `typed`) first, apart from its own.
- `grid` takes the keyboard by focus, as the pager and text fields do: a click in it or Tab gives it the keyboard, and `c.focusNext` before `grid` does at the start. Its keys (arrows, Page Up and Down, Home, End, Enter, Cmd+A and typing) are its only while it has the keyboard, so two grids in a window, or a grid and a search field, no longer take the same keys. `Grid.focused` says it has it, and the selection is grey while it doesn't. A grid needs `selected` to take the keyboard.
- `pager` returns true when it moves a page past the last back to the last, as when a search leaves fewer pages, so a caller that loads a page on a change loads it.

## 0.3.0

- `pager`, a new control: numbered pages, "‹ 1 … 9 10 11 … 20 ›", with the page kept by the caller, clicked or moved with Left, Right, Home and End.
- `grid` jumps to a row as you type: `typed` is the text typed while the grid has the keyboard (a pause of a second starts it afresh), the caller finds the first row it begins, and `jump` selects that row and scrolls to it.
- `grid` columns fit their contents: a double click on the edge between two titles fits the column it resizes to its widest title or cell in view.
- `grid` columns move: with `order`, kept by the caller, dragging a title moves its column; cells keep their column numbers.
- `grid` columns scroll sideways: with `scroll_x`, columns that don't fit keep their widths and scroll with the wheel's or trackpad's sideways scroll or a bar under the rows, and `freeze_first` keeps the first in place.
- `grid` draws lines: `row_lines` between rows, which then meet them square, and `column_lines` down the gaps between columns, through the titles. A frozen column has a line at its edge while the others are scrolled.
- `grid` shows a cut-off cell's whole text in a tooltip when the pointer rests on it (`tooltips`, on by default).
- `grid` rows drag out: with `drag_rows`, a row held and moved reports `Row.drag_started`, and `dragOut` drags text out of the window for the selected rows. nanoui drags out on macOS so far.
- Fixed: `grid` kept a pointer to its state, where Shift-selection starts, across the building of its rows. When widget state made meanwhile (a cell's, the column edges') grew nanoui's store of it, the grid wrote to freed memory: a crash in a debug build. It now copies its state in at the start of a frame and writes it back in `end`.

## 0.2.0

- `grid` selects: with `selected`, a click selects a row and it is drawn highlighted. Up, Down, Page Up, Page Down, Home and End move the selection while nothing else has the keyboard, scrolling it into view, and Enter or a double click opens it. `Row` says whether a row is `selected` and `opened`.
- `grid` selects several rows: with `multi` too, Cmd-click (Ctrl-click) adds or takes away a row, Shift-click and Shift with the keys select a run, and Cmd+A (Ctrl+A) selects them all.
- `Row.secondary_clicked` is a right-click on a row, for a context menu; it selects the row unless it is already selected.
- Screen readers hear a `grid`'s rows as rows, with the selected ones marked, and its sortable titles as buttons that say how the rows are sorted.
- `grid` columns without a `width` share the room left by their `flex`, and never get narrower than their `min_width`.
- `grid` columns resize: with `widths`, kept by the caller, dragging the edge between two titles resizes the column on its left if it has a width, else the one on its right.
- `grid` says which rows are in view (`first`, `last`), for apps that load rows as they scroll, and `scroll_to` brings a row into view.
- `grid` shows `empty` text under its titles when it has no rows.
- `grid` makes tables to read: with `clickable = false`, its rows take no clicks, don't light up and show no pointing hand.
- A scrolling `grid`'s scrollbar can be dragged and its track clicked: its rows stop short of the bar, which a row under it took the press from. The titles keep in line with them.
- `grid` fails the same way in every build when it is used wrongly: `cell()` on a hidden column, `hidden` or `widths` without one entry a column, or `multi` without one flag a row or without `selected`, panics.
- An example app, `examples/grid`, run with `zig build example`.
- Snapshot tests compare the grid's drawings, in light and dark, with the PNGs in `tests/snapshots` (`zig build test-snapshots`).
- Pushing a version tag creates the GitHub release, with the version's section of this changelog as its notes.

## 0.1.0

- Initial version, with the `grid` control.
