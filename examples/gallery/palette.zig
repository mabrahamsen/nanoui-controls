//! The gallery's command palette: ⌘K (Ctrl+K off the Mac) lists its
//! views to go to, under "Go to", and a few actions: fold or open the
//! Charts group, narrow or widen the sidebar (also ⌘\), load the counts
//! again, and switch to another look (⌘⇧L steps to the next). "More to
//! come" is listed but can't be chosen yet. The items are built only
//! while the palette is shown, each paired by its index with what it
//! does.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const look_mod = @import("look.zig");

/// What an item does: shows a view, by the sidebar's key, or acts.
pub const Command = union(enum) {
    show: []const u8,
    fold_charts,
    narrow_sidebar,
    reload_counts,
    look: look_mod.Look,
    none,
};

/// The key that narrows and widens the sidebar, which the gallery takes
/// itself too.
pub const narrow_key: ui.Shortcut = .{ .key = '\\', .cmd = true };

const views = [_]struct { key: []const u8, title: []const u8, icon: []const u8, detail: []const u8 = "", keywords: []const u8 = "" }{
    .{ .key = "grid", .title = "Grid", .icon = "square.grid.3x3", .detail = "Ten thousand files", .keywords = "table files" },
    .{ .key = "grouped", .title = "Grouped", .icon = "list.bullet", .detail = "Pull requests", .keywords = "groups cards" },
    .{ .key = "form", .title = "Form", .icon = "slider.horizontal.3", .detail = "Settings", .keywords = "preferences" },
    .{ .key = "sidebar", .title = "Sidebar", .icon = "sidebar.left", .detail = "The sidebar's options" },
    .{ .key = "monitor", .title = "Monitor", .icon = "waveform.path.ecg", .detail = "Charts", .keywords = "cpu memory network" },
    .{ .key = "every", .title = "Every chart", .icon = "chart.bar.xaxis", .detail = "Charts" },
    .{ .key = "histories", .title = "Histories", .icon = "list.bullet", .detail = "Every chart" },
    .{ .key = "parts", .title = "Parts", .icon = "gauge.with.dots.needle.33percent", .detail = "Every chart" },
    .{ .key = "status", .title = "Status", .icon = "checklist", .detail = "A backup service", .keywords = "pills callouts" },
    .{ .key = "choices", .title = "Choices", .icon = "slider.horizontal.3", .detail = "A backup's history", .keywords = "chips tabs toasts" },
};

/// The most items listed.
pub const max = views.len + 4 + std.enums.values(look_mod.Look).len - 1;

/// The palette's items, and what each does, by the same index.
pub const List = struct {
    items: [max]controls.CommandPaletteItem = undefined,
    commands: [max]Command = undefined,
    n: usize = 0,

    fn add(l: *List, item: controls.CommandPaletteItem, command: Command) void {
        l.items[l.n] = item;
        l.commands[l.n] = command;
        l.n += 1;
    }
};

/// The items as the gallery stands: the Charts group folded or open, the
/// sidebar narrow or wide, and the looks it isn't in, the next with its
/// key.
pub fn list(out: *List, charts_open: bool, narrow: bool, look: look_mod.Look) []const controls.CommandPaletteItem {
    out.n = 0;
    for (views) |v| out.add(.{ .title = v.title, .detail = v.detail, .group = "Go to", .icon = v.icon, .keywords = v.keywords }, .{ .show = v.key });
    out.add(.{ .title = "More to come", .group = "Go to", .icon = "sparkles", .disabled = true }, .none);
    out.add(.{ .title = if (charts_open) "Fold Charts" else "Open Charts", .group = "Sidebar", .icon = if (charts_open) "chevron.up" else "chevron.down" }, .fold_charts);
    out.add(.{ .title = if (narrow) "Widen the sidebar" else "Narrow the sidebar", .group = "Sidebar", .icon = "sidebar.left", .key = narrow_key, .keywords = "icons" }, .narrow_sidebar);
    out.add(.{ .title = "Load the counts again", .group = "Sidebar", .icon = "arrow.clockwise", .keywords = "reload refresh" }, .reload_counts);
    var other = look.next();
    while (other != look) : (other = other.next()) {
        const first = other == look.next();
        out.add(.{ .title = other.name(), .group = "Look", .icon = "paintbrush", .key = if (first) look_mod.key else null, .keywords = "theme design shape square accent flat contrast" }, .{ .look = other });
    }
    return out.items[0..out.n];
}

/// Whether the view `key` is in the Charts group, and in its Every chart
/// branch.
pub fn inCharts(key: []const u8) bool {
    for ([_][]const u8{ "monitor", "every", "histories", "parts" }) |k| if (std.mem.eql(u8, k, key)) return true;
    return false;
}

pub fn inEvery(key: []const u8) bool {
    return std.mem.eql(u8, key, "histories") or std.mem.eql(u8, key, "parts");
}
