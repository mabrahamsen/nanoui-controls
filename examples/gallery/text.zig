//! The gallery's Text view: typing, and renaming in place. A search box
//! narrows the snapshots as it is typed in, and its ✕ clears it; the
//! repository's password stays dots until the eye shows it, beside a
//! Paste button; the server's address is shown, not edited, in a field
//! that is disabled. The server's name is renamed in place: click it (or
//! Tab to it and press Enter), type and press Return, or Escape to put it
//! back; the server takes a moment to answer, and refuses a name with a
//! "/" in it. A note under it can be left empty. The times of day the
//! backups run are typed as chips: type "9:00," or paste several, press
//! Backspace in the empty field to remove the last; one that isn't a
//! time shows in red, and the server's own comes first, muted.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");

pub const Text = struct {
    search: ui.TextBuffer = .{},
    password: ui.TextBuffer = .{},
    show_password: bool = false,
    pasted: bool = false,
    address: ui.TextBuffer = .{},
    /// The server's name, and the field that renames it.
    name_store: [64]u8 = "Office server".* ++ @as([51]u8, @splat(0)),
    name_len: usize = "Office server".len,
    name_field: ui.TextBuffer = .{},
    /// A new name sent to the server, at `asked_at`, while it answers.
    asked: [64]u8 = undefined,
    asked_len: usize = 0,
    asking: bool = false,
    asked_at: f64 = 0,
    /// Why the server refused the last name.
    refusal: []const u8 = "",
    /// A note on the server, which may be empty.
    note_store: [128]u8 = undefined,
    note_len: usize = 0,
    note_field: ui.TextBuffer = .{},
    /// The times of day, kept here: what the field gives is the frame's.
    times: [8][16]u8 = undefined,
    lens: [8]u8 = undefined,
    n: usize = 0,
    started: bool = false,
    times_field: ui.TextBuffer = .{},

    const snapshots = [_][]const u8{ "daily 2026-12-14", "daily 2026-12-13", "weekly 2026-12-08", "weekly 2026-12-01", "monthly 2026-11-01" };

    pub fn view(x: *Text, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        if (!x.started) {
            x.address.set("backup.office.lan:8200");
            x.add("9:00");
            x.add("21:30");
            x.started = true;
        }
        const p = page.open(c, "Text", "Typing, and renaming in place.");
        defer p.end();
        {
            const s = page.section(c, "Input box", "A field in a frame: a search with its ✕, a password the eye shows, and one disabled.");
            defer s.end();
            // The fields' tops in line, whatever is under each.
            const row = ui.div(c).row().wFull().wrapRows(10).gap(16).itemsStart();
            defer row.end();
            {
                const col = ui.div(c).column().w(340).gap(10);
                defer col.end();
                _ = controls.inputBox(c, &x.search, .{ .icon = "magnifyingglass", .placeholder = "Search snapshots", .size = .sm });
                const q = x.search.text();
                const list = ui.div(c).column().gap(3).px(4);
                defer list.end();
                var shown: usize = 0;
                for (snapshots) |snap| {
                    if (q.len > 0 and std.ascii.findIgnoreCase(snap, q) == null) continue;
                    ui.text(c, snap, .{ .size = 12, .mono = true, .color = t.muted });
                    shown += 1;
                }
                if (shown == 0) ui.text(c, c.print("No snapshot matches “{s}”.", .{q}), .{ .size = 12, .color = t.muted });
            }
            {
                const col = ui.div(c).column().w(340).gap(10);
                defer col.end();
                const r = controls.inputBox(c, &x.password, .{ .icon = "lock", .placeholder = "Repository password", .label = "Repository password", .shown = &x.show_password, .paste = true, .size = .sm });
                if (r.pasted) x.pasted = true;
                if (r.field.changed) x.pasted = false;
                // An app reads its clipboard into the field on `pasted`;
                // the gallery only says that it would.
                if (x.pasted) ui.text(c, "Paste pressed: an app reads its clipboard into the field.", .{ .size = 12, .color = t.muted, .wrap = true });
                _ = controls.inputBox(c, &x.address, .{ .icon = "network", .label = "Server address", .mono = true, .size = .sm, .disabled = true });
            }
        }
        {
            const s = page.section(c, "Editable text", "Click the name, type and press Return: the server takes a moment, and refuses a “/”.");
            defer s.end();
            x.answer(c);
            const card = controls.custom.surface(c, .{}, .{ .fill = t.surface, .border = t.border, .px = 14, .py = 12 });
            defer card.end();
            const row = ui.div(c).row().wFull().itemsStart().gap(12);
            defer row.end();
            controls.iconTile(c, "server.rack", .{ .size = 40, .status = .success });
            const col = ui.div(c).column().wFull().gap(0);
            defer col.end();
            if (controls.editableText(c, x.name(), &x.name_field, .{ .label = "Server name", .size = .lg, .weight = .semibold, .pending = x.asking, .error_text = x.refusal })) |v| x.ask(c, v);
            if (controls.editableText(c, x.note_store[0..x.note_len], &x.note_field, .{ .label = "Note", .placeholder = "Add a note", .allow_empty = true, .spelling = true, .size = .sm, .edit_text = "Edit the note" })) |v| {
                x.note_len = @min(v.len, x.note_store.len);
                @memcpy(x.note_store[0..x.note_len], v[0..x.note_len]);
            }
        }
        {
            const s = page.section(c, "Chip input", "The times the backups run: type “9:00,” or paste several; one that isn't a time shows in red.");
            defer s.end();
            var shown: [8][]const u8 = undefined;
            var invalid: [8]bool = undefined;
            for (0..x.n) |i| {
                shown[i] = x.times[i][0..x.lens[i]];
                invalid[i] = std.mem.indexOfScalar(u8, shown[i], ':') == null;
            }
            const r = controls.chipInput(c, shown[0..x.n], &x.times_field, .{ .label = "Times", .placeholder = "9:00", .add_placeholder = "add a time", .invalid = invalid[0..x.n], .inherited = &.{"3:00"}, .inherited_note = "from the server's policy" });
            for (r.added) |v| x.add(v);
            if (r.removed) |i| {
                for (i..x.n - 1) |j| {
                    x.times[j] = x.times[j + 1];
                    x.lens[j] = x.lens[j + 1];
                }
                x.n -= 1;
            }
        }
    }

    pub fn deinit(x: *Text) void {
        x.search.deinit();
        x.password.deinit();
        x.address.deinit();
        x.name_field.deinit();
        x.note_field.deinit();
        x.times_field.deinit();
    }

    fn name(x: *const Text) []const u8 {
        return x.name_store[0..x.name_len];
    }

    /// Sends `v` to the server as its new name, cut to 64 bytes.
    fn ask(x: *Text, c: *ui.Context, v: []const u8) void {
        x.asked_len = @min(v.len, x.asked.len);
        @memcpy(x.asked[0..x.asked_len], v[0..x.asked_len]);
        x.asking = true;
        x.asked_at = c.time;
        x.refusal = "";
    }

    /// The server's answer to a new name, a moment after it was sent: it
    /// refuses one with a "/" in it, and takes the rest.
    fn answer(x: *Text, c: *ui.Context) void {
        if (!x.asking) return;
        if (c.time - x.asked_at < 1) return c.frameIn(0.1);
        x.asking = false;
        const v = x.asked[0..x.asked_len];
        if (std.mem.indexOfScalar(u8, v, '/') != null) {
            x.refusal = "A server's name can't have a \"/\" in it.";
            return;
        }
        @memcpy(x.name_store[0..v.len], v);
        x.name_len = v.len;
    }

    /// Keeps time `v`, cut to 16 bytes, if there is room.
    fn add(x: *Text, v: []const u8) void {
        if (x.n == x.times.len) return;
        const len = @min(v.len, 16);
        @memcpy(x.times[x.n][0..len], v[0..len]);
        x.lens[x.n] = @intCast(len);
        x.n += 1;
    }
};
