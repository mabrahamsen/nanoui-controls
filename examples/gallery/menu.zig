//! The gallery's context menu, its own: a few rows over the window where
//! the pointer was right-clicked, for the grid's files and the sidebar's
//! rows. A row is a button, reached by Tab and pressed by Enter or Space;
//! choosing one, Escape or a click outside the menu closes it. Drawn from
//! `ui.div`, the theme's colors and the controls' ring, as an app draws
//! a control of its own.
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const custom = controls.custom;

pub const Item = struct {
    label: []const u8 = "",
    /// An SF Symbol before the label.
    icon: []const u8 = "",
    /// A shortcut's text, at the row's end ("⌘A").
    shortcut: []const u8 = "",
    /// An action that destroys, in the danger color.
    danger: bool = false,
    /// A line between groups of rows; the rest is ignored.
    separator: bool = false,
};

/// Over the page, under the toasts and tooltips.
const layer = 20;
const width = 220;
const pad = 5;
const row_height = 28;
const separator_height = 9;
/// Kept from the window's edges.
const margin = 4;

pub const Menu = struct {
    open: bool = false,
    /// Where it was opened, in the window.
    at: ui.Point = .{},
    /// Opened this frame: the click that opened it isn't one outside it.
    fresh: bool = false,

    /// Opens it where the pointer is: on a row's `secondary_clicked`.
    pub fn show(m: *Menu, c: *ui.Context) void {
        m.* = .{ .open = true, .at = c.input.mouse, .fresh = true };
        c.changed = true;
    }

    pub fn close(m: *Menu, c: *ui.Context) void {
        if (!m.open) return;
        m.open = false;
        c.changed = true;
    }

    /// Draws it while it is open, or fading out, as `key`: the index of
    /// the row chosen, which closes it.
    pub fn draw(m: *Menu, c: *ui.Context, key: []const u8, items: []const Item) ?usize {
        const t = custom.tokens(c);
        var h: f32 = 2 * pad;
        var icons = false;
        for (items) |item| {
            h += if (item.separator) separator_height else row_height;
            icons = icons or item.icon.len > 0;
        }
        // At the pointer, kept in the window: above it where there is no
        // room below.
        const x = @max(margin, @min(m.at.x, c.size.w - width - margin));
        const y = @max(margin, if (m.at.y + h > c.size.h - margin) m.at.y - h else m.at.y);
        if (m.open and !m.fresh) {
            const inside = c.input.mouse.x >= x and c.input.mouse.x < x + width and c.input.mouse.y >= y and c.input.mouse.y < y + h;
            if ((c.input.pressed or c.input.secondary) and !inside) m.close(c);
            if (c.shortcut(.{ .key = ui.Shortcut.escape })) m.close(c);
        }
        m.fresh = false;
        const f = ui.motion.present(c, key, m.open, .{
            .initial = .{ .opacity = 0, .scale = 0.97, .y = -4 },
            .exit = .{ .opacity = 0 },
            .transition = .{ .spring = ui.motion.Spring.snappy },
        }) orelse return null;
        const panel = ui.div(c).fixed().offset(x, y).layer(layer).column().w(width).p(pad)
            .rounded(t.radius + 2).bg(t.popover).border(t.border)
            .shadow(.{ .color = t.shadow.alpha(0.9), .blur = 24, .y = 8 }).occlude().motion(f);
        defer panel.end();
        ui.access.describe(c, panel.index, .{ .role = .popover, .label = "Menu" });
        var chosen: ?usize = null;
        for (items, 0..) |item, i| {
            ui.keyInt(c, i);
            if (item.separator) {
                const line = ui.div(c).wFull().h(separator_height).column().justifyCenter();
                defer line.end();
                ui.div(c).wFull().h(1).bg(t.border).end();
                continue;
            }
            var row = ui.div(c).row().wFull().h(row_height).px(8).gap(8).itemsCenter().rounded(@max(0, t.radius - 2)).control();
            const it = custom.button(c, row.index, .{ .disabled = !m.open });
            if (it.hovered) row = row.bg(if (item.danger) t.danger.alpha(0.12) else t.surface_hover);
            if (custom.showRing(c, it.focused)) row = row.border(custom.ring(c)).borderW(custom.ringWidth(c));
            defer row.end();
            ui.access.describe(c, row.index, .{ .role = .button, .label = item.label });
            const ink = if (item.danger) t.danger else t.foreground;
            if (icons) {
                const box = ui.div(c).w(16).center();
                defer box.end();
                if (item.icon.len > 0) ui.icon(c, item.icon, .{ .size = 13, .color = if (item.danger) t.danger else t.muted });
            }
            ui.text(c, item.label, .{ .size = custom.textSize(.sm), .color = ink });
            ui.spacer(c);
            if (item.shortcut.len > 0) ui.text(c, item.shortcut, .{ .size = custom.textSize(.xs), .color = t.muted });
            if (it.clicked) chosen = i;
        }
        if (chosen != null) m.close(c);
        return chosen;
    }
};
