//! The guide's examples, compiled: each example in the README and in
//! `docs/` is here, between `// guide: <page> <n>` and `// end`, in a
//! namespace of its own that declares what it names (the README's
//! build.zig aside, which only a build compiles). The test at the end
//! reads the pages and checks that every line of each example is in its
//! region, in order, so an example that stops compiling, or one changed
//! on its page and not here, fails.
const std = @import("std");

fn use(_: anytype) void {}

const Buttons1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn hideError() void {}
    fn refresh() void {}
    fn frame(c: *ui.Context, refreshing: bool) void {
        // guide: docs/buttons.md 1
        var notice = controls.calloutOpen(c, "Couldn't refresh.", .{ .status = .danger, .closable = true });
        const retry = controls.button(c, "Retry", .{ .disabled = refreshing });
        controls.hint(c, retry, if (refreshing) "Refreshing already" else "", .{});
        if (refreshing) controls.spinner(c, .{ .label = "Refreshing" });
        const dismissed = notice.end();
        if (dismissed) hideError();
        if (retry.clicked) refresh();
        // end
    }
};

const Checkbox1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const State = struct {
        hidden: bool = false,
        wifi: bool = false,
        has_radio: bool = false,
        fn save(_: *@This()) void {}
    };
    const Folder = struct { on: bool };
    fn frame(c: *ui.Context, s: *State, folders: []Folder, on: usize) void {
        // guide: docs/checkbox.md 1
        if (controls.checkbox(c, "Back up hidden files", &s.hidden, .{})) s.save();
        _ = controls.toggle(c, "Wi-Fi", &s.wifi, .{
            .disabled = !s.has_radio,
            .tooltip = if (s.has_radio) "" else "This computer has no radio",
        });
        // end
        // guide: docs/checkbox.md 2
        var all = on == folders.len;
        if (controls.checkbox(c, "Every folder", &all, .{ .mixed = on > 0 and !all })) {
            for (folders) |*f| f.on = all;
        }
        // end
    }
};

const Callout1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        var dismissed = false;
        // guide: docs/callout.md 1
        _ = controls.callout(c, "That folder doesn't exist.", .{ .status = .warning });
        if (controls.callout(c, "The disk is full.", .{ .status = .danger, .closable = true })) dismissed = true;
        // end
        use(dismissed);
    }
};

const Caption1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        // guide: docs/caption.md 1
        controls.caption(c, "MEMORY", .{ .aside = "16 GB" });
        const h = controls.captionOpen(c, "LIGHTS", .{});
        controls.pill(c, "3 ON", .{});
        h.trailing();
        ui.text(c, "80%", .{});
        h.end();
        // end
    }
};

