//! The gallery's Theme view: what a theme can set for the controls, set
//! live. A look sets all of it at once; then its corners, glows, capsule
//! ends, shadows, accent, contrast and light or dark change one at a
//! time, and every view takes them, this one's preview first: buttons,
//! pills, chips, a segmented control and a tab strip with counts, a
//! count of the app's own beside a built-in one, an input box, a panel with a meter and a progress bar, a callout and a
//! reading. "Back to the look" undoes what was changed by hand.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");
const look_mod = @import("look.zig");

pub const ThemeView = struct {
    search: ui.TextBuffer = .{},
    range: usize = 1,
    tab: usize = 0,
    errors: bool = true,
    warnings: bool = false,
    box: usize = 0,

    pub fn deinit(v: *ThemeView) void {
        v.search.deinit();
    }

    pub fn view(v: *ThemeView, c: *ui.Context, th: *look_mod.Theme) void {
        const p = page.open(c, "Theme", "What a theme can set for the controls, set here live: every view takes it.");
        defer p.end();
        {
            const s = page.section(c, "Look", "A look sets everything below at once; change any of it after.");
            defer s.end();
            var at: usize = @backingInt(th.look);
            var looks: [std.enums.values(look_mod.Look).len]controls.Choice = undefined;
            for (&looks, std.enums.values(look_mod.Look)) |*choice, l| choice.* = .{ .label = l.name() };
            const r = page.row(c);
            if (controls.segmented(c, &looks, &at, .{ .label = "Look" })) th.pick(std.enums.values(look_mod.Look)[at]);
            if (th.custom()) {
                controls.pill(c, "CHANGED", .{ .status = .info });
                if (controls.button(c, "Back to the look", .{ .size = .sm, .variant = .ghost }).clicked) th.pick(th.look);
            }
            r.end();
        }
        {
            const s = page.section(c, "Settings", "The shape is the app's, set with controls.setShape; the colors, the shadow and light or dark are the window theme's.");
            defer s.end();
            var f = controls.form(c, .{ .size = .sm, .row_lines = true, .grouped = true });
            defer f.end();
            {
                const r = f.row("Appearance", .{});
                _ = controls.segmentedOf(c, look_mod.Appearance, &.{ .{ .label = "System" }, .{ .label = "Light" }, .{ .label = "Dark" } }, &th.appearance, .{ .label = "Appearance" });
                r.end();
            }
            slider(c, &f, "Corners", "corner: how round the corners are; 0 is square.", &th.shape.corner, 0, 2);
            slider(c, &f, "Glows", "glow: how strongly what glows glows; 0 is none.", &th.shape.glow, 0, 2);
            {
                const r = f.row("Capsule ends", .{ .hint = "capsule: a pill's, a chip's, a count's ends, round or in the corners." });
                _ = controls.segmentedOf(c, controls.ShapeCapsule, &.{ .{ .label = "Round" }, .{ .label = "Corners" } }, &th.shape.capsule, .{ .label = "Capsule ends" });
                r.end();
            }
            slider(c, &f, "Shadows", "The theme's shadow color's opacity, times this; 0 is flat.", &th.shadow, 0, 1.5);
            {
                const r = f.row("Accent", .{});
                var colors: [look_mod.accents.len]controls.Swatch = undefined;
                const names = [_][]const u8{ "The theme's", "Green", "Violet", "Amber", "Rose" };
                for (&colors, look_mod.accents, names) |*sw, a, n| sw.* = .{ .color = a orelse c.theme.accent, .label = n };
                var chosen: ?usize = th.accent;
                if (controls.swatches(c, &colors, &chosen, .{ .size = .sm })) th.accent = chosen orelse 0;
                r.end();
            }
            {
                const r = f.row("Contrast", .{ .hint = "Edges and muted text darker, in the theme's colors alone." });
                _ = controls.toggle(c, "", &th.contrast, .{});
                r.end();
            }
        }
        {
            const s = page.section(c, "Preview", "A little of each family, in the theme as it is set.");
            defer s.end();
            v.preview(c);
        }
    }

    fn preview(v: *ThemeView, c: *ui.Context) void {
        {
            const r = page.row(c);
            defer r.end();
            _ = controls.button(c, "Save", .{ .variant = .primary, .size = .sm });
            _ = controls.button(c, "Cancel", .{ .size = .sm });
            _ = controls.button(c, "More", .{ .variant = .ghost, .size = .sm });
            _ = controls.button(c, "Delete", .{ .variant = .danger, .size = .sm });
            _ = controls.iconButton(c, "gearshape", .{ .label = "Settings", .tooltip = "Settings", .size = .sm });
        }
        {
            const r = page.row(c);
            defer r.end();
            controls.pill(c, "RUNNING", .{ .status = .success, .lead = .{ .dot = .{} } });
            controls.pill(c, "3 FAILING", .{ .status = .danger });
            controls.pill(c, "QUEUED", .{ .status = .warning });
            controls.pill(c, "E2E", .{ .shape = .box });
            _ = controls.chip(c, "Errors", &v.errors, .{});
            _ = controls.chip(c, "Warnings", &v.warnings, .{});
        }
        {
            const r = page.row(c);
            defer r.end();
            _ = controls.segmented(c, &.{ .{ .label = "Day" }, .{ .label = "Week", .count = 28 }, .{ .label = "Month" } }, &v.range, .{ .label = "Range" });
            _ = controls.inputBox(c, &v.search, .{ .icon = "magnifyingglass", .placeholder = "Filter runs", .size = .sm, .card = .{ .width = .{ .px = 220 } } });
        }
        _ = controls.tabStrip(c, &.{ .{ .label = "All runs", .count = 28 }, .{ .label = "Failed", .count = 2, .alert = true }, .{ .label = "Running" } }, &v.tab, .{ .label = "Runs" });
        {
            // A count of the app's own beside the controls' own, drawn
            // with `controls.custom`: its ends follow the shape as theirs do.
            const t = controls.custom.tokens(c);
            const r = page.row(c);
            defer r.end();
            ui.text(c, "Built in", .{ .size = controls.custom.textSize(.sm), .color = t.muted });
            _ = controls.segmented(c, &.{ .{ .label = "Inbox", .count = 12 }, .{ .label = "Sent" } }, &v.box, .{ .label = "Mailbox" });
            ui.text(c, "Your own", .{ .size = controls.custom.textSize(.sm), .color = t.muted });
            ownCount(c, "Inbox", 12);
        }
        {
            const r = ui.div(c).row().wFull().gap(12).itemsStart();
            defer r.end();
            {
                const box = ui.div(c).column().grow().gap(12);
                defer box.end();
                const pn = controls.panel(c, .{ .title = "LOAD" });
                defer pn.end();
                controls.meter(c, 0.62, .{ .segments = 16 });
                controls.progress(c, 0.4, .{});
            }
            {
                const box = ui.div(c).column().grow().gap(12);
                defer box.end();
                controls.stat(c, "Requests", "12,480", .{ .change = "+8%", .change_status = .success, .size = .sm });
            }
        }
        _ = controls.callout(c, "Snapshots are kept for 30 days, then pruned.", .{ .status = .info, .announce = false });
    }
};

