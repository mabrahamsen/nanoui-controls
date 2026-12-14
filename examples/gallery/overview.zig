//! The gallery's first view: the library at a glance, a card for each
//! family of controls as the docs group them (Data, Charts, Input, Status,
//! Navigation and layout, Theme). Each card says what the family is for,
//! names its controls, shows a few of them at work (a trend, a segmented
//! choice, pills), and has a button for each of the family's views, which
//! opens it. The cards wrap in a flow as the window narrows; Tab reaches
//! each button, and Enter or Space opens its view.
const builtin = @import("builtin");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");

/// A view of the gallery's, by the key the sidebar knows it by.
const View = struct { key: []const u8, name: []const u8 };

/// What a family's card shows at work.
const Preview = enum { data, charts, input, status, layout, theme };

const Family = struct {
    name: []const u8,
    about: []const u8,
    icon: []const u8,
    /// The tile's color; neutral is the accent.
    status: controls.Status = .neutral,
    /// Off, the tile is plain, in the text's color.
    lit: bool = true,
    /// The controls it covers, by their names in the library.
    names: []const []const u8,
    views: []const View,
    preview: Preview,
};

const families = [_]Family{
    .{
        .name = "Data",
        .about = "Rows by the thousand, sorted, grouped and paged.",
        .icon = "square.grid.3x3",
        .status = .info,
        .names = &.{ "grid", "GridGroups", "pager" },
        .views = &.{ .{ .key = "grid", .name = "Grid" }, .{ .key = "grouped", .name = "Grouped" } },
        .preview = .data,
    },
    .{
        .name = "Charts",
        .about = "Histories, parts of a whole and levels, live or fixed.",
        .icon = "chart.bar.xaxis",
        .names = &.{ "stat", "trend", "line", "bars", "breakdown", "donut", "barList", "meter", "gauge", "legend" },
        .views = &.{ .{ .key = "monitor", .name = "Monitor" }, .{ .key = "every", .name = "Every chart" }, .{ .key = "histories", .name = "Histories" }, .{ .key = "parts", .name = "Parts" } },
        .preview = .charts,
    },
    .{
        .name = "Input",
        .about = "Settings in a form, choices, and text to type.",
        .icon = "slider.horizontal.3",
        .status = .success,
        .names = &.{ "form", "swatches", "segmented", "cardChoice", "tabStrip", "chip", "chipInput", "inputBox", "editableText", "button" },
        .views = &.{ .{ .key = "form", .name = "Form" }, .{ .key = "choices", .name = "Choices" }, .{ .key = "text", .name = "Text" } },
        .preview = .input,
    },
    .{
        .name = "Status",
        .about = "How things stand, and feedback as they change.",
        .icon = "checklist",
        .status = .warning,
        .names = &.{ "header", "pill", "iconTile", "caption", "panel", "callout", "notice", "toasts", "spinner", "progress", "placeholder", "hint" },
        .views = &.{ .{ .key = "status", .name = "Status" }, .{ .key = "feedback", .name = "Feedback" } },
        .preview = .status,
    },
    .{
        .name = "Navigation and layout",
        .about = "Picking a view, and arranging a window's parts.",
        .icon = "sidebar.left",
        .status = .danger,
        .names = &.{ "sidebar", "commandPalette", "splitter", "flow", "Surface", "pager" },
        .views = &.{ .{ .key = "sidebar", .name = "Sidebar" }, .{ .key = "layout", .name = "Layout" } },
        .preview = .layout,
    },
    .{
        .name = "Theme",
        .about = "Colors from the window's theme, and a shape of the app's.",
        .icon = "paintpalette",
        .lit = false,
        .names = &.{ "tokens", "Shape", "setShape", "setFocusRingShows" },
        .views = &.{.{ .key = "theme", .name = "Theme" }},
        .preview = .theme,
    },
};

/// A load that rises and falls, for the Charts card's trend.
const load = [_]f32{ 0.32, 0.4, 0.36, 0.52, 0.47, 0.61, 0.58, 0.74, 0.66, 0.81, 0.7, 0.62, 0.69, 0.55, 0.6, 0.72, 0.64, 0.78, 0.86, 0.71 };
/// Cool at the bottom, through amber, to hot at the top.
const heat = [_]ui.Color{ .hex(0x22d3ee), .hex(0xfbbf24), .hex(0xfb7185) };
const periods = [_]controls.Choice{ .{ .label = "Hour" }, .{ .label = "Day" }, .{ .label = "Week" } };