const Charts = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn open(_: controls.BarListItem) void {}
    fn trend(c: *ui.Context, temps: []const f32, ping: []const f32) void {
        // guide: docs/charts.md 1
        _ = controls.trend(c, temps, .{ .capacity = 60, .min = 20, .max = 110, .label = "Temperature", .value_text = "62 °C" });
        const scale = controls.trend(c, ping, .{ .capacity = 60, .max = 10, .ticks = 4, .tick_units = "ms", .axis = .end, .label = "Ping" });
        ui.text(c, c.print("up to {d:.0} ms", .{scale.top}), .{});
        // end
    }
    fn line(c: *ui.Context, t: controls.custom.Tokens, read: []const f32, read_head: usize, write: []const f32, write_head: usize) void {
        // guide: docs/charts.md 2
        var l = controls.line(c, &.{
            .{ .values = read, .head = read_head, .area = 0.15 },
            .{ .values = write, .head = write_head, .color = t.success },
        }, .{ .capacity = 60, .max = 40, .interactive = true, .label = "Network traffic" });
        if (l.current_slot) |i| if (l.reading(0, i)) |r| l.tooltip(c.print("read {d:.1} MB/s", .{r}));
        l.end();
        // end
    }
    fn plot(c: *ui.Context, t: controls.custom.Tokens, sizes: []const f32) void {
        // guide: docs/charts.md 3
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
        // end
    }
    fn bars(c: *ui.Context, t: controls.custom.Tokens, read: []const f32, write: []const f32) void {
        // guide: docs/charts.md 4
        var b = controls.bars(c, .{ .count = 60, .height = .{ .px = 64 }, .interactive = true, .label = "Disk" });
        while (b.next()) |slot| slot.bar(&.{
            .{ .value = read[slot.index], .color = t.primary },
            .{ .value = write[slot.index], .color = t.success },
        });
        if (b.current_slot) |i| b.tooltip(c.print("{d:.1} MB/s", .{read[i] + write[i]}));
        b.end();
        // end
    }
    fn breakdown(c: *ui.Context, t: controls.custom.Tokens, app: f32, wired: f32, total: f32) void {
        // guide: docs/charts.md 5
        controls.breakdown(c, &.{
            .{ .value = app / total, .color = t.primary },
            .{ .value = wired / total, .color = t.warning },
        }, .{ .label = "Memory", .value_text = "15 of 24 GB" });
        // end
    }
    fn donut(c: *ui.Context, parts: [2]controls.BarPart) void {
        // guide: docs/charts.md 6
        controls.donut(c, &parts, .{ .diameter = 104, .text = "56%", .caption = "used", .label = "Memory", .value_text = "56% used" });
        // end
    }
    fn barList(c: *ui.Context, folders: [3]controls.BarListItem) void {
        // guide: docs/charts.md 7
        if (controls.barList(c, &folders, .{ .clickable = true })) |i| open(folders[i]);
        // end
    }
    fn meter(c: *ui.Context, load: f32, heat: [3]ui.Color, hues: [6]ui.Color) void {
        // guide: docs/charts.md 8
        controls.meter(c, load, .{ .ramp = &heat, .glow = 0.6, .label = "CPU load" });
        controls.meter(c, 1, .{ .ramp = &hues, .gap = 0, .radius = 0, .segments = 48 }); // a strip of the hues
        // end
    }
    fn gauge(c: *ui.Context, score: f32, strength: [3]ui.Color) void {
        // guide: docs/charts.md 9
        controls.gauge(c, score, .{ .ramp = &strength, .text = "B", .caption = "62 bits", .label = "Strength" });
        // end
    }
    fn stat(c: *ui.Context, per_minute: []const f32) void {
        // guide: docs/charts.md 10
        controls.stat(c, "Requests", "12,480", .{ .change = "+8%", .change_status = .success, .history = per_minute });
        // end
    }
    fn legend(c: *ui.Context, t: controls.custom.Tokens) void {
        // guide: docs/charts.md 11
        var l = controls.legend(c, .{});
        l.item(t.primary, "App 9.6 GB");
        l.itemDetail(t.warning, "Wired 2.7 GB", "▲4.2");
        l.trailing("Free 10.5 GB");
        l.end();
        // end
    }
};

const Chips = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn addTime(_: []const u8) !void {}
    fn removeTime(_: usize) void {}
    fn refilter() void {}
    fn input(c: *ui.Context, times: []const []const u8, bad: []const bool) !void {
        var field: ui.TextBuffer = .{};
        defer field.deinit();
        // guide: docs/chips.md 1
        const r = controls.chipInput(c, times, &field, .{ .label = "Times", .placeholder = "9:00", .invalid = bad });
        for (r.added) |v| try addTime(v);
        if (r.removed) |i| removeTime(i);
        // end
    }
    fn chip(c: *ui.Context) void {
        var mine = false;
        // guide: docs/chips.md 2
        if (controls.chip(c, "Mine only", &mine, .{})) refilter();
        // end
    }
};

