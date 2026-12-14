//! The gallery's Status view: a backup service seen at a glance. A
//! header names it, its tile green while it runs, with pills that say how
//! it stands and "Stop server", which stops it; then its pane is a notice
//! until "Start server" connects it again. A row of compact readings says
//! what it last did, in sizes and times as `format` writes them; pills
//! show each status and shape; callouts say what needs a look (close the
//! warning, or bring it back with "Show the warning"); panels group its
//! settings, two side by side and one that folds; and icon tiles show
//! the machines it backs up, lit while they are current.
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");
const format = controls.format;

pub const Backups = struct {
    server: enum { running, stopped, connecting } = .running,
    warning: bool = true,
    advanced: bool = false,
    since: f64 = 0,
    /// The readings, as the last backup left them.
    files: u64 = 312_480,
    bytes: u64 = 4_213_000_000,
    took: i64 = 42 * 60 + 7,
    ago: i64 = 12 * 60,

    /// The server's name, in the header.
    const server_name = "Office server";

    pub fn view(b: *Backups, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const p = page.open(c, "Status", "How a backup service stands, at a glance.");
        defer p.end();
        // Connecting takes a moment, as a server's answer would.
        if (b.server == .connecting) {
            if (c.time - b.since > 1.5) b.server = .running else c.frameIn(0.1);
        }
        {
            const bar = controls.header(c, .{ .icon = "internaldrive", .title = "Backups", .subtitle = "~/Documents to " ++ server_name, .subtitle_mono = true, .status = if (b.server == .running) .success else .warning });
            defer bar.end();
            switch (b.server) {
                .running => controls.pill(c, "RUNNING", .{ .status = .success, .lead = .{ .dot = .{ .dim = @mod(c.time, 2) > 1.4 } } }),
                .stopped => controls.pill(c, "STOPPED", .{ .status = .warning }),
                .connecting => controls.pill(c, "CONNECTING", .{ .lead = .{ .icon = .{ .name = "arrow.clockwise" } } }),
            }
            if (b.server == .running) c.frameIn(0.2);
            controls.pill(c, "E2E", .{ .shape = .box, .tooltip = "Encrypted end to end", .value_text = "Encrypted end to end" });
            const label = switch (b.server) {
                .running => "Stop server",
                .stopped => "Start server",
                .connecting => "Connecting…",
            };
            if (controls.button(c, label, .{ .size = .sm, .disabled = b.server == .connecting }).clicked) b.toggle(c);
        }
        if (b.server != .running) {
            const n = controls.noticeOpen(c, .{
                .loading = b.server == .connecting,
                .icon = "network",
                .title = if (b.server == .connecting) "Connecting" else "Server stopped",
                .description = if (b.server == .connecting) "Asking the server how the backups stand." else "Nothing is backed up while it is stopped. Start it to back up again.",
                .status = if (b.server == .connecting) .neutral else .warning,
                .announce = true,
            });
            defer n.end();
            if (b.server == .stopped and controls.button(c, "Start server", .{ .variant = .primary, .size = .sm }).clicked) b.toggle(c);
            return;
        }
        {
            const s = page.section(c, "Readings", "What the last backup did, in sizes, counts and times as people read them.");
            defer s.end();
            var f = controls.flow(c, 110, .{ .gap = 16 });
            defer f.end();
            const reading: controls.StatOptions = .{ .size = .xs, .card = null, .mono = true };
            f.stat("FILES", format.grouped(c, b.files), reading);
            f.stat("SIZE", format.size(c, b.bytes), reading);
            f.stat("TOOK", format.clock(c, b.took), reading);
            f.stat("LAST", format.ago(c, b.ago, .{}), reading);
            f.stat("SPEED", format.rate(c, @as(f64, @floatFromInt(b.bytes)) / @as(f64, @floatFromInt(b.took))), reading);
        }
        {
            const s = page.section(c, "Pills", "A word on how something stands: each status, a badge, a lead dot or icon, and figures that line up.");
            defer s.end();
            const row = page.row(c);
            defer row.end();
            controls.pill(c, "ZSTD", .{});
            controls.pill(c, "FAST", .{ .status = .info });
            controls.pill(c, "VERIFIED", .{ .status = .success, .lead = .{ .icon = .{ .name = "checkmark" } } });
            controls.pill(c, "3 DAYS BEHIND", .{ .status = .warning });
            controls.pill(c, "FAILED", .{ .status = .danger, .lead = .{ .dot = .{} } });
            controls.pill(c, "v0.18.0", .{ .mono = true, .shape = .box });
            controls.pill(c, "Retention", .{ .size = .sm, .lead = .{ .icon = .{ .name = "clock" } } });
        }
        {
            const s = page.section(c, "Callouts", "What needs a look: a note, and a warning to close and bring back.");
            defer s.end();
            _ = controls.callout(c, "Snapshots are kept for 30 days, then pruned.", .{});
            if (b.warning) {
                if (controls.callout(c, "~/Projects/old-site doesn't exist any more, so it is skipped.", .{ .status = .warning, .title = "Missing folder", .closable = true })) b.warning = false;
            } else if (controls.button(c, "Show the warning", .{ .size = .sm, .variant = .ghost }).clicked) b.warning = true;
        }
        {
            const s = page.section(c, "Panels", "Settings grouped under a title: two side by side, and one that folds.");
            defer s.end();
            {
                const row = ui.div(c).row().wFull().gap(12).itemsStart();
                defer row.end();
                {
                    const pn = controls.panel(c, .{ .title = "RETENTION", .card = .{ .width = .fill } });
                    defer pn.end();
                    ui.text(c, "Keep 10 snapshots", .{ .size = 13 });
                    ui.text(c, "and one a day for a month", .{ .size = 12, .color = t.muted });
                }
                {
                    const pn = controls.panel(c, .{ .title = "DANGER ZONE", .status = .danger, .card = .{ .width = .fill } });
                    defer pn.end();
                    ui.text(c, "Deleting the repository can't be undone.", .{ .size = 12, .wrap = true, .color = t.muted });
                    _ = controls.button(c, "Delete…", .{ .size = .sm, .variant = .danger });
                }
            }
            {
                const pn = controls.panel(c, .{ .title = "ADVANCED", .open = &b.advanced });
                defer pn.end();
                if (b.advanced) {
                    const h = controls.captionOpen(c, "COMPRESSION", .{ .aside = "zstd", .heading = false });
                    h.trailing();
                    controls.pill(c, "FAST", .{ .status = .info });
                    h.end();
                    var r = controls.calloutOpen(c, "Changing it starts a new repository.", .{ .status = .info, .plain = true });
                    _ = controls.button(c, "Learn more", .{ .size = .xs, .variant = .ghost });
                    _ = r.end();
                }
            }
        }
        {
            const s = page.section(c, "Icon tiles", "The machines backed up here: lit while they are current, glowing while one backs up.");
            defer s.end();
            const row = page.row(c);
            defer row.end();
            const Machine = struct { icon: []const u8, name: []const u8, state: []const u8, status: controls.Status = .neutral, lit: bool = true, glow: f32 = 0 };
            const machines = [_]Machine{
                .{ .icon = "laptopcomputer", .name = "Studio laptop", .state = "Backing up", .glow = 0.5 },
                .{ .icon = "desktopcomputer", .name = "Office Mac", .state = "Backed up", .status = .success },
                .{ .icon = "macmini", .name = "Build machine", .state = "3 days behind", .status = .warning },
                .{ .icon = "externaldrive", .name = "Archive disk", .state = "Not connected", .lit = false },
            };
            for (machines) |m| {
                const cell = ui.div(c).row().w(170).gap(10).itemsCenter();
                defer cell.end();
                controls.iconTile(c, m.icon, .{ .status = m.status, .lit = m.lit, .glow = m.glow, .label = c.print("{s}, {s}", .{ m.name, m.state }) });
                const lines = ui.div(c).column().gap(2);
                defer lines.end();
                ui.text(c, m.name, .{ .size = 13, .weight = .semibold });
                ui.text(c, m.state, .{ .size = 12, .color = t.muted });
            }
        }
    }

    pub fn deinit(_: *Backups) void {}

    fn toggle(b: *Backups, c: *ui.Context) void {
        b.server = if (b.server == .running) .stopped else .connecting;
        b.since = c.time;
    }
};
