//! The gallery's Feedback view: what the controls say while something
//! happens. Its buttons raise toasts in the corner: "Delete a run" one
//! with Undo and a bar for how long it stays (the Edit menu's Undo, or
//! ⌘Z, does the same, and still does once the toast has gone), "Back up
//! now" one that fails and stays until it is closed, and "Save" one that,
//! pressed twice, shows once. A footer's height is kept clear of them, so
//! "Save schedule", which fails, can be pressed again. Spinners turn at a
//! few sizes. "Upload" counts the files with a bar that doesn't know how far along it is, then fills
//! one that does; a check of the repository runs on without knowing.
//! Placeholders stand in for the snapshots while they load, again on
//! "Load again". Rest the pointer on the buttons and the pill for their
//! tooltips: "Verify" says why it can't be pressed while it runs, in a
//! hint.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");
const format = controls.format;

pub const Feedback = struct {
    toasts: controls.Toasts = .{},
    /// The runs in the Trash, those put back that Redo moves there again,
    /// and the toast that says so.
    trashed: usize = 0,
    put_back: usize = 0,
    trash_toast: u32 = 0,
    /// When the upload started, or null before it is pressed.
    upload_at: ?f64 = null,
    /// When the snapshots began to load, or null before the view is
    /// first shown.
    load_at: ?f64 = null,
    /// When the repository's check started, or null while it isn't
    /// running.
    verify_at: ?f64 = null,

    const undo_tag = 1;
    /// How long the upload counts its files, then sends them, in seconds.
    const counting = 1.5;
    const sending = 5.0;
    const upload_bytes: u64 = 4_213_000_000;
    /// How long the snapshots and the check take, in seconds.
    const loading = 1.8;
    const verifying = 3.0;

    const Snapshot = struct { name: []const u8, when: []const u8, bytes: u64 };
    const snapshots = [_]Snapshot{
        .{ .name = "daily 2026-12-14", .when = "Today at 3:00", .bytes = 4_213_000_000 },
        .{ .name = "daily 2026-12-13", .when = "Yesterday at 3:00", .bytes = 4_188_000_000 },
        .{ .name = "weekly 2026-12-08", .when = "Monday at 3:00", .bytes = 4_020_000_000 },
    };

    pub fn view(x: *Feedback, c: *ui.Context) void {
        const whole = ui.div(c).column().sizeFull();
        defer whole.end();
        {
            const body = ui.div(c).column().wFull().h(0).grow();
            defer body.end();
            const p = page.open(c, "Feedback", "What the controls say while something happens.");
            defer p.end();
            x.toastsSection(c);
            spinners(c);
            x.progressSection(c);
            x.placeholders(c);
            x.tooltips(c);
        }
        // The toasts stay over the footer, so one that stays leaves its
        // buttons to click.
        const footer_height = x.footer(c);
        if (controls.toasts(c, &x.toasts, .{ .insets = .{ .bottom = footer_height } })) |hit| if (hit.tag == undo_tag) x.undo();
        // After what else in the view takes keys: the menu's steps.
        c.offerUndo(.{
            .undo = if (x.trashed > 0) "Delete Run" else null,
            .redo = if (x.put_back > 0) "Delete Run" else null,
        });
        if (x.trashed > 0 and c.shortcut(ui.undoShortcut(.undo))) x.undo();
        if (x.put_back > 0 and c.shortcut(ui.undoShortcut(.redo))) {
            x.put_back -= 1;
            x.trash();
        }
    }

    /// Moves a run to the Trash, and says so.
    fn trash(x: *Feedback) void {
        x.trashed += 1;
        x.trash_toast = x.toasts.show("Moved a run to the Trash.", .{ .action = "Undo", .tag = undo_tag, .time_bar = true });
    }

    /// Puts the last run back, from the toast or the menu.
    fn undo(x: *Feedback) void {
        if (x.trashed == 0) return;
        x.trashed -= 1;
        x.put_back += 1;
        x.toasts.close(x.trash_toast);
    }

    pub fn deinit(_: *Feedback) void {}

    /// The view's footer, its buttons raising toasts over it; returns its
    /// height.
    fn footer(x: *Feedback, c: *ui.Context) f32 {
        const t = controls.custom.tokens(c);
        ui.div(c).wFull().h(1).bg(t.border).end();
        const foot = page.row(c).px(28).py(10);
        defer foot.end();
        ui.text(c, "The schedule has changes", .{ .size = 13, .color = t.muted });
        if (controls.button(c, "Save schedule", .{ .size = .sm, .variant = .primary }).clicked) _ = x.toasts.show("The server didn't answer.", .{ .status = .danger, .title = "Schedule not saved", .seconds = 0 });
        if (controls.button(c, "Revert", .{ .size = .sm }).clicked) _ = x.toasts.show("Put the schedule back.", .{});
        return if (controls.custom.lastSize(c, foot.index)) |s| s.h + 1 else 0;
    }

    fn toastsSection(x: *Feedback, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Toasts", "Messages in the corner: one with Undo, one that fails and stays, and one pressed twice that shows once.");
        defer s.end();
        const row = page.row(c);
        defer row.end();
        if (controls.button(c, "Delete a run", .{ .size = .sm, .icon = "trash" }).clicked) {
            x.put_back = 0;
            x.trash();
        }
        if (controls.button(c, "Back up now", .{ .size = .sm }).clicked) _ = x.toasts.show("The repository is locked by another client.", .{ .status = .danger, .title = "Backup failed", .seconds = 0 });
        if (controls.button(c, "Save", .{ .size = .sm }).clicked) _ = x.toasts.show("Saved.", .{ .status = .success });
        if (x.trashed > 0) ui.text(c, c.print("{d} run{s} in the Trash.", .{ x.trashed, if (x.trashed == 1) "" else "s" }), .{ .size = 12, .color = t.muted });
    }

    fn spinners(c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Spinners", "While something is awaited: at 12, 16 and 24 points, and in the accent.");
        defer s.end();
        const row = page.row(c);
        defer row.end();
        const Item = struct { size: f32, text: []const u8, accent: bool = false };
        const items = [_]Item{
            .{ .size = 12, .text = "Listing" },
            .{ .size = 16, .text = "Connecting" },
            .{ .size = 24, .text = "Restoring" },
            .{ .size = 16, .text = "Syncing", .accent = true },
        };
        for (items) |it| {
            const cell = ui.div(c).row().gap(8).itemsCenter().pr(14);
            defer cell.end();
            // Beside words that say so, a spinner needs no name of its own.
            controls.spinner(c, .{ .size = it.size, .color = if (it.accent) t.primary else null });
            ui.text(c, it.text, .{ .size = 13, .color = t.muted });
        }
    }

    fn progressSection(x: *Feedback, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Progress", "An upload that counts its files first, not knowing how far along it is, then knows; and a check that never does.");
        defer s.end();
        const both = ui.div(c).column().wFull().gap(20);
        defer both.end();
        {
            const row = ui.div(c).row().wFull().gap(12).itemsCenter();
            defer row.end();
            const col = ui.div(c).column().wFull().gap(6);
            {
                defer col.end();
                const elapsed: f64 = if (x.upload_at) |at| c.time - at else 0;
                if (x.upload_at == null) {
                    ui.text(c, "Snapshot not uploaded", .{ .size = 13 });
                    controls.progress(c, 0, .{ .label = "Uploading" });
                    ui.text(c, c.print("{s} to send", .{format.size(c, upload_bytes)}), .{ .size = 12, .color = t.muted });
                } else if (elapsed < counting) {
                    c.frameIn(0.1);
                    ui.text(c, "Counting files…", .{ .size = 13 });
                    controls.progress(c, null, .{ .label = "Counting files" });
                    ui.text(c, "How much to send isn't known yet", .{ .size = 12, .color = t.muted });
                } else {
                    const done: f32 = @floatCast(@min(1, (elapsed - counting) / sending));
                    if (done < 1) c.frameIn(0.1);
                    const sent: u64 = @intFromFloat(@as(f64, @floatFromInt(upload_bytes)) * done);
                    ui.text(c, if (done < 1) "Uploading the snapshot…" else "Uploaded", .{ .size = 13 });
                    controls.progress(c, done, .{ .label = "Uploading", .color = if (done < 1) null else t.success });
                    ui.text(c, c.print("{s} of {s}", .{ format.size(c, sent), format.size(c, upload_bytes) }), .{ .size = 12, .color = t.muted, .mono = true });
                }
            }
            const busy = if (x.upload_at) |at| c.time - at < counting + sending else false;
            if (controls.button(c, if (x.upload_at == null) "Upload" else "Upload again", .{ .size = .sm, .disabled = busy }).clicked) x.upload_at = c.time;
        }
        {
            const col = ui.div(c).column().wFull().gap(6);
            defer col.end();
            ui.text(c, "Checking the repository…", .{ .size = 13 });
            controls.progress(c, null, .{ .height = 3, .label = "Checking the repository" });
        }
    }

    fn placeholders(x: *Feedback, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Placeholders", "Rows standing in for the snapshots while they load.");
        defer s.end();
        const at = x.load_at orelse c.time;
        x.load_at = at;
        const waiting = c.time - at < loading;
        {
            const card = controls.custom.surface(c, .{}, .{ .fill = t.surface, .border = t.border });
            defer card.end();
            for (snapshots, 0..) |snap, i| {
                // A line between the rows.
                if (i > 0) ui.div(c).wFull().h(1).bg(t.border).end();
                const row = ui.div(c).row().wFull().px(12).py(10).gap(10).itemsCenter();
                defer row.end();
                if (waiting) {
                    controls.placeholder(c, .{ .width = .{ .px = 28 }, .height = 28, .radius = 8 });
                    const lines = ui.div(c).column().wFull().gap(6);
                    controls.placeholder(c, .{ .width = .{ .px = 160 }, .height = 11 });
                    controls.placeholder(c, .{ .width = .{ .px = 100 }, .height = 9 });
                    lines.end();
                    controls.placeholder(c, .{ .width = .{ .px = 56 }, .height = 11 });
                } else {
                    controls.iconTile(c, "clock.arrow.circlepath", .{ .size = 28 });
                    const lines = ui.div(c).column().wFull().gap(2);
                    ui.text(c, snap.name, .{ .size = 13, .mono = true });
                    ui.text(c, snap.when, .{ .size = 11, .color = t.muted });
                    lines.end();
                    ui.text(c, format.size(c, snap.bytes), .{ .size = 12, .color = t.muted, .mono = true });
                }
            }
        }
        if (waiting) c.frameIn(0.1);
        if (controls.button(c, "Load again", .{ .size = .sm, .disabled = waiting }).clicked) x.load_at = c.time;
    }

    fn tooltips(x: *Feedback, c: *ui.Context) void {
        const s = page.section(c, "Tooltips and hints", "Rest the pointer on each: what a box is, or why it can't be used now.");
        defer s.end();
        const row = page.row(c);
        defer row.end();
        _ = controls.button(c, "Back up", .{ .size = .sm, .variant = .primary, .tooltip = "Backs up what changed since the last snapshot" });
        _ = controls.iconButton(c, "arrow.clockwise", .{ .size = .sm, .tooltip = "Refresh" });
        _ = controls.iconButton(c, "square.and.arrow.up", .{ .size = .sm, .tooltip = "Share the repository's address" });
        controls.pill(c, "E2E", .{ .shape = .box, .tooltip = "Encrypted end to end", .value_text = "Encrypted end to end" });
        const verifying_now = if (x.verify_at) |at| c.time - at < verifying else false;
        if (!verifying_now) x.verify_at = null;
        const verify = controls.button(c, "Verify", .{ .size = .sm, .disabled = verifying_now });
        controls.hint(c, verify, if (verifying_now) "Verifying already" else "", .{});
        if (verify.clicked) x.verify_at = c.time;
        if (verifying_now) {
            c.frameIn(0.1);
            controls.spinner(c, .{ .size = 14, .label = "Verifying" });
        }
    }
};