const Choices = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn refilter() void {}
    fn preview(_: *ui.Context, _: []const u8) void {}
    fn save() void {}
    fn scrollToTop() void {}
    fn segmented(c: *ui.Context) void {
        var range: usize = 0;
        // guide: docs/choices.md 1
        const ranges = [_]controls.Choice{ .{ .label = "Today" }, .{ .label = "Week", .count = 12 } };
        if (controls.segmented(c, &ranges, &range, .{ .label = "Range" })) refilter();
        // end
    }
    fn newRow() void {}
    fn segmentedWidth(c: *ui.Context, x: f32, room: f32) void {
        const ranges = [_]controls.Choice{ .{ .label = "Today" }, .{ .label = "Week", .count = 12 } };
        // guide: docs/choices.md 2
        const w = controls.segmentedWidth(c, &ranges, .{ .label = "Range" });
        if (x + w > room) newRow();
        // end
    }
    fn cardChoice(c: *ui.Context, names: [2][]const u8, themes: [2][]const u8) void {
        var theme: usize = 0;
        // guide: docs/choices.md 3
        var cc = controls.cardChoice(c, &names, &theme, .{ .cell_width = 132, .label = "Theme" });
        while (cc.next()) |i| {
            preview(c, themes[i]);
            ui.text(c, names[i], .{ .size = 12, .weight = .semibold });
        }
        if (cc.end()) save();
        // end
    }
    fn tabStrip(c: *ui.Context) void {
        var tab: usize = 0;
        // guide: docs/choices.md 4
        const tabs = [_]controls.Choice{ .{ .label = "Reviews", .count = 3 }, .{ .label = "Failed", .count = 1, .alert = true }, .{ .label = "Work", .loading = true } };
        if (controls.tabStrip(c, &tabs, &tab, .{})) scrollToTop();
        // end
    }
};

const CommandPalette1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    // guide: docs/command_palette.md 1
    const State = struct {
        palette: controls.CommandPalette = .{},

        fn paletteItems(_: *State, _: *ui.Context) []const controls.CommandPaletteItem {
            return &.{};
        }
        fn run(_: *State, _: usize) void {}
        fn frame(s: *State, c: *ui.Context) void {
            const modal = s.palette.modal(c);
            defer modal.end();
            const items: []const controls.CommandPaletteItem = if (s.palette.isShown()) s.paletteItems(c) else &.{};
            if (controls.commandPalette(c, &s.palette, items, .{ .placeholder = "Go to or do…" })) |i| s.run(i);
        }
    };
    // end
};

const CommandPalette2 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Device = struct { id: u32, name: []const u8, on: bool };
    fn add(c: *ui.Context, list: *std.ArrayList(controls.CommandPaletteItem), device: Device) !void {
        // guide: docs/command_palette.md 2
        const id = (@as(u64, device.id) << 1) | @intFromBool(!device.on);
        try list.append(c.alloc(), .{ .title = if (device.on) "Turn off" else "Turn on", .detail = device.name, .group = "Devices", .id = id });
        // end
    }
};

const Custom1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Options = struct { card: controls.Surface = .{}, disabled: bool = false };
    fn tile(c: *ui.Context, t: controls.custom.Tokens, opts: Options) void {
        // guide: docs/custom.md 1
        var box = controls.custom.surface(c, opts.card, .{ .fill = t.surface, .px = 10, .py = 8 });
        defer box.end();
        const it = controls.custom.button(c, box.index, .{ .disabled = opts.disabled });
        if (controls.custom.showRing(c, it.focused)) box = box.border(controls.custom.ring(c)).borderW(controls.custom.ringWidth(c));
        if (opts.disabled) box = box.opacity(controls.custom.dimmed);
        // end
    }
};

const EditableText1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Device = struct { name: []const u8 };
    // guide: docs/editable_text.md 1
    const State = struct {
        name_field: ui.TextBuffer = .{},

        fn rename(_: *State, _: []const u8) void {}
        fn frame(s: *State, c: *ui.Context, device: Device) void {
            if (controls.editableText(c, device.name, &s.name_field, .{ .label = "Name", .size = .lg, .weight = .semibold })) |name| s.rename(name);
        }
    };
    // end
};

