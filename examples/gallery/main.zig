//! The gallery: each of the library's controls in an app, by family, as
//! the docs have them, picked from a sidebar that is itself the
//! library's. Overview shows every family as a card that opens its views.
//! Data: "Grid", ten thousand files (grid.zig), and under it "Grouped",
//! pull requests in groups that fold (groups.zig). Charts: "Monitor", a
//! system monitor whose charts move with its readings, its alerts in the
//! sidebar's count, and "Every chart", each chart once, with "Histories"
//! and "Parts" under it (charts.zig). Input: "Form", a settings pane
//! (form.zig); "Choices", a backup's history to filter (choices.zig);
//! "Text", typing and renaming in place (text.zig). Status: "Status", a
//! backup service at a glance (status.zig); "Feedback", what the
//! controls say while something happens (feedback.zig). Navigation and
//! layout: "Sidebar", the sidebar's own options, which this sidebar takes
//! as they change (sidebar.zig); "Layout", a splitter, a flow, a surface
//! and a pager (layout.zig). Theme: what a theme sets, live
//! (theme_view.zig, look.zig). The counts load for a moment at launch.
//!
//! The look at the sidebar's foot re-themes every view; ⌘⇧L steps to the
//! next. ⌘K (Ctrl+K off the Mac) opens a command palette to go to any
//! view, fold Charts, narrow the sidebar (⌘\), load the counts again or
//! change the look, by name (palette.zig).
//!
//! Drag the splitter beside the sidebar to resize it, or click it and use
//! Left and Right: narrower than 120 points, the sidebar shows only its
//! icons, the labels in tooltips. The sidebar takes the keyboard on a
//! click or Tab: Up and Down move between its rows, and Left and Right
//! fold its groups and branches. A right-click on a row opens a menu for
//! it.
const std = @import("std");
const builtin = @import("builtin");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const menu = @import("menu.zig");
const grid = @import("grid.zig");
const charts = @import("charts.zig");
const form = @import("form.zig");
const sidebar = @import("sidebar.zig");
const groups = @import("groups.zig");
const status = @import("status.zig");
const choices = @import("choices.zig");
const text = @import("text.zig");
const feedback = @import("feedback.zig");
const layout = @import("layout.zig");
const overview = @import("overview.zig");
const theme_view = @import("theme_view.zig");
const palette = @import("palette.zig");
const look_mod = @import("look.zig");

