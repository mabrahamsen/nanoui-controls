[nanoui-controls](../README.md) › Docs

# Docs

A page for each control, or family of controls, and for what they all share: how each is used, its options, its keys and what a screen reader hears. The API reference, built from the doc comments, is `zig build docs`, into `zig-out/docs`.

## What the controls share

- [The theme](theme.md): the colors the controls take from the window's theme, and the names for a size and a status.
- [The keyboard's ring](keyboard.md): when a control's ring shows, and where a click leaves the keyboard.
- [The app's shape](shape.md): how round the corners the controls choose themselves are, and how strongly they glow.
- [Surface](surface.md): the look of a box a control draws itself in, kept as a preset.
- [format](format.md): figures as people read them, sizes, rates, spans and days.
- [Controls of your own](custom.md): the parts the controls are built with, in `controls.custom`.

## Controls

- [grid](grid.md)
- [pager](pager.md)
- [sidebar](sidebar.md)
- [splitter](splitter.md)
- [form](form.md)
- [swatches](swatches.md)
- [flow](flow.md)
- [pill](pill.md)
- [caption](caption.md)
- [panel](panel.md)
- [callout](callout.md)
- [notice](notice.md)
- [Choices](choices.md): [segmented](choices.md#segmented), [cardChoice](choices.md#cardchoice) and [tabStrip](choices.md#tabstrip)
- [checkbox and toggle](checkbox.md)
- [Buttons, hints and loading](buttons.md): [button](buttons.md#button), [hint](buttons.md#hint), and [spinner, progress and placeholder](buttons.md#spinner-progress-and-placeholder)
- [toasts](toasts.md)
- [Chips](chips.md): [chipInput](chips.md#chipinput) and [chip](chips.md#chip)
- [iconTile](icon_tile.md)
- [header](header.md)
- [inputBox](input_box.md)
- [editableText](editable_text.md)
- [commandPalette](command_palette.md)
- [Charts](charts.md), and what they share: [trend](charts.md#trend), [line](charts.md#line), [bars](charts.md#bars), [breakdown](charts.md#breakdown), [donut](charts.md#donut), [barList](charts.md#barlist), [meter](charts.md#meter), [gauge](charts.md#gauge), [stat](charts.md#stat) and [legend](charts.md#legend)

## The gallery

- [The gallery](gallery.md): what each of its views shows.