/// A label and its count as an app might draw its own, its count in the
/// app's capsule (`controls.custom.capsule`), as the controls' counts are.
fn ownCount(c: *ui.Context, label: []const u8, n: usize) void {
    const t = controls.custom.tokens(c);
    const custom = controls.custom;
    const text = custom.textSize(.sm);
    const row = ui.div(c).row().itemsCenter().gap(6).px(12).py(5).rounded(custom.corner(t.radius)).border(t.border).bg(t.surface);
    defer row.end();
    ui.text(c, label, .{ .size = text, .color = t.foreground });
    const badge = custom.capsule(ui.div(c).px(6).py(1).bg(t.surface_hover).border(t.border), custom.corner(5));
    defer badge.end();
    ui.textf(c, .{ .size = custom.textSize(.xs), .weight = .semibold, .color = t.muted }, "{d}", .{n});
}

/// A row of `f` with a slider over `value`, from `min` to `max`, and the
/// value beside it.
fn slider(c: *ui.Context, f: *controls.Form, label: []const u8, hint: []const u8, value: *f32, min: f32, max: f32) void {
    const t = controls.custom.tokens(c);
    const r = f.row(label, .{ .hint = hint });
    defer r.end();
    const line = ui.div(c).row().gap(10).itemsCenter();
    defer line.end();
    _ = ui.slider(c, value, .{ .min = min, .max = max, .width = .{ .px = 180 }, .label = label });
    ui.text(c, c.print("{d:.2}", .{value.*}), .{ .size = controls.custom.textSize(.sm), .mono = true, .color = t.muted });
}