const Flow1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Reading = struct { label: []const u8, value: []const u8 };
    fn frame(c: *ui.Context, readings: []const Reading) void {
        // guide: docs/flow.md 1
        var f = controls.flow(c, 180, .{ .gap = 16 });
        for (readings) |r| {
            const cell = f.cell();
            controls.stat(c, r.label, r.value, .{});
            cell.end();
        }
        f.end();
        // end
    }
};

const Form1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context, host: []const u8) void {
        var keep: f32 = 10;
        // guide: docs/form.md 1
        var f = controls.form(c, .{ .row_lines = true });
        f.heading("Snapshots", .{ .description = "How often, and how many to keep." });
        {
            const r = f.row("Keep latest", .{ .hint = "Snapshots to keep, newest first." });
            _ = ui.slider(c, &keep, .{ .max = 30 });
            r.end();
        }
        f.property("Hostname", host, .{ .mono = true });
        f.end();
        // end
    }
};

// guide: docs/grid.md 1
const Grid1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");

    const columns = [_]controls.GridColumn{
        .{ .title = "Name", .sortable = true },
        .{ .title = "Size", .width = 80, .alignment = .end, .sortable = true, .descending_first = true },
    };

    // Kept by the caller, across frames.
    var sort: controls.GridSort = .{};
    var selected: ?usize = null;

    const File = struct { name: []const u8, size: []const u8 };
    fn sortFiles(_: []File, _: controls.GridSort) void {}
    fn openFile(_: File) void {}
    fn frame(c: *ui.Context, files: []File) void {
        // In the frame:
        var g = controls.grid(c, &columns, .{ .count = files.len, .sort = &sort, .selected = &selected });
        if (g.sorted) sortFiles(files, sort);
        while (g.next()) |row| {
            if (row.opened) openFile(files[row.index]);
            g.cell();
            ui.text(c, files[row.index].name, .{});
            g.cell();
            ui.text(c, files[row.index].size, .{});
        }
        g.end();
    }
};
// end

const Grid2 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const columns = [_]controls.GridColumn{.{ .title = "Name" }};
    const App = struct {
        selected_id: ?[]const u8 = null,
        fn select(_: *App, _: []const u8) void {}
    };
    fn frame(c: *ui.Context, app: *App, files: []const []const u8, ids: []const []const u8) void {
        // guide: docs/grid.md 2
        var g = controls.grid(c, &columns, .{ .count = files.len, .keys = ids, .selected_key = &app.selected_id });
        // ...rows...
        g.end();
        if (g.chosen) |id| app.select(id); // copies it
        // end
    }
};

const Header1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        // guide: docs/header.md 1
        const h = controls.header(c, .{ .icon = "internaldrive", .title = "Backups", .subtitle = "~/Documents", .subtitle_mono = true });
        controls.pill(c, "RUNNING", .{ .status = .success });
        h.end();
        // end
    }
};

const IconTile1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context, on: bool) void {
        // guide: docs/icon_tile.md 1
        controls.iconTile(c, "sun.max", .{ .status = .warning, .lit = on, .label = "Light, on" });
        // end
    }
};

const InputBox1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn filter(_: []const u8) void {}
    fn frame(c: *ui.Context) void {
        var search: ui.TextBuffer = .{};
        defer search.deinit();
        var password: ui.TextBuffer = .{};
        defer password.deinit();
        var show = false;
        // guide: docs/input_box.md 1
        const r = controls.inputBox(c, &search, .{ .icon = "magnifyingglass", .placeholder = "Search" });
        if (r.field.changed) filter(search.text());
        _ = controls.inputBox(c, &password, .{ .icon = "lock", .label = "Password", .shown = &show, .paste = true });
        // end
    }
};

