//! The gallery's form: a settings pane of controls in rows, a
//! row of swatches to pick a color from, and properties to read. Leave
//! the name empty to see an error in place of its hint; rest on the ⓘ by
//! "Keep latest" for more; switch off backups to dim the rows that
//! depend on them; open "Advanced", which folds; click "Repository",
//! which leads somewhere. The host and the version can be selected and
//! copied, and the path, cut short, shows whole in a tooltip. Its last
//! section is a danger zone.
//! Narrow the window (or widen the sidebar) and the labels go above
//! their controls. Above the form, put its labels at the end of their
//! column, by their controls, draw lines between its rows, put each
//! heading's rows in a card under it, or its controls at the rows' ends.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const stepper = @import("stepper.zig").stepper;
const page = @import("page.zig");

pub const Settings = struct {
    name: ui.TextBuffer = .{},
    color: ?usize = 3,
    keep: f64 = 10,
    every: usize = 1,
    notify: bool = true,
    backups: bool = true,
    labels_at_end: bool = false,
    lines: bool = true,
    cards: bool = true,
    controls_at_end: bool = true,
    advanced: bool = false,
    compression: usize = 1,
    limit: f64 = 0,
    opened: usize = 0,
    deleted: usize = 0,

    const periods = [_]controls.Choice{ .{ .label = "Hour" }, .{ .label = "Day" }, .{ .label = "Week" } };
    const compressions = [_]controls.Choice{ .{ .label = "None" }, .{ .label = "Fast" }, .{ .label = "Small" } };
    const colors = [_]controls.Swatch{
        .{ .color = .hex(0xef4444), .label = "Red" },
        .{ .color = .hex(0xf59e0b), .label = "Amber" },
        .{ .color = .hex(0x22c55e), .label = "Green" },
        .{ .color = .hex(0x3b82f6), .label = "Blue" },
        .{ .color = .hex(0xa855f7), .label = "Purple" },
        .{ .color = .hex(0xec4899), .label = "Pink" },
    };

    /// Frees what it owns: the name field's text.
    pub fn deinit(s: *Settings) void {
        s.name.deinit();
    }

    pub fn view(s: *Settings, c: *ui.Context) void {
        const p = page.open(c, "Form", "A settings pane: controls in rows under headings, with hints, an error, a section that folds and a danger zone.");
        defer p.end();
        {
            const row = page.row(c);
            defer row.end();
            _ = controls.checkbox(c, "Labels by their controls", &s.labels_at_end, .{});
            _ = controls.checkbox(c, "Lines between rows", &s.lines, .{});
            _ = controls.checkbox(c, "Sections as cards", &s.cards, .{});
            _ = controls.checkbox(c, "Controls at the end", &s.controls_at_end, .{});
        }
        // No wider than a settings pane is.
        const pane = ui.div(c).column().wFull().maxW(620);
        defer pane.end();
        var f = controls.form(c, .{ .label_align = if (s.labels_at_end) .end else .start, .row_lines = s.lines, .grouped = s.cards, .control_align = if (s.controls_at_end) .end else .start, .size = .sm, .stack_below = 420 });
        f.heading("Account", .{ .description = "How you appear to others on this computer." });
        {
            const empty = s.name.text().len == 0;
            const r = f.row("Name", .{ .required = true, .hint = "As others see it.", .err = if (empty) "A name is required." else "" });
            _ = ui.textField(c, &s.name, .{ .placeholder = "Your name", .width = .{ .px = 220 } });
            r.end();
        }
        {
            const r = f.row("Highlight", .{ .hint = if (s.color) |i| colors[i].label else "None" });
            _ = controls.swatches(c, &colors, &s.color, .{ .size = .sm });
            r.end();
        }
        f.heading("Backups", .{ .description = "How often to back up, and how many snapshots to keep." });
        {
            const r = f.row("Back up", .{});
            _ = controls.toggle(c, "", &s.backups, .{});
            r.end();
        }
        const off = !s.backups;
        {
            const r = f.row("Keep latest", .{ .hint = "Snapshots to keep, newest first.", .info = "Older snapshots are deleted after each backup, once this many newer ones are kept.", .disabled = off });
            _ = stepper(c, &s.keep, .{ .min = 1, .max = 100, .label = "Keep latest", .disabled = off });
            r.end();
        }
        {
            const r = f.row("Every", .{ .disabled = off });
            _ = controls.segmented(c, &periods, &s.every, .{ .label = "Every", .disabled = off });
            r.end();
        }
        {
            const r = f.row("Notify when done", .{ .disabled = off });
            _ = controls.toggle(c, "", &s.notify, .{ .disabled = off });
            r.end();
        }
        f.note("Snapshots older than a year are thinned to one a month.");
        if (f.foldingHeading("Advanced", &s.advanced, .{ .description = "Rarely needed: how snapshots are packed and sent." })) {
            {
                const r = f.row("Compression", .{});
                _ = controls.segmented(c, &compressions, &s.compression, .{ .label = "Compression" });
                r.end();
            }
            {
                const r = f.row("Upload limit", .{ .hint = "In MB/s; 0 for none." });
                _ = stepper(c, &s.limit, .{ .min = 0, .max = 1000, .step = 5, .label = "Upload limit" });
                r.end();
            }
        }
        f.heading("This computer", .{});
        f.property("Version", "1.4.2", .{ .mono = true, .selectable = true });
        f.property("Host", "studio.local", .{ .mono = true, .selectable = true });
        f.property("Path", "/Volumes/Backup/kopia/repositories/studio/snapshots/latest", .{ .mono = true, .wrap = false });
        if (f.link("Repository", "studio", .{})) s.opened += 1;
        if (s.opened > 0) f.note(c.print("Opened the repository's settings {d} times.", .{s.opened}));
        f.heading("Danger zone", .{ .status = .danger, .description = "These can't be undone." });
        {
            const r = f.row("Snapshots", .{ .hint = if (s.deleted > 0) c.print("Deleted {d} times; there were none to delete.", .{s.deleted}) else "" });
            if (controls.button(c, "Delete all", .{ .variant = .danger, .size = .sm }).clicked) s.deleted += 1;
            r.end();
        }
        f.end();
    }
};

pub fn init() Settings {
    var s: Settings = .{};
    s.name.set("Ada Lovelace");
    return s;
}