const Gallery = struct {
    /// The key of the view shown, as the sidebar chose it.
    shown: []const u8 = "overview",
    /// The families' groups, open or folded, and the branches.
    open: Open = .{},
    /// The sidebar's width as the splitter set it; below `narrow` it shows
    /// only its icons, `icons_width` wide.
    side_width: f32 = 220,
    /// The row a right-click opened the menu for, and the menu.
    menu_key: []const u8 = "",
    menu: menu.Menu = .{},
    /// The menu of looks at the sidebar's foot.
    looks: menu.Menu = .{},
    browser: grid.Browser,
    monitor: charts.Monitor,
    settings: form.Settings,
    tuning: sidebar.Tuning = .{},
    pulls: groups.Pulls = .{},
    backups: status.Backups = .{},
    history: choices.History = .{},
    typing: text.Text = .{},
    feedback: feedback.Feedback = .{},
    layout: layout.Layout = .{},
    overview: overview.Overview = .{},
    theme_view: theme_view.ThemeView = .{},
    /// When the first frame was drawn: the counts load for a moment after.
    launched: ?f64 = null,
    /// What the theme sets (`look.zig`), from a look and the Theme view.
    theme: look_mod.Theme = .{},
    /// The window's theme as this frame gave it, which each build of the
    /// frame puts the theme on.
    given: look_mod.Given = .{},
    /// The command palette, and its items while it is shown.
    palette: controls.CommandPalette = .{},
    commands: palette.List = .{},

    const Open = struct {
        data: bool = true,
        charts: bool = true,
        input: bool = true,
        status: bool = true,
        layout: bool = true,
        grid: bool = true,
        every: bool = false,
    };

    const narrow = 120;
    const icons_width = 52;
    /// How long the counts load at launch, in seconds.
    const launch_wait = 1.5;

    fn deinit(g: *Gallery) void {
        g.browser.deinit();
        g.settings.deinit();
        g.history.deinit();
        g.backups.deinit();
        g.typing.deinit();
        g.feedback.deinit();
        g.layout.deinit();
        g.theme_view.deinit();
        g.palette.deinit();
    }

    fn view(g: *Gallery, c: *ui.Context) void {
        if (c.shortcut(look_mod.key)) g.run(.{ .look = g.theme.look.next() });
        g.theme.apply(c, &g.given);
        const t = controls.custom.tokens(c);
        const root = ui.div(c).row().sizeFull().bg(t.background);
        defer root.end();
        // First, so its keys are its own while it is open; it is drawn
        // over the window wherever it is called.
        const items = if (g.palette.isShown()) palette.list(&g.commands, g.open.charts, g.side_width < narrow, g.theme.look) else &.{};
        if (controls.commandPalette(c, &g.palette, items, .{ .placeholder = "Go to or do…", .label = "Go to or do" })) |i| g.run(g.commands.commands[i]);
        if (c.shortcut(palette.narrow_key)) g.run(.narrow_sidebar);
        var opts = g.tuning.options(c, g.side_width < narrow);
        opts.label = "Views";
        const icons_only = opts.icons_only;
        {
            const side = ui.div(c).column().w(if (icons_only) icons_width else g.side_width).hFull().p(if (icons_only) 6 else 10).gap(8).bg(t.surface);
            defer side.end();
            {
                const list = ui.div(c).column().wFull().grow().scrollY();
                defer list.end();
                g.nav(c, opts);
            }
            g.lookPicker(c, icons_only);
        }
        // Narrowed to icons, the splitter still takes the width the drag
        // gives, so dragging back out widens it again.
        _ = controls.splitter(c, &g.side_width, .{ .min = 60, .max = 360, .label = "Sidebar width" });
        if (g.menu.draw(c, "sidebar-menu", &.{
            .{ .label = "Show", .icon = "arrow.right" },
            .{ .separator = true },
            .{ .label = if (g.open.charts) "Fold Charts" else "Open Charts" },
        })) |choice| switch (choice) {
            0 => g.shown = g.menu_key,
            2 => g.open.charts = !g.open.charts,
            else => {},
        };
        var names: [std.enums.values(look_mod.Look).len + 2]menu.Item = undefined;
        for (std.enums.values(look_mod.Look), 0..) |l, i| names[i] = .{ .label = l.name(), .icon = if (l == g.theme.look) "checkmark" else "" };
        names[names.len - 2] = .{ .separator = true };
        names[names.len - 1] = .{ .label = "Theme…", .icon = "paintbrush" };
        if (g.looks.draw(c, "look-menu", &names)) |choice| {
            if (choice < names.len - 2) g.theme.pick(std.enums.values(look_mod.Look)[choice]) else if (choice == names.len - 1) g.shown = "theme";
        }
        const pane = ui.div(c).column().grow().hFull();
        defer pane.end();
        g.show(c);
    }

    /// The sidebar: an overview, the families as groups, and the theme.
    fn nav(g: *Gallery, c: *ui.Context, opts: controls.SidebarOptions) void {
        // The counts load for a moment at launch, as an app's would while
        // it asks for them.
        const launched = g.launched orelse c.time;
        g.launched = launched;
        const loading = g.tuning.loading or c.time - launched < launch_wait;
        if (c.time - launched < launch_wait) c.frameIn(0.1);
        const fixed = g.tuning.fixed;
        var sb = controls.sidebar(c, "gallery", g.shown, opts);
        sb.item("overview", "Overview", .{ .icon = "square.grid.2x2" });
        if (sb.group("family-data", "Data", &g.open.data)) |fam| {
            if (sb.branch("grid", "Grid", .{ .icon = "square.grid.3x3", .count = g.browser.shown_len, .loading = loading }, if (fixed) null else &g.open.grid)) |grids| {
                sb.item("grouped", "Grouped", .{ .icon = "list.bullet" });
                grids.end();
            }
            fam.end();
        }
        if (sb.group("family-charts", "Charts", &g.open.charts)) |fam| {
            sb.item("monitor", "Monitor", .{ .icon = "waveform.path.ecg", .count = g.monitor.alerts(), .count_style = if (g.tuning.pill) .pill else .plain, .loading = loading });
            if (sb.branch("every", "Every chart", .{ .icon = "chart.bar.xaxis" }, if (fixed) null else &g.open.every)) |every| {
                sb.item("histories", "Histories", .{ .icon = "chart.xyaxis.line" });
                sb.item("parts", "Parts", .{ .icon = "chart.pie" });
                every.end();
            }
            fam.end();
        }
        if (sb.group("family-input", "Input", &g.open.input)) |fam| {
            sb.item("form", "Form", .{ .icon = "list.bullet.rectangle" });
            sb.item("choices", "Choices", .{ .icon = "slider.horizontal.3" });
            sb.item("text", "Text", .{ .icon = "character.cursor.ibeam" });
            fam.end();
        }
        if (sb.group("family-status", "Status", &g.open.status)) |fam| {
            sb.item("status", "Status", .{ .icon = "checklist" });
            sb.item("feedback", "Feedback", .{ .icon = "bell" });
            fam.end();
        }
        if (sb.group("family-layout", "Navigation and layout", &g.open.layout)) |fam| {
            sb.item("sidebar", "Sidebar", .{ .icon = "sidebar.left" });
            sb.item("layout", "Layout", .{ .icon = "rectangle.split.2x1" });
            fam.end();
        }
        sb.heading("Theme");
        sb.item("theme", "Theme", .{ .icon = "paintbrush" });
        if (sb.end()) |key| g.shown = key;
        if (sb.secondary_clicked) |key| {
            g.menu_key = key;
            g.menu.show(c);
        }
    }

    /// The look at the sidebar's foot: its name, a click away from the
    /// others and the Theme view.
    fn lookPicker(g: *Gallery, c: *ui.Context, icons_only: bool) void {
        const t = controls.custom.tokens(c);
        const name = if (g.theme.custom()) c.print("{s}, changed", .{g.theme.look.name()}) else g.theme.look.name();
        if (icons_only) {
            if (controls.iconButton(c, "paintbrush", .{ .label = "Look", .tooltip = name }).clicked) g.looks.show(c);
            return;
        }
        ui.div(c).wFull().h(1).bg(t.border).end();
        const foot = ui.div(c).column().wFull().gap(4);
        defer foot.end();
        controls.caption(c, "Look", .{});
        if (controls.button(c, name, .{ .icon = "paintbrush", .size = .sm, .variant = .ghost, .fill = true, .tooltip = "Choose a look (⌘⇧L for the next)" }).clicked) g.looks.show(c);
    }

    /// The view the sidebar chose.
    fn show(g: *Gallery, c: *ui.Context) void {
        const eql = std.mem.eql;
        const k = g.shown;
        if (eql(u8, k, "overview")) {
            if (g.overview.view(c)) |key| g.go(key);
        } else if (eql(u8, k, "grid")) {
            g.browser.view(c);
        } else if (eql(u8, k, "grouped")) {
            g.pulls.view(c);
        } else if (eql(u8, k, "monitor")) {
            g.monitor.view(c);
        } else if (eql(u8, k, "every")) {
            charts.catalog(c, .all);
        } else if (eql(u8, k, "histories")) {
            charts.catalog(c, .histories);
        } else if (eql(u8, k, "parts")) {
            charts.catalog(c, .parts);
        } else if (eql(u8, k, "form")) {
            g.settings.view(c);
        } else if (eql(u8, k, "choices")) {
            g.history.view(c);
        } else if (eql(u8, k, "text")) {
            g.typing.view(c);
        } else if (eql(u8, k, "status")) {
            g.backups.view(c);
        } else if (eql(u8, k, "feedback")) {
            g.feedback.view(c);
        } else if (eql(u8, k, "sidebar")) {
            g.tuning.view(c);
        } else if (eql(u8, k, "layout")) {
            g.layout.view(c);
        } else if (eql(u8, k, "theme")) {
            g.theme_view.view(c, &g.theme);
        } else g.shown = "overview";
    }

    /// Shows the view `key`, opening its family and branch.
    fn go(g: *Gallery, key: []const u8) void {
        g.shown = key;
        if (palette.inCharts(key)) g.open.charts = true;
        if (palette.inEvery(key)) g.open.every = true;
        if (std.mem.eql(u8, key, "grouped")) g.open.grid = true;
        for ([_][]const u8{ "grid", "grouped" }) |d| if (std.mem.eql(u8, key, d)) {
            g.open.data = true;
        };
        for ([_][]const u8{ "form", "choices", "text" }) |d| if (std.mem.eql(u8, key, d)) {
            g.open.input = true;
        };
        for ([_][]const u8{ "status", "feedback" }) |d| if (std.mem.eql(u8, key, d)) {
            g.open.status = true;
        };
        for ([_][]const u8{ "sidebar", "layout" }) |d| if (std.mem.eql(u8, key, d)) {
            g.open.layout = true;
        };
    }

    /// Does what the palette's item does.
    fn run(g: *Gallery, command: palette.Command) void {
        switch (command) {
            .show => |key| g.go(key),
            .fold_charts => g.open.charts = !g.open.charts,
            .narrow_sidebar => g.side_width = if (g.side_width < narrow) 220 else icons_width,
            .reload_counts => g.launched = null,
            .look => |l| g.theme.pick(l),
            .none => {},
        }
    }
};

pub fn main(init: std.process.Init) !void {
    const app = try nanoui.App.create(init, .{ .name = "Gallery" });
    defer app.destroy();
    // The controls' ring only while the keyboard is in use, as on a Mac.
    controls.setFocusRingShows(.keyboard);
    var state: Gallery = .{ .browser = try grid.init(init.arena.allocator()), .monitor = charts.init(), .settings = form.init() };
    defer state.deinit();
    _ = try app.newWindow(.{
        .title = "Gallery",
        // Four tiles of controls (tools/gallery-icon.swift draws it): the
        // Dock's and GTK's from a PNG, Windows' title bar's from an ICO.
        .icon = if (builtin.os.tag == .windows) @embedFile("icon.ico") else @embedFile("icon.png"),
        .width = 1100,
        .height = 720,
        .content = .{ .view = .init(&state, Gallery.view) },
    });
    try app.run();
}