const Keyboard = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const columns = [_]controls.GridColumn{.{ .title = "Name" }};
    fn setUp() void {
        // guide: docs/keyboard.md 1
        controls.setFocusRingShows(.keyboard);
        // end
    }
    fn frame(c: *ui.Context, files: []const []const u8) void {
        var selected: ?usize = null;
        // guide: docs/keyboard.md 2
        ui.key(c, "files");
        var g = controls.grid(c, &columns, .{ .count = files.len, .selected = &selected });
        g.end();
        // end
    }
};

const Notice1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn start() void {}
    fn frame(c: *ui.Context) void {
        // guide: docs/notice.md 1
        controls.notice(c, .{ .icon = "tray", .title = "No snapshots yet", .description = "They show here once the first backup runs." });
        const n = controls.noticeOpen(c, .{ .icon = "network", .title = "Server stopped", .status = .warning });
        if (controls.button(c, "Start", .{ .variant = .primary }).clicked) start();
        n.end();
        // end
    }
};

// guide: docs/pager.md 1
const Pager1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    var page: usize = 0;
    fn loadPage(_: usize) void {}
    fn frame(c: *ui.Context, pages: usize) void {
        // In the frame:
        if (controls.pager(c, &page, pages, .{})) loadPage(page);
    }
};
// end

const Panel1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn drawAdvanced(_: *ui.Context) void {}
    fn frame(c: *ui.Context) void {
        var advanced = false;
        // guide: docs/panel.md 1
        const p = controls.panel(c, .{ .title = "RETENTION" });
        defer p.end();
        const adv = controls.panel(c, .{ .title = "ADVANCED", .open = &advanced });
        defer adv.end();
        if (advanced) drawAdvanced(c);
        // end
    }
};

const Pill1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        // guide: docs/pill.md 1
        controls.pill(c, "LIVE", .{ .status = .success, .lead = .{ .dot = .{} } });
        controls.pill(c, "P", .{ .shape = .box, .tooltip = "Performance cores" });
        // end
    }
};

const Shape1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn setUp(c: *ui.Context) void {
        // guide: docs/shape.md 1
        controls.setShape(.{ .corner = 0.35, .glow = 1.4, .capsule = .corners });
        // end
        // guide: docs/shape.md 2
        c.theme.shadow = c.theme.shadow.alpha(0);
        // end
    }
};

const Sidebar1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Place = struct { id: []const u8, name: []const u8 };
    fn frame(c: *ui.Context, unread: usize, folders: []const Place, years: []const Place) void {
        var selected: ?[]const u8 = "inbox";
        var folders_open = true;
        var archive_open = false;
        // guide: docs/sidebar.md 1
        var sb = controls.sidebar(c, "nav", selected, .{});
        sb.heading("Mailboxes");
        sb.item("inbox", "Inbox", .{ .icon = "doc.text", .count = unread });
        sb.item("sent", "Sent", .{ .icon = "arrow.up" });
        if (sb.group("folders", "Folders", &folders_open)) |g| {
            for (folders) |f| sb.item(f.id, f.name, .{ .icon = "folder" });
            g.end();
        }
        if (sb.branch("archive", "Archive", .{ .icon = "folder" }, &archive_open)) |g| {
            for (years) |y| sb.item(y.id, y.name, .{});
            g.end();
        }
        if (sb.end()) |key| selected = key;
        // end
        use(selected);
    }
};

const Sidebar2 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Tool = enum { git, docker };
    const Page = enum { status, log };
    fn frame(c: *ui.Context) void {
        // guide: docs/sidebar.md 2
        const Screen = union(enum) { overview, tool: Tool, page: struct { tool: Tool, page: Page } };
        var screen: Screen = .overview;
        var sb = controls.sidebarOf(c, Screen, "nav", screen, .{});
        sb.item(.overview, "Overview", .{ .icon = "square.grid.2x2" });
        sb.item(.{ .tool = .git }, "Git", .{});
        if (sb.end()) |s| screen = s;
        // end
        use(screen);
    }
};

