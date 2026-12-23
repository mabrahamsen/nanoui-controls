//! The gallery's Choices view: a backup's runs to filter, then each kind
//! of choice on its own. Words in the search box narrow the runs (its ✕
//! clears it), a segmented group picks the range (the tabs' counts change
//! with it), chips that turn on and off narrow them further, and a tab
//! strip, open for an Export button at its end, picks what kind of run;
//! the runs under them follow each. A plain tab strip picks what a run's
//! details show, a segmented group with icons how the snapshots are
//! listed (one option not offered yet, its reason in a tooltip),
//! checkboxes which folders to back up, one over them all, switches (one
//! disabled, saying why), cards
//! how long to keep the snapshots, and swatches a label's color, which
//! the label beside them takes.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");
const format = controls.format;

const Range = enum { today, week, month, year };

pub const History = struct {
    range: Range = .week,
    tab: usize = 0,
    search: ui.TextBuffer = .{},
    mine: bool = false,
    large: bool = false,
    detail: usize = 0,
    listing: usize = 0,
    plan: usize = 1,
    folders: [3]bool = .{ true, true, false },
    hourly: bool = true,
    cellular: bool = false,
    color: ?usize = 2,

    const Kind = enum { done, failed, running };
    const Run = struct { when: []const u8, folder: []const u8, kind: Kind, bytes: u64, mine: bool };
    /// The latest runs, newest first.
    const runs = [_]Run{
        .{ .when = "Today, 9:00", .folder = "~/Documents", .kind = .running, .bytes = 1_240_000_000, .mine = true },
        .{ .when = "Today, 3:00", .folder = "~/Projects", .kind = .done, .bytes = 2_410_000_000, .mine = false },
        .{ .when = "Yesterday, 21:30", .folder = "~/Documents", .kind = .failed, .bytes = 0, .mine = true },
        .{ .when = "Yesterday, 9:00", .folder = "~/Pictures", .kind = .done, .bytes = 640_000_000, .mine = true },
        .{ .when = "Monday, 21:30", .folder = "~/Projects", .kind = .done, .bytes = 3_120_000_000, .mine = false },
    };
    const plans = [_][]const u8{ "A week", "A month", "A year" };
    const plan_notes = [_][]const u8{ "Every hour, for 7 days", "Every day, for 30 days", "Every week, for 52 weeks" };
    const detail_tabs = [_]controls.Choice{ .{ .label = "Summary" }, .{ .label = "Files", .count = 312 }, .{ .label = "Log" } };
    const detail_text = [_][]const u8{
        "312 files, 1.2 GB, from ~/Documents to the office server.",
        "The files this run sent: 298 changed, 14 new.",
        "9:00:02 Started. 9:00:04 Counted 312 files. 9:00:31 Sending…",
    };
    const listings = [_]controls.Choice{
        .{ .label = "List", .icon = "list.bullet" },
        .{ .label = "Calendar", .icon = "calendar" },
        .{ .label = "Timeline", .icon = "chart.bar.xaxis", .disabled = true, .tooltip = "Needs a newer server" },
    };
    const colors = [_]controls.Swatch{
        .{ .color = .hex(0x3b82f6), .label = "Blue" },
        .{ .color = .hex(0x10b981), .label = "Green" },
        .{ .color = .hex(0x8b5cf6), .label = "Violet" },
        .{ .color = .hex(0xf59e0b), .label = "Amber" },
        .{ .color = .hex(0xef4444), .label = "Red" },
        .{ .color = .hex(0x64748b), .label = "Slate" },
    };

    pub fn view(h: *History, c: *ui.Context) void {
        const p = page.open(c, "Choices", "One of a few, and on or off: a backup's runs to filter.");
        defer p.end();
        h.filter(c);
        h.details(c);
        h.onOff(c);
        h.choices(c);
    }

    pub fn deinit(h: *History) void {
        h.search.deinit();
    }

    /// The runs, and what narrows them.
    fn filter(h: *History, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Filter the runs", "A search, a range, chips on and off, and a tab strip with counts, an alert and one loading.");
        defer s.end();
        const total: usize = switch (h.range) {
            .today => 4,
            .week => 28,
            .month => 120,
            .year => 1460,
        };
        _ = controls.inputBox(c, &h.search, .{ .icon = "magnifyingglass", .placeholder = "Filter runs", .size = .sm });
        {
            const row = page.row(c);
            defer row.end();
            _ = controls.segmentedOf(c, Range, &.{
                .{ .label = "Today" },
                .{ .label = "Week" },
                .{ .label = "Month" },
                .{ .label = "Year", .tooltip = "Kept only on the server" },
            }, &h.range, .{ .label = "Range" });
            _ = controls.chip(c, "Mine only", &h.mine, .{});
            _ = controls.chip(c, "Over 1 GB", &h.large, .{ .swatch = t.warning });
        }
        {
            var strip = controls.tabStripOpen(c, &.{
                .{ .label = "All runs", .count = total },
                .{ .label = "Failed", .count = total / 14, .alert = true },
                .{ .label = "Running", .loading = true },
            }, &h.tab, .{ .label = "Runs" });
            _ = controls.button(c, "Export", .{ .size = .xs, .variant = .ghost, .icon = "square.and.arrow.up" });
            _ = strip.end();
        }
        const q = h.search.text();
        var shown: usize = 0;
        for (runs) |r| {
            if (h.tab == 1 and r.kind != .failed) continue;
            if (h.tab == 2 and r.kind != .running) continue;
            if (h.mine and !r.mine) continue;
            if (h.large and r.bytes < 1_000_000_000) continue;
            if (q.len > 0 and std.ascii.findIgnoreCase(r.folder, q) == null and std.ascii.findIgnoreCase(r.when, q) == null) continue;
            shown += 1;
            const row = ui.div(c).row().wFull().gap(12).itemsCenter().py(2);
            defer row.end();
            {
                const cell = ui.div(c).w(96);
                defer cell.end();
                switch (r.kind) {
                    .done => controls.pill(c, "DONE", .{ .status = .success }),
                    .failed => controls.pill(c, "FAILED", .{ .status = .danger }),
                    .running => controls.pill(c, "RUNNING", .{ .lead = .{ .dot = .{} } }),
                }
            }
            {
                const cell = ui.div(c).w(130);
                defer cell.end();
                ui.text(c, r.when, .{ .size = 13 });
            }
            {
                const cell = ui.div(c).wFull();
                defer cell.end();
                ui.text(c, r.folder, .{ .size = 13, .mono = true, .color = t.muted });
            }
            ui.text(c, if (r.bytes == 0) "—" else format.size(c, r.bytes), .{ .size = 12, .mono = true, .color = t.muted });
        }
        if (shown == 0) ui.text(c, "No run matches.", .{ .size = 13, .color = t.muted });
    }

    /// A plain tab strip, over what the chosen tab shows.
    fn details(h: *History, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Tab strip", "Tabs on their own: what the run's details show.");
        defer s.end();
        _ = controls.tabStrip(c, &detail_tabs, &h.detail, .{ .label = "Run details" });
        ui.text(c, detail_text[h.detail], .{ .size = 13, .color = t.muted, .mono = h.detail == 2, .wrap = true });
    }

    /// Checkboxes, one over the others, and switches.
    fn onOff(h: *History, c: *ui.Context) void {
        const s = page.section(c, "Checkbox and toggle", "On or off: the folders to back up, under one for them all, and switches; one can't be used on this computer.");
        defer s.end();
        const row = ui.div(c).row().gap(48);
        defer row.end();
        {
            const col = ui.div(c).column().itemsStart();
            defer col.end();
            const on = std.mem.count(bool, &h.folders, &.{true});
            var all = on == h.folders.len;
            if (controls.checkbox(c, "Every folder", &all, .{ .mixed = on > 0 and !all })) h.folders = @splat(all);
            const under = ui.div(c).column().itemsStart().pl(24);
            defer under.end();
            for ([_][]const u8{ "Documents", "Pictures", "Projects" }, &h.folders) |name, *f| _ = controls.checkbox(c, name, f, .{});
        }
        const col = ui.div(c).column().itemsStart();
        defer col.end();
        _ = controls.toggle(c, "Back up every hour", &h.hourly, .{});
        _ = controls.toggle(c, "Use cellular data", &h.cellular, .{ .disabled = true, .tooltip = "This computer has no cellular radio" });
    }

    /// The other choices: a segmented group with icons, cards and swatches.
    fn choices(h: *History, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        {
            const s = page.section(c, "Segmented", "With icons: how the snapshots are listed; Timeline isn't offered yet.");
            defer s.end();
            _ = controls.segmented(c, &listings, &h.listing, .{ .label = "List snapshots as" });
        }
        {
            const s = page.section(c, "Card choice", "Cards of the app's own content: how long to keep the snapshots.");
            defer s.end();
            var cc = controls.cardChoice(c, &plans, &h.plan, .{ .cell_width = 170, .label = "Keep snapshots for" });
            while (cc.next()) |i| {
                ui.text(c, plans[i], .{ .size = 13, .weight = .semibold });
                ui.text(c, plan_notes[i], .{ .size = 11, .color = t.muted });
            }
            _ = cc.end();
        }
        {
            const s = page.section(c, "Swatches", "A color to pick: the label the off-site runs are tagged with.");
            defer s.end();
            const row = page.row(c);
            defer row.end();
            _ = controls.swatches(c, &colors, &h.color, .{ .label = "Label color" });
            if (h.color) |i| controls.pill(c, "OFF-SITE", .{ .color = colors[i].color });
        }
    }
};
