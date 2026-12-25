[nanoui-controls](../README.md) › [Docs](README.md)

# Choices

One choice out of a few or several: `segmented` and `tabStrip` among labels, `cardChoice` among what the app draws. Disabling an option or its whole group cancels a press on it, even if it is enabled again before release.

## segmented

One choice out of a few, as one bordered group, the chosen option filled with the accent: nanoui's `ui.segmented` with the keyboard, counts and icons. Each option is a `Choice`, which `tabStrip` takes too: a `label`, an `icon`, a `count` in a badge (or a spinner while it is `loading`, and in the danger color's tint with `alert`, its figure in a shade of it that reads at 4.5:1, as a plain badge's figure is in a shade of the muted text), `disabled`, and a `tooltip`. An option that alerts with no count, or a count of 0, has a dot in the danger color after its label instead, 6 points across times `scale`; on the chosen segment, whose accent would hide a danger-colored dot, it is the accent's text color.

```zig
const ranges = [_]controls.Choice{ .{ .label = "Today" }, .{ .label = "Week", .count = 12 } };
if (controls.segmented(c, &ranges, &range, .{ .label = "Range" })) refilter();
```

- It returns true when a click or a key changed the choice, which shows in the frame it is made in.
- It is one stop for Tab. The arrows, Home and End choose, passing disabled options; the keys it moves by are used up even at an end, and are its own when nanoui offers them first as shortcuts. Enter is the app's. A click chooses and gives it the keyboard; its ring shows as `setFocusRingShows` says.
- It returns true when a click or a key changed `index`, or when an index past the last option moved to the last that can be chosen. Disabled, or with no option that can be chosen, it leaves `index` as it is, wherever it points, Tab passes it by, and it returns false. The same holds for `tabStrip` and `cardChoice`.
- A screen reader hears each option as a radio button, with its count or `loading_text` as its value, then `alert_text` ("alert") if it alerts ("3, alert", or "alert" on its own), and the group's `label` after it, then the option's `tooltip` if it says more than its label ("Source, Needs a cloud account"). As Tab gives it the keyboard and as the arrows move, the chosen option is where a screen reader finds the keyboard, so it hears it.
- Where boxes before it come and go, give it a key with `ui.key` just before it, so it keeps the keyboard (see [the keyboard](keyboard.md)). This goes for `tabStrip` and `cardChoice` too.
- A `Choice`'s `loading` means its count is on its way: set it only while a request is out, not when nothing was asked or when the request failed. While it is on, the spinner asks for 10 frames a second (none under Reduce Motion), so one left on keeps an idle window drawing; this holds for `tabStrip`'s too.
- `segmentedOf` keeps the choice as a value of an enum, an option for each of its values in their order.
- It is one row as wide as its options, for a few short ones: it doesn't shrink or wrap, and in a narrower parent it runs past its edge. For more options, or long ones, a `tabStrip` scrolls.
- Each label takes the room it needs in semibold, chosen or not, so a change of choice moves nothing. `segmentedWidth(c, choices, opts)` is how wide it lays out, in points, before it is drawn and whichever option is chosen: its padding, icons, labels, dots and badges, measured by the same code that lays them out. A row of them that wraps decides with it where to break:

```zig
const w = controls.segmentedWidth(c, &ranges, .{ .label = "Range" });
if (x + w > room) newRow();
```

- `size` or `text_size`, `background` and `border`, `px` and `py`, `max_count` (past it, "999+"), `disabled` and `scale`. Its corners follow the tokens' `radius` and the app's shape.

## cardChoice

One choice out of several, as cards of one width that run on to new rows where the width ends, each card's content the app's: a theme's preview, a picture, lines of its own. `segmented` and `tabStrip` choose among labels; this among what the app draws.

```zig
var cc = controls.cardChoice(c, &names, &theme, .{ .cell_width = 132, .label = "Theme" });
while (cc.next()) |i| {
    preview(c, themes[i]);
    ui.text(c, names[i], .{ .size = 12, .weight = .semibold });
}
if (cc.end()) save();
```

- `index` is a `*usize`, or a `*?usize` for a choice that may be none. `next` opens each card, a column for its content, and returns its index; `end` returns true when a click or a key changed the choice, or a required index past the last card moved to the last that can be chosen. An optional index past the last card is none chosen, and stays as it is until a click or a key chooses, as `swatches` does. `isChosen(i)` says whether card `i` is the one.
- It is one stop for Tab, heard as radio buttons named by `labels`, with the group's `label` after each; the content isn't heard on its own. The card at the keys, the chosen one if available or the first enabled one even when the old index is past the end, is heard as Tab arrives and as the keys move. Left and Right choose the card before and after, Up and Down the one a row up or down, Home and End the first and the last, passing cards in `disabled_cards`; a click chooses a card and gives it the keyboard. The chosen card is tinted in the accent and outlined in it.
- It takes `labels` and `disabled_cards`, not `Choice`s. A card's content is the caller's, so a `Choice`'s icon, count, loading and alert would mean nothing on it.
- `cell_width` (160), `fill` to share each row's width, `gap` and `row_gap` (8), `card`, a `Surface` over its own look (the theme's surface and border, 8 points of padding, 6 between), `disabled` and `scale`.

## tabStrip

Tabs on a rule, each a name with a count in a badge, the chosen one in full text with an accent bar under it. It takes `Choice`s, as `segmented` does, and its keys and clicks are the same.

```zig
const tabs = [_]controls.Choice{ .{ .label = "Reviews", .count = 3 }, .{ .label = "Failed", .count = 1, .alert = true }, .{ .label = "Work", .loading = true } };
if (controls.tabStrip(c, &tabs, &tab, .{})) scrollToTop();
```

- A screen reader hears the tabs as a list, named by `label` ("Views"), and each as a tab in it, with its count or `loading_text` as its value, then `alert_text` if it alerts, and its `tooltip` as its hint if it says more than its label; the chosen tab as Tab arrives and as the arrows move.
- `tabStripOf` keeps the tab as an enum's value. `tabStripOpen` leaves the tabs' line open for a button at its end; its `end()` draws the rule and says whether the tab changed.
- Tabs too many for the strip scroll sideways, by the wheel (either way) and the trackpad, between chevrons at its ends that page through them; the chosen tab, by a click, the keys or the caller, is scrolled into view, and again as its place among the tabs or the strip's width changes (a window narrowed), while the wheel can still pan away from it; one wider than the strip, to its start. Tabs that fit have no chevrons. With a box of the caller's after the tabs that grows too (a spacer before a button), the chevrons go only once the strip has grown, or the tabs narrowed, since they last overflowed without them, so they don't come and go each frame.
- `size` or `text_size`, `max_count`, `disabled` and `scale`.