const Format1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const Run = struct { started: i64 };
    fn offsetAt(_: i64) i32 {
        return 0;
    }
    fn frame(c: *ui.Context, run: Run, now: i64) void {
        // guide: docs/format.md 1
        const when = controls.format.dayTime(c, run.started, now, .{ .at = offsetAt(run.started), .now = offsetAt(now) }, .{});
        // end
        use(when);
    }
};

const Splitter1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn sidebar(_: *ui.Context) void {}
    fn content(_: *ui.Context) void {}
    fn frame(c: *ui.Context) void {
        var width: f32 = 220;
        // guide: docs/splitter.md 1
        const row = ui.div(c).row().sizeFull();
        const side = ui.div(c).w(width).hFull();
        sidebar(c);
        side.end();
        _ = controls.splitter(c, &width, .{ .min = 160, .max = 400, .label = "Sidebar width" });
        content(c);
        row.end();
        // end
    }
};

const Surface1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        // guide: docs/surface.md 1
        const card: controls.Surface = .{ .radius = 12, .px = 16 };
        const p = controls.panel(c, .{ .title = "RETENTION", .card = (controls.Surface{ .glow = .{} }).over(card) });
        p.end();
        // end
    }
};

const Swatches1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn apply(_: ui.Color) void {}
    fn frame(c: *ui.Context, colors: [3]controls.Swatch) void {
        var chosen: ?usize = null;
        // guide: docs/swatches.md 1
        if (controls.swatches(c, &colors, &chosen, .{})) apply(colors[chosen.?].color);
        // end
    }
};

const Theme1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    fn frame(c: *ui.Context) void {
        // guide: docs/theme.md 1
        const size: controls.Size = .sm;
        controls.pill(c, "LIVE", .{ .status = .success, .size = size });
        _ = controls.button(c, "Restart", .{ .size = size });
        // end
    }
};

const Toasts1 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const undo = 1;
    const State = struct { toasts: controls.Toasts = .{} };
    fn restore(_: u64) void {}
    fn frame(c: *ui.Context, s: *State, file_id: u64) void {
        // guide: docs/toasts.md 1
        _ = s.toasts.show("Moved to the Trash.", .{ .action = "Undo", .tag = undo, .payload = file_id });
        // ...
        if (controls.toasts(c, &s.toasts, .{})) |hit| if (hit.tag == undo) restore(hit.payload);
        // end
    }
};

const Toasts2 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const State = struct {
        toasts: controls.Toasts = .{},
        fn act(_: *@This(), _: controls.ToastHit) void {}
    };
    fn frame(c: *ui.Context, s: *State, footer_height: f32) void {
        // guide: docs/toasts.md 2
        if (controls.toasts(c, &s.toasts, .{ .insets = .{ .bottom = footer_height } })) |hit| s.act(hit);
        // end
    }
};

const Toasts3 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");
    const undo = 1;
    const State = struct {
        toasts: controls.Toasts = .{},
        deleted: bool = false,
        toast: u32 = 0,
        fn canRestore(s: *const @This()) bool {
            return s.deleted;
        }
        fn restore(s: *@This()) void {
            s.deleted = false;
            s.toasts.close(s.toast);
        }
    };
    fn frame(c: *ui.Context, s: *State) void {
        // guide: docs/toasts.md 3
        if (controls.toasts(c, &s.toasts, .{})) |hit| if (hit.tag == undo) s.restore();
        c.offerUndo(.{ .undo = if (s.canRestore()) "Delete File" else null });
        if (s.canRestore() and c.shortcut(ui.undoShortcut(.undo))) s.restore();
        // end
    }
};

// guide: README.md 2
const Readme2 = struct {
    const ui = @import("nanoui").ui;
    const controls = @import("nanoui_controls");

    // Kept by the caller, across frames.
    var page: usize = 0;

    fn loadPage(_: usize) void {}
    fn frame(c: *ui.Context, pages: usize) void {
        // In the frame: a header with a pill at its end, and a pager under it.
        const h = controls.header(c, .{ .icon = "internaldrive", .title = "Backups", .subtitle = "~/Documents" });
        controls.pill(c, "RUNNING", .{ .status = .success });
        h.end();
        if (controls.pager(c, &page, pages, .{})) loadPage(page);
    }
};
// end

