[nanoui-controls](../README.md) › [Docs](README.md)

# Charts

The charts draw what the caller keeps, a history or a few figures. What they share:

- **Sizes:** `width` and `height` are a `ui.Length`, as `progress`'s width is. `.fill`, the default width, takes the parent's width, or in a row the room the rest leaves, so a chart sits beside a label as is. A bar across (`breakdown`, `meter`, a bar list's bars) takes its `height` as a `ui.Length` too, in points before `scale` for most. Round charts (`donut`, `gauge`) take a `diameter`, as `size` is a `Size` wherever a chart has one.
- **Colors** come from the theme: bars and lines in its accent, tracks as the controls' progress bar's, legend labels muted. A `ramp` is a list of colors from the bottom to the top (or the first segment to the last), blended between, such as cool to hot; `rampColor` gives the color at a place on one, for a legend or a label in the same color.
- **Histories** (`trend`, `line`, `stat`) are oldest first. One kept in a ring, where a new reading takes the oldest's place, is read from its oldest reading with `head`, without copying it. With fewer readings than slots, they sit on the right.
- **Scale:** every chart with a scale (`trend`, `line`, `bars` with `units`, `barList`) takes it the same way. `min` is the value at the bottom and `max` at the top, unless the data goes higher: then the top rises to it, so a quiet history doesn't fill the chart and a loud one isn't cut off. `fixed_max` keeps the top at `max`, and a null `max` takes the data's largest. `meter` and `gauge` take a `min` and `max` too, for a value in its own units. By default, a history's `max` (`trend`, `line`, a stat's `history_max`) is 1 and rises with the readings, `bars`' and `barList`'s is the largest value, and `meter`'s and `gauge`'s is a fixed 1.
- **Lines at values:** `value_lines` (`ValueLine`) draws lines across at values, such as half or a limit, with a label each, behind the bars or lines.
- **Ticks:** `ticks` on `trend`, `line` and `bars` is the most lines to draw across at round values, steps of 1, 2, 2.5 or 5 times a power of ten, each labelled with its figure, faint in the theme's muted color, so a scale that rises with its data can be read. The step is the smallest that fits that many from `min` to the top; from below zero, they run through zero. A top that rises grows on to the next step, so the top line has a label (42 in steps of 10 grows to 50); with `fixed_max`, the top stays at `max` and the steps are found inside it. Labels take the fewest decimals that tell the steps apart ("0.25", "1,250"), followed by `tick_units` ("50 ms", or "50%" right after a figure). With an `axis`, they sit in it as the value lines' labels do; without one, at the lines' start, above each line or, at the top, under it. Value lines are drawn over them, a tick at a value line's value isn't drawn, and a tick's label that would overlap a value line's or another tick's is left out. 0, the default, draws none.
- For **byte scales**, set `tick_figure = .size` to give `line`, `trend` or `bars` (with `units = true`) values in bytes. The top after rounding sets one decimal unit for the whole scale, as in `format.size`. A peak of 980 MB with five ticks gives 0, 0.25 GB, 0.5 GB, 0.75 GB and 1 GB. A screen reader hears “0 to 1 GB”. This ignores `tick_units`. The default `TickFigure` is `.number`. With a large `min` such as 1 GB and no `max`, bars still take their scale from the tallest bar.
- **The scale in the result:** `Bars` and `Line` have `top` and `bottom`, and `trend` returns a `Trend` with the two: the values at the chart's top and bottom this frame, after the top rose or grew to a tick. Show the scale elsewhere with them ("peak 42 ms"), or place a value line at the top the next frame.
- With **`interactive = true`**, `bars`, `line` and `trend` follow the pointer. On a line the nearest slot wins. A click or Tab gives the chart the keyboard. Left and Right step one reading, Shift+Left and Shift+Right step ten, and Home and End go to the ends. With no point marked, Left and Right land on the newest. These keys stop at the ends and the chart takes them even there. Escape clears the current point. With no point marked, Escape reaches the surrounding dialog. Tab skips an empty chart.
- On `bars` and `line`, **`current_slot`** counts from the left. Call `tooltip` with the reading to show it by the point. A screen reader can swipe up or down to step through readings and hear each one. Resting the pointer on another control shows that control's tooltip while the keyboard's point stays marked.
- A `line` or `trend` skips gaps with the keys and a screen reader. Pointing at a gap gives no reading. A slot counts when any series has a finite reading there. With no such slot, the chart keeps its name and `value_text` for a screen reader and offers no step.
- **Screen readers:** with a `label` ("CPU history"), a chart is one image, and its `value_text` ("62 °C, peak 81 °C") is what it shows; a meter and a gauge say their value, as a percentage on a range of 0 to 1 and as a figure on any other ("65"), unless given one ("65 °C"). Without a label, a chart is a decoration and is left out, unless it is interactive: then it is called its `chart_text` ("Chart"), so give it a label. A chart with `ticks` says its scale once as its hint ("0 to 50 ms"). Adjustable charts take no hint, so include the scale in `value_text` if it matters.
- **Motion:** `breakdown`, `donut`, `gauge` and `meter` ease to new values, as the controls' progress bar does, unless the system asks for reduced motion.
- **Bad figures:** a part that is negative (where there is no room below zero) or not a number counts as nothing, a reading that is not a number or is infinite leaves its slot empty or breaks its line, and parts that add up to more than their bar are squeezed to fit. `gap = 0` means no gap and no seams on every chart that has one.
- **`scale`** multiplies a chart's lengths for apps that zoom their layout with `c.setZoom`, as the grid's does: the type scale has no sizes for charts. Without an axis, the room for a value line's or a tick's label over its line follows it, and a bar list's icons and rows' corners do too. Charts with text (`legend`, `barList`, `stat`) take a `size` for it.

## Keeping a point on a live chart

Give an interactive chart `keys` and `chosen` to follow a reading as new ones arrive. Keep `chosen` as a `?i64` in the app and pass its address. Each key identifies a reading, for example its timestamp. Supply keys oldest first, even when the values are in a ring. The last key goes with the rightmost slot. Empty slots and slots without keys are skipped. Without `chosen` the chart keeps its own slot.

The pointer, the keys and a screen reader's swipes all set `chosen`. A pointer choice clears when the pointer leaves. A keyboard choice stays until Escape, another choice or the reading leaving the chart that chose it.

Pass the same `chosen` pointer to several charts to mark the same reading on each. A line marks the point with dots and a vertical line. Bars and trends tint the chosen slot. A chart missing that key marks nothing and leaves the choice alone. Moving off one chart leaves a later choice by another intact. Only the chart with the keyboard or the one receiving a swipe speaks the reading.

## trend

A history drawn as bars, right-aligned in `capacity` slots, scaled to its peak, the older bars fainter. A compact chart for a row or a tile, which can be pointed at too, with `interactive` and its `tips`.

```zig
_ = controls.trend(c, temps, .{ .capacity = 60, .min = 20, .max = 110, .label = "Temperature", .value_text = "62 °C" });
const scale = controls.trend(c, ping, .{ .capacity = 60, .max = 10, .ticks = 4, .tick_units = "ms", .axis = .end, .label = "Ping" });
ui.text(c, c.print("up to {d:.0} ms", .{scale.top}), .{});
```

- It returns a `Trend`, its `top` and `bottom` this frame; a call that doesn't want them ignores it with `_ =`.
- `color` colors every bar, or `ramp` each by its height.
- `baseline` keeps a reading at `min` showing as a line, and `fade` is the oldest bar's opacity, rising to 1 at the newest (null for none).
- With more readings than slots, it shows the newest, scaled to them.
- It is drawn with `bars`, so it takes their `ticks`, `tick_figure` and `tick_units`, `axis`, `start_text` and `end_text`, and `interactive` with `tips`, one a reading shown, oldest first, said in a tooltip and to a screen reader. Its ticks are round values in its own units, from a `min` above zero too.

## line

One or more histories (`LineSeries`) drawn as lines across `capacity` places, each filled under as an area with `area`, its opacity. A reading that is not a number breaks its line. It is drawn with `ui.canvas`, and ends with `end`, after a tooltip if one is wanted.

```zig
var l = controls.line(c, &.{
    .{ .values = read, .head = read_head, .area = 0.15 },
    .{ .values = write, .head = write_head, .color = t.success },
}, .{ .capacity = 60, .max = 40, .interactive = true, .label = "Network traffic" });
if (l.current_slot) |i| if (l.reading(0, i)) |r| l.tooltip(c.print("read {d:.1} MB/s", .{r}));
l.end();
```

- With `interactive`, the current reading is marked by a line down through it and a dot on each series; with a history shorter than the chart, only slots with a reading are stopped on. `l.reading(series, slot)` is a series' reading in a slot, ring or not.
- `line_width` is the lines' width.
- `ticks`, `tick_figure` and `tick_units`, as `bars` takes them; `l.top` and `l.bottom` are its scale this frame.
- `axis`, `start_text` and `end_text`, as `bars` takes them: the value lines' and the ticks' labels beside the chart, and times under it.

### Styling a plot

`Line.plot` and `Bars.plot` are the open `ui.Div` inside the axes. Set the fill, corners, clipping and border on the plot. The keyboard ring replaces the border while it shows. The chart's `end` closes the plot. Draw in it before the first `next` on bars or before `end` on a line. An absolute box keeps the slots in place.

Here the empty chart shows a message in the middle and gives a screen reader the same words.

```zig
const empty = if (sizes.len == 0) "No readings yet" else "";
var l = controls.line(c, &.{.{ .values = sizes }}, .{
    .capacity = 60,
    .ticks = if (sizes.len == 0) 0 else 5,
    .tick_figure = .size,
    .label = "Disk usage",
    .value_text = empty,
});
_ = l.plot.bg(t.surface).rounded(6).clip().border(t.border);
if (empty.len > 0) {
    const overlay = ui.div(c).absolute().sizeFull().center();
    ui.text(c, empty, .{ .color = t.muted });
    overlay.end();
}
l.end();
```

## bars

A row of `count` slots, built with `next` and `end` as the grid's rows are. `slot.bar` draws a bar of parts (`BarPart`, a `value` and a `color`) in a slot, each `value` of the slot's height; a slot can be left empty, and its `box` styled.

```zig
var b = controls.bars(c, .{ .count = 60, .height = .{ .px = 64 }, .interactive = true, .label = "Disk" });
while (b.next()) |slot| slot.bar(&.{
    .{ .value = read[slot.index], .color = t.primary },
    .{ .value = write[slot.index], .color = t.success },
});
if (b.current_slot) |i| b.tooltip(c.print("{d:.1} MB/s", .{read[i] + write[i]}));
b.end();
```

- Parts stack up from zero, the first nearest it. With room `below` zero (a share of the height), negative parts go down from it: a loss, a change down.
- **Units:** with `units`, parts are values on a scale from `min` to `max` (a bar of 40 on a scale of 0 to 100 is 40% of the height), and value lines are placed on it. Unless `fixed_max`, the top rises to the tallest bar, so none is cut off, and a null `max` takes it. A `min` below zero leaves room for negative parts at the same scale; one above zero starts the bars there, as a temperature from 20 does.
- **Ticks:** with `ticks`, lines at round values on the scale, labelled with their figures and `tick_units`, the top growing to the next of them unless `fixed_max` (see what the charts share, above). `b.top` and `b.bottom` are the scale this frame: in units, or without them, shares of the height.
- **A short history:** with `readings`, fewer readings than slots sit at the right, the newest last. `next` gives only their slots, `slot.reading` is the reading in each, and with `interactive`, only they can be pointed at or stepped through, and `current_reading` is the reading in `current_slot`, numbered from the oldest: with 3 readings in 5 slots, slot 2 is reading 0; with 8 readings in 5 slots, slot 0 is reading 3. With more readings than slots, the newest show, as `trend` and `line` show them; `slot.reading` still numbers them from the oldest.
- **An axis:** `axis = .start` or `.end` puts the value lines' labels in a gutter beside the chart, level with their lines, leaving out one that would overlap the one above it, and then the ticks' labels where they overlap none of them; `start_text` and `end_text` go under the chart at its ends ("−60 s", "now").
- `gap` is the room between slots, a hairline of one point by default.
- `baseline` is the shortest bar, as a share of the height: a bar shorter than it is drawn that tall, so a reading of zero still shows as a line in its first part's color. `fade` is the leftmost slot's opacity, rising to 1 at the rightmost, for a history whose older bars are fainter.
- What is drawn before the first `next` (absolute) sits behind the bars.

## breakdown

A bar across, broken down into parts from the left.

```zig
controls.breakdown(c, &.{
    .{ .value = app / total, .color = t.primary },
    .{ .value = wired / total, .color = t.warning },
}, .{ .label = "Memory", .value_text = "15 of 24 GB" });
```

- By default each part is `value` of the bar (0 to 1), and what they leave shows the track.
- With `whole`, the parts are the whole bar, each its share of their sum: traffic by source, say.
- One part with a `part_radius` and a `glow` is a level against a maximum, such as a fan's speed.
- `height` (a `ui.Length`), `radius` (null rounds the ends), `gap` (a hairline by default; 0 for none) and `track`. The gaps are only between parts: short of full, the parts end at their values, the rest of the track after them.

## donut

A ring of parts, clockwise from the top, with a figure (`text`) and a word under it (`caption`) in its middle. Its parts take a share of the ring as a breakdown's do, `whole` included. It is drawn with `ui.canvas`.

```zig
controls.donut(c, &parts, .{ .diameter = 104, .text = "56%", .caption = "used", .label = "Memory", .value_text = "56% used" });
```

- `diameter` is its width across, `thickness` the ring's, and `gap` the room between parts.

## barList

Rows (`BarListItem`) of a label, a bar across and a figure (`value_text`), the bars scaled to the largest value or to `max`. With `clickable`, rows light up under the pointer and take the keyboard as buttons do (Tab, then Enter), and it returns the row clicked.

```zig
if (controls.barList(c, &folders, .{ .clickable = true })) |i| open(folders[i]);
```

- `label_width` and `value_width` are the columns either side of the bars, and `bar_height` the bars' height; a label or a detail too long for its column is cut short and shows whole in a tooltip. The bars scale to `max`, rising to the largest item unless `fixed_max`; a null `max` takes the largest.
- An item's `key` keeps its row's keyboard focus and easing on it as the list re-sorts. A clickable row takes Enter or Space.
- A screen reader hears the rows as a list, named by `label` ("Folders"), each row in it.
- **Richer rows:** an item can lead with an `icon`, in a slot of its own so labels line up, in its `icon_color`, or a `badge` ("P", "GPU"), a boxed `pill` in `badge_color` or a readable shade of the row's color on its tint; end with a muted `detail` after its figure ("max 94"), in a `detail_width` column; and color and weigh its figure (`value_color`, `value_weight`). A screen reader hears the figure and the detail.
- **Levels:** `min` starts the scale above zero (a temperature from 20); `ramp` colors each bar by its level, `track`, `glow` and `bar_radius` (null rounds the ends of the bar and its level) style them, and `style = .meter` draws each row's bar as a meter of `segments`, lit to its level.
- **Plain rows,** as a monitor draws its levels: `padded = false` takes the rows' content out to the list's edges, `text_size` sets the labels' size in points (the figures, details, badges and icons follow it), `show_labels = false` shows only the badges in the label column (the label still names its row to a screen reader), and `label_width = 0` leaves the column out.

## meter

A row of `segments`, like LEDs, lit up to a value between `min` and `max`, 0 and 1 unless set: segment `i` of `n` lights when its middle, `(i + 0.5) / n` of the way, is at most the value.

```zig
controls.meter(c, load, .{ .ramp = &heat, .glow = 0.6, .label = "CPU load" });
controls.meter(c, 1, .{ .ramp = &hues, .gap = 0, .radius = 0, .segments = 48 }); // a strip of the hues
```

- Lit segments take `color`, or `ramp` by their place, and `glow` in it; unlit ones are the `track`.
- With a `gap` of 0, lit all the way, it is a strip of colors in steps, for the gradients nanoui can't fill, such as under a slider. Its segments overlap by a point, so no seams show, and a `radius` rounds only the strip's ends.
- `zones` labels equal runs of the segments, one a run ("<20", "<40", "80+"), with a wider `zone_gap` between runs: a scale in bands.
- `min` and `max` take a value in its own units (a temperature from 20 to 110). `height` is a `ui.Length`, and a null `radius` rounds the segments' ends.
- A screen reader hears its value as a percentage on a range of 0 to 1, and as a figure on any other ("65"), unless given a `value_text` ("65 °C").
- A value that isn't a number (NaN) is a reading not known: no segment is lit, at once, as a gauge shows none, and a screen reader hears nothing for it.

## gauge

A ring of ticks from the bottom left round to the bottom right, lit up to a value between `min` and `max`, 0 and 1 unless set, with a figure (`text`) and a word under it (`caption`) in its middle, as the donut has. It is drawn with `ui.canvas`.

```zig
controls.gauge(c, score, .{ .ramp = &strength, .text = "B", .caption = "62 bits", .label = "Strength" });
```

- Lit ticks take `color`, or `ramp` by their place, with a `glow` behind them (null is 0.16 in the app's shape, 0 none); unlit ones are the `track`. The figure is in the value's color, in a shade that reads as text.
- `diameter` is its width across and `ticks` how many; their length, width and glow keep in proportion to the diameter, within its box. `min` and `max` take a value in its own units. `inner_line` draws a thin circle inside them.
- A screen reader hears its value as a percentage on a range of 0 to 1, and as a figure on any other ("65"), unless given a `value_text` ("65 °C"), as a meter's.

## stat

A figure to read at a glance, in a tile: its label, the figure large, how it changed in a tag colored by its `change_status`, and a trend of its `history` under it.

```zig
controls.stat(c, "Requests", "12,480", .{ .change = "+8%", .change_status = .success, .history = per_minute });
```

- `size` (`.md` by default) sizes the figure at twice the type scale's text at that size. `card` is the tile's `Surface` (the theme's surface, border and radius by default), and `null` leaves it out.
- At `.xs` without a tile, it is a compact reading: the label a caption, and the figure a point over the type scale's text, for readings packed in rows with `flow`'s `stat`. `mono` writes the figure in the monospaced font.
- `value_status` colors the figure in a status's shade that reads as text, for one that says how something stands: without a tile, a reading such as "Thermal: Degraded" in the warning color. `value_color` goes over it, used as given. `text_size` sets the figure's size in points, over `size`'s.
- A label or detail too long for the stat's width is cut short and shows whole in a tooltip; with `wrap`, they wrap instead.
- A row of stats shares it, each `.fill` wide; with the row's `itemsStretch`, the tiles are one height.
- `unit` follows the figure, smaller and muted ("87" then "%"); `detail` is a muted line under it ("over the last hour"), which a screen reader hears after the figure; and `loading` shows a spinner in place of a figure not yet known, so it never reads as 0 (a screen reader hears `loading_text`). It means an answer on its way: set it only while a request is out, not when nothing was asked or when the request failed (show the failure instead). While it is on, the spinner asks for 10 frames a second (none under Reduce Motion), so one left on keeps an idle window drawing.
- `key` puts a dot before the label in the color of the series the stat reads in a chart beside it.
- `scale` multiplies its lengths, as the charts'. Its history takes a color and a scale as a trend does (`history_color`, `history_min`, `history_max`, `history_fixed_max`) and `history_ramp`.
- `statButton` draws a stat that can be clicked, to lead to more: it lightens under the pointer, takes the keyboard as a button does (Tab, then Enter or Space), is a button to a screen reader, and returns its `ui.Interaction`.

## legend

What a chart's colors stand for: a swatch and a label each, side by side, running on to a new line where the legend's width ends, as text wraps. nanoui breaks the lines as it lays out the frame, at the width the legend has in it; `lines` counts them as the last frame laid them out.

```zig
var l = controls.legend(c, .{});
l.item(t.primary, "App 9.6 GB");
l.itemDetail(t.warning, "Wired 2.7 GB", "▲4.2");
l.trailing("Free 10.5 GB");
l.end();
```

- `itemDetail` adds a detail after the label, a point smaller in the labels' color, such as a peak.
- An item wider than the legend has a line to itself, its label cut short with "…" to fit and its detail kept; it shows whole in a tooltip, and a screen reader hears it whole.
- `trailing` puts text at the end of the last line, such as what the items leave.
- A screen reader hears the items as a list, named by `label` ("Memory"), each item in it.
- `size` (`.xs` by default) sizes the labels and swatches, or `text_size` in points over it, `mono` lines up figures, and `color` is the labels' color. `gap` is the room between items, `row_gap` between lines.
- `shape` draws its items' swatches as squares, dots or lines, for a line chart's series.
- `width = .fit` makes it only as wide as its items, for a legend beside a chart's title; they still run on where the parent's width ends.
- `controls.legendSwatch(c, color, .{ .shape = .square | .dot | .line })` draws a legend's swatch on its own, sized by `size` or `text_size` as the legend's, in a chart's title, a table's cell or a tooltip.