pub const Overview = struct {
    /// The Input card's choice, which it keeps.
    period: usize = 1,

    /// Frees what it owns: nothing.
    pub fn deinit(_: *Overview) void {}

    /// The overview; the key of the view a card's button opened, if one
    /// did.
    pub fn view(o: *Overview, c: *ui.Context) ?[]const u8 {
        const t = controls.custom.tokens(c);
        const p = page.open(c, "nanoui-controls", "Controls for nanoui apps, built on nanoui's core.");
        defer p.end();
        var chosen: ?[]const u8 = null;
        {
            var f = controls.flow(c, 236, .{ .gap = 14, .row_gap = 14, .fill = true });
            defer f.end();
            for (&families) |*fam| {
                // As tall as the tallest card in its row, so the rows line up.
                const cell = f.cell().hFull();
                defer cell.end();
                if (o.card(c, fam)) |key| chosen = key;
            }
        }
        const mac = builtin.os.tag.isDarwin();
        _ = controls.callout(c, if (mac)
            "⌘K opens the command palette, to go to any view or do anything by name. ⌘⇧L steps through the looks."
        else
            "Ctrl+K opens the command palette, to go to any view or do anything by name. Ctrl+Shift+L steps through the looks.", .{ .icon = "command", .text_color = t.muted });
        return chosen;
    }

    /// A family's card: its header, its controls by name, a few of them at
    /// work, and a button for each of its views.
    fn card(o: *Overview, c: *ui.Context, fam: *const Family) ?[]const u8 {
        const t = controls.custom.tokens(c);
        const box = controls.custom.surface(c, .{}, .{ .fill = t.surface, .border = t.border, .px = 16, .py = 16, .gap = 14 });
        defer box.end();
        c.node(box.index).style.height = .fill;
        {
            const h = controls.header(c, .{
                .icon = fam.icon,
                .title = fam.name,
                .status = fam.status,
                .tile = .{ .lit = fam.lit, .icon_color = t.foreground, .size = 34 },
                .size = .sm,
                .heading_level = 2,
            });
            h.end();
        }
        ui.text(c, fam.about, .{ .size = controls.custom.textSize(.sm), .color = t.muted, .wrap = true });
        {
            const well = ui.div(c).column().wFull().h(68).px(12).py(10).justifyCenter().rounded(controls.custom.corner(t.radius)).bg(t.background).border(t.border);
            defer well.end();
            o.preview(c, fam.preview);
        }
        {
            const tags = ui.div(c).row().wFull().wrapRows(5).gap(5);
            defer tags.end();
            for (fam.names) |n| controls.pill(c, n, .{ .mono = true, .color = t.muted, .tint_opacity = 0.06, .border_opacity = 0.25, .weight = .regular });
        }
        // The buttons at the foot, in a row whatever is above them.
        ui.spacer(c);
        var chosen: ?[]const u8 = null;
        {
            const links = ui.div(c).row().wFull().wrapRows(6).gap(6);
            defer links.end();
            for (fam.views) |v| {
                if (controls.button(c, v.name, .{ .size = .sm, .icon = "arrow.right", .label = c.print("Open {s}", .{v.name}) }).clicked) chosen = v.key;
            }
        }
        return chosen;
    }

    /// A few of the family's controls at work, small.
    fn preview(o: *Overview, c: *ui.Context, which: Preview) void {
        const t = controls.custom.tokens(c);
        switch (which) {
            .data => {
                const rows = [_][2][]const u8{ .{ "report-00412.pdf", "1.2 MB" }, .{ "photo-00087.png", "640 KB" } };
                const table = ui.div(c).column().wFull().gap(3);
                defer table.end();
                tableLine(c, "Name", "Size ↓", t.muted, .semibold);
                ui.div(c).wFull().h(1).bg(t.border).end();
                for (rows) |r| tableLine(c, r[0], r[1], t.foreground, .regular);
            },
            .charts => {
                const row = ui.div(c).row().wFull().itemsCenter().gap(12);
                defer row.end();
                _ = controls.trend(c, &load, .{ .capacity = load.len, .height = .{ .px = 40 }, .ramp = &heat, .fade = 0.4, .label = "Load" });
                controls.gauge(c, 0.71, .{ .diameter = 42, .ramp = &heat, .text = "71", .label = "Load" });
            },
            .input => {
                const row = ui.div(c).row().wFull().justifyCenter();
                defer row.end();
                _ = controls.segmented(c, &periods, &o.period, .{ .label = "Back up every" });
            },
            .status => {
                const row = ui.div(c).row().wFull().wrapRows(6).gap(6).itemsCenter().justifyCenter();
                defer row.end();
                controls.pill(c, "LIVE", .{ .status = .success, .lead = .{ .dot = .{} } });
                controls.pill(c, "2 FAILED", .{ .status = .danger });
                controls.pill(c, "SYNCING", .{ .status = .info, .lead = .{ .icon = .{ .name = "arrow.triangle.2.circlepath" } } });
            },
            .layout => {
                // A window in small: a sidebar of rows, a handle, and tiles
                // that wrap.
                const win = ui.div(c).row().wFull().hFull().gap(6);
                defer win.end();
                {
                    const side = ui.div(c).column().w(46).hFull().gap(4).justifyCenter();
                    defer side.end();
                    for (0..3) |i| ui.div(c).wFull().h(6).roundedFull().bg(if (i == 0) t.primary.alpha(0.7) else t.muted.alpha(0.3)).end();
                }
                ui.div(c).w(1).hFull().bg(t.border).end();
                const tiles = ui.div(c).column().grow().hFull().gap(4);
                defer tiles.end();
                for (0..2) |_| {
                    const row = ui.div(c).row().wFull().grow().gap(4);
                    defer row.end();
                    for (0..4) |_| ui.div(c).grow().hFull().rounded(controls.custom.corner(4)).bg(t.surface).border(t.border).end();
                }
            },
            .theme => {
                const row = ui.div(c).row().wFull().itemsCenter().gap(8).justifyCenter();
                defer row.end();
                for ([_]ui.Color{ t.primary, t.success, t.info, t.warning, t.danger }) |col| ui.div(c).w(18).h(18).roundedFull().bg(col).end();
                ui.div(c).w(1).h(20).bg(t.border).end();
                ui.text(c, "Aa", .{ .size = 18, .weight = .semibold, .color = t.foreground });
            },
        }
    }
};

/// A line of the Data card's table: a name, and a figure at its end.
fn tableLine(c: *ui.Context, name: []const u8, figure: []const u8, color: ui.Color, weight: ui.Weight) void {
    const row = ui.div(c).row().wFull().itemsCenter();
    defer row.end();
    ui.text(c, name, .{ .size = 11, .weight = weight, .color = color, .truncate = .ellipsis });
    ui.spacer(c);
    ui.text(c, figure, .{ .size = 11, .weight = weight, .color = color, .mono = weight == .regular });
}