/// Every example's function, so each is compiled.
const examples = .{
    Buttons1.frame,      Callout1.frame,         Caption1.frame,            Charts.trend,     Charts.line,
    Charts.bars,         Charts.breakdown,       Charts.donut,              Charts.barList,   Charts.meter,
    Charts.gauge,        Charts.stat,            Charts.legend,             Chips.input,      Chips.chip,
    Choices.segmented,   Choices.segmentedWidth, Choices.cardChoice,        Choices.tabStrip, CommandPalette1.State.frame,
    CommandPalette2.add, Custom1.tile,           EditableText1.State.frame, Flow1.frame,      Form1.frame,
    Grid1.frame,         Grid2.frame,            Header1.frame,             IconTile1.frame,  InputBox1.frame,
    Keyboard.setUp,      Keyboard.frame,         Notice1.frame,             Pager1.frame,     Panel1.frame,
    Pill1.frame,         Shape1.setUp,           Sidebar1.frame,            Sidebar2.frame,   Format1.frame,
    Splitter1.frame,     Surface1.frame,         Swatches1.frame,           Theme1.frame,     Toasts1.frame,
    Toasts2.frame,       Toasts3.frame,          Readme2.frame,             Charts.plot,
};

test "every example compiles" {
    inline for (examples) |f| std.mem.doNotOptimizeAway(&f);
}

/// The lines of example `n` (from 1) on `page`, the fences left out.
fn pageExample(page: []const u8, n: usize) ?[]const u8 {
    var at: usize = 0;
    var i: usize = 0;
    while (std.mem.indexOfPos(u8, page, at, "```zig\n")) |open| {
        const start = open + "```zig\n".len;
        const close = std.mem.indexOfPos(u8, page, start, "```") orelse return null;
        i += 1;
        if (i == n) return page[start..close];
        at = close + 3;
    }
    return null;
}

/// The region of `name` in this file.
fn region(source: []const u8, name: []const u8) ?[]const u8 {
    var buf: [128]u8 = undefined;
    const marker = std.fmt.bufPrint(&buf, "// guide: {s}\n", .{name}) catch return null;
    const start = (std.mem.indexOf(u8, source, marker) orelse return null) + marker.len;
    const end = std.mem.indexOfPos(u8, source, start, "// end\n") orelse return null;
    return source[start..end];
}

/// Whether every line of `example` is a line of `in`, in order, each
/// trimmed of the spaces before and after it.
fn within(example: []const u8, in: []const u8) ?[]const u8 {
    var lines = std.mem.splitScalar(u8, in, '\n');
    var want = std.mem.splitScalar(u8, example, '\n');
    next: while (want.next()) |raw| {
        const w = std.mem.trim(u8, raw, " ");
        if (w.len == 0) continue;
        while (lines.next()) |have| if (std.mem.eql(u8, std.mem.trim(u8, have, " "), w)) continue :next;
        return w;
    }
    return null;
}

test "a spinner's frames in an idle window are followed as the guide says" {
    const controls = @import("nanoui_controls");
    const ui = @import("nanoui").ui;
    const View = struct {
        fn view(_: *@This(), c: *ui.Context) void {
            controls.spinner(c, .{});
        }
    };
    var x: View = .{};
    var t: ui.Tester = undefined;
    try t.init(std.testing.allocator, .init(&x, View.view), .{ .width = 100, .height = 40 });
    defer t.deinit();
    t.settle(1);
    // guide: docs/theme.md 2
    // An idle window for a second: a frame only when one is asked for.
    const until = t.time + 1;
    var frames: usize = 0;
    while (t.time < until) : (frames += 1) {
        t.time += t.ctx.frame_in orelse break;
        t.frame();
    }
    try std.testing.expect(!t.ctx.animating and frames >= 9);
    // end
}

test "the pages link to files the package has, or to the repository" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    const cwd = std.Io.Dir.cwd();
    var docs = try cwd.openDir(io, "docs", .{ .iterate = true });
    defer docs.close(io);
    try expectLinks("", "README.md");
    var it = docs.iterate();
    while (try it.next(io)) |entry| if (std.mem.endsWith(u8, entry.name, ".md")) {
        const path = try std.fmt.allocPrint(gpa, "docs/{s}", .{entry.name});
        defer gpa.free(path);
        try expectLinks("docs/", path);
    };
}

/// Fails on a link of page `path` to a file that isn't there, or that
/// `build.zig.zon`'s `paths` leave out; `dir` is what its links start
/// from.
fn expectLinks(dir: []const u8, path: []const u8) !void {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    const page = try std.Io.Dir.cwd().readFileAlloc(io, path, gpa, .limited(1 << 20));
    defer gpa.free(page);
    var at: usize = 0;
    while (std.mem.indexOfPos(u8, page, at, "](")) |open| {
        const end = std.mem.indexOfScalarPos(u8, page, open, ')') orelse break;
        at = end;
        const whole = page[open + 2 .. end];
        const link = whole[0 .. std.mem.indexOfScalar(u8, whole, '#') orelse whole.len];
        if (link.len == 0 or std.mem.indexOf(u8, link, "://") != null) continue;
        const up = std.mem.startsWith(u8, link, "../");
        const file = try std.fmt.allocPrint(gpa, "{s}{s}", .{ if (up) "" else dir, if (up) link[3..] else link });
        defer gpa.free(file);
        errdefer std.debug.print("{s} links to {s}\n", .{ path, whole });
        try std.Io.Dir.cwd().access(io, file, .{});
        for ([_][]const u8{ "src/", "docs/", "README.md", "CHANGELOG.md", "LICENSE", "build.zig" }) |kept| {
            if (std.mem.startsWith(u8, file, kept)) break;
        } else return error.LeftOutOfThePackage;
    }
}

test "every example on the pages is the one compiled here" {
    const io = std.testing.io;
    const gpa = std.testing.allocator;
    const cwd = std.Io.Dir.cwd();
    const source = @embedFile("guide.zig");
    var pages: std.ArrayList([]const u8) = .empty;
    defer {
        for (pages.items) |p| gpa.free(p);
        pages.deinit(gpa);
    }
    try pages.append(gpa, try gpa.dupe(u8, "README.md"));
    var docs = try cwd.openDir(io, "docs", .{ .iterate = true });
    defer docs.close(io);
    var it = docs.iterate();
    while (try it.next(io)) |entry| if (std.mem.endsWith(u8, entry.name, ".md")) {
        try pages.append(gpa, try std.fmt.allocPrint(gpa, "docs/{s}", .{entry.name}));
    };
    var examples_seen: usize = 0;
    for (pages.items) |path| {
        const page = try cwd.readFileAlloc(io, path, gpa, .limited(1 << 20));
        defer gpa.free(page);
        var n: usize = 1;
        while (pageExample(page, n)) |example| : (n += 1) {
            examples_seen += 1;
            var buf: [128]u8 = undefined;
            const name = try std.fmt.bufPrint(&buf, "{s} {d}", .{ path, n });
            // A build.zig, which only a build compiles: tests/consumer's
            // is the same, with an option of its own for nanoui.
            if (std.mem.eql(u8, name, "README.md 1")) continue;
            const in = region(source, name) orelse {
                std.debug.print("{s}: example {d} isn't in tests/guide.zig\n", .{ path, n });
                return error.ExampleNotCompiled;
            };
            if (within(example, in)) |line| {
                std.debug.print("{s}: example {d} has a line that isn't in tests/guide.zig, in that order:\n  {s}\n", .{ path, n, line });
                return error.ExampleDiffers;
            }
        }
    }
    try std.testing.expect(examples_seen >= 45);
}
