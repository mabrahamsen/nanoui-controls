//! The gallery's Layout view: the controls that arrange a window's parts.
//! A splitter between a list of files and an editor, and another, across,
//! between the editor and a console under it: drag either, or click it
//! and use the arrow keys, and double-click it to put it back. A flow of
//! devices, tiles of one width that wrap as the window narrows; set their
//! width, or have them stretch to fill each row. A look kept as a
//! `Surface`, which an app's own box (`controls.custom.surface`), a panel
//! and a stat all take as their `card`: pick one and all three change.
//! And a pager over a list of invoices, shown a page at a time: click a
//! page, or click the pager and use Left and Right, Home and End.
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;
const page = @import("page.zig");

const Device = struct { name: []const u8, icon: []const u8, detail: []const u8, online: bool };
const devices = [_]Device{
    .{ .name = "Studio", .icon = "desktopcomputer", .detail = "Backing up", .online = true },
    .{ .name = "Laptop", .icon = "laptopcomputer", .detail = "Up to date", .online = true },
    .{ .name = "Phone", .icon = "iphone", .detail = "Up to date", .online = true },
    .{ .name = "Display", .icon = "display", .detail = "Asleep", .online = false },
    .{ .name = "Printer", .icon = "printer", .detail = "Out of paper", .online = false },
    .{ .name = "Speaker", .icon = "hifispeaker", .detail = "Playing", .online = true },
    .{ .name = "Router", .icon = "wifi.router", .detail = "12 devices", .online = true },
    .{ .name = "Drive", .icon = "externaldrive", .detail = "1.2 TB free", .online = true },
};

const files = [_][]const u8{ "main.zig", "build.zig", "layout.zig", "page.zig", "README.md" };
const code = [_][]const u8{
    "const p = page.open(c, \"Layout\", about);",
    "defer p.end();",
    "_ = controls.splitter(c, &l.side, .{});",
    "var f = controls.flow(c, l.cell, .{});",
};

const looks = [_]controls.Choice{ .{ .label = "Their own" }, .{ .label = "Soft" }, .{ .label = "Outlined" }, .{ .label = "Glowing" } };

const Invoice = struct { customer: []const u8, cents: u32 };
const customers = [_][]const u8{ "Acme", "Globex", "Initech", "Umbrella", "Hooli", "Stark", "Wayne", "Tyrell" };
const invoice_count = 46;
const per_page = 6;

pub const Layout = struct {
    /// The file list's width, and the console's height, as the splitters
    /// set them.
    side: f32 = 150,
    console: f32 = 64,
    /// The flow's cells: their width, and whether they stretch to fill.
    cell: f32 = 150,
    fill: bool = false,
    /// Into `looks`.
    look: usize = 1,
    page: usize = 0,

    /// Frees what it owns: nothing.
    pub fn deinit(_: *Layout) void {}

    pub fn view(l: *Layout, c: *ui.Context) void {
        const p = page.open(c, "Layout", "Arranging a window's parts: panes to resize, cells that wrap, boxes in one look, and pages.");
        defer p.end();
        l.panes(c);
        l.devicesFlow(c);
        l.surfaces(c);
        l.invoices(c);
    }

    fn panes(l: *Layout, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "splitter", "Drag a handle, or click it and use the arrow keys; a double click puts it back.");
        defer s.end();
        {
            const win = ui.div(c).row().wFull().h(220).rounded(controls.custom.corner(t.radius)).border(t.border).bg(t.surface).clip();
            defer win.end();
            {
                const side = ui.div(c).column().w(l.side).hFull().p(10).gap(4);
                defer side.end();
                controls.caption(c, "Files", .{});
                for (files, 0..) |f, i| {
                    const row = ui.div(c).row().wFull().itemsCenter().gap(6).px(6).py(3).rounded(controls.custom.corner(5));
                    defer row.end();
                    if (i == 2) _ = row.bg(t.primary.alpha(0.12));
                    ui.icon(c, "doc.text", .{ .size = 11, .color = t.muted });
                    ui.text(c, f, .{ .size = 12, .truncate = .ellipsis });
                }
            }
            _ = controls.splitter(c, &l.side, .{ .min = 90, .max = 300, .default = 150, .label = "File list width" });
            const right = ui.div(c).column().grow().hFull();
            defer right.end();
            {
                const editor = ui.div(c).column().wFull().grow().p(12).gap(4).bg(t.background).clip();
                defer editor.end();
                ui.text(c, "layout.zig", .{ .size = 12, .weight = .semibold });
                for (code, 1..) |line, n| {
                    const row = ui.div(c).row().wFull().gap(10);
                    defer row.end();
                    ui.textf(c, .{ .size = 11, .mono = true, .color = t.muted }, "{d}", .{n});
                    ui.text(c, line, .{ .size = 11, .mono = true, .truncate = .ellipsis });
                }
            }
            _ = controls.splitter(c, &l.console, .{ .stacked = true, .pane = .end, .min = 30, .max = 150, .default = 64, .label = "Console height" });
            {
                const console = ui.div(c).column().wFull().h(l.console).px(12).py(8).gap(3).clip();
                defer console.end();
                controls.caption(c, "Console", .{});
                ui.text(c, "Build succeeded in 1.4 s.", .{ .size = 11, .mono = true, .color = t.success });
            }
        }
        ui.textf(c, .{ .size = controls.custom.textSize(.sm), .color = t.muted }, "The file list is {d:.0} points wide, the console {d:.0} high.", .{ l.side, l.console });
    }

    fn devicesFlow(l: *Layout, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "flow", "Cells of one width, as many to a row as fit: narrow the window and they wrap.");
        defer s.end();
        {
            const bar = page.row(c);
            defer bar.end();
            ui.textf(c, .{ .size = controls.custom.textSize(.sm), .color = t.muted }, "Cell width {d:.0}", .{l.cell});
            _ = ui.slider(c, &l.cell, .{ .min = 110, .max = 240, .label = "Cell width", .width = .{ .px = 160 } });
            _ = controls.toggle(c, "Stretch to fill", &l.fill, .{});
        }
        var f = controls.flow(c, @round(l.cell), .{ .gap = 10, .fill = l.fill });
        defer f.end();
        for (devices) |d| {
            const cell = f.cell();
            defer cell.end();
            const box = controls.custom.surface(c, .{}, .{ .fill = t.surface, .border = t.border, .px = 10, .py = 10 });
            defer box.end();
            const row = ui.div(c).row().wFull().itemsCenter().gap(10);
            defer row.end();
            controls.iconTile(c, d.icon, .{ .lit = d.online, .size = 30 });
            const words = ui.div(c).column().w(0).grow().gap(1);
            defer words.end();
            ui.text(c, d.name, .{ .size = 13, .weight = .semibold, .truncate = .ellipsis });
            ui.text(c, d.detail, .{ .size = 11, .color = t.muted, .truncate = .ellipsis });
        }
    }

    fn surfaces(l: *Layout, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "Surface", "A box's look, kept as a preset: an app's own box, a panel and a stat take it as their card.");
        defer s.end();
        _ = controls.segmented(c, &looks, &l.look, .{ .label = "Look" });
        const card: controls.Surface = switch (l.look) {
            1 => .{ .fill = t.primary.alpha(0.05), .border = t.primary.alpha(0.25), .radius = 14, .px = 16, .py = 14 },
            2 => .{ .fill = t.background, .border = t.foreground.alpha(0.55), .border_width = 1.5, .radius = 3 },
            3 => .{ .glow = .{ .opacity = 0.35, .blur = 24 }, .border = t.primary.alpha(0.5) },
            else => .{},
        };
        var f = controls.flow(c, 200, .{ .gap = 14, .fill = true });
        defer f.end();
        {
            const cell = f.cell().hFull();
            defer cell.end();
            const box = controls.custom.surface(c, card, .{ .fill = t.surface, .border = t.border, .px = 14, .py = 14, .gap = 6 });
            defer box.end();
            c.node(box.index).style.height = .fill;
            ui.text(c, "An app's own box", .{ .size = 13, .weight = .semibold });
            ui.text(c, "Drawn with controls.custom.surface, over its own look.", .{ .size = 12, .color = t.muted, .wrap = true });
        }
        {
            const cell = f.cell().hFull();
            defer cell.end();
            const pn = controls.panel(c, .{ .title = "Retention", .card = card });
            defer pn.end();
            c.node(pn.index).style.height = .fill;
            ui.text(c, "Keep 30 daily, 12 monthly.", .{ .size = 12, .wrap = true });
        }
        {
            const cell = f.cell().hFull();
            defer cell.end();
            controls.stat(c, "Stored", "1.4", .{ .unit = "TB", .detail = "of 2 TB", .size = .sm, .card = (controls.Surface{ .height = .fill }).over(card) });
        }
    }

    fn invoices(l: *Layout, c: *ui.Context) void {
        const t = controls.custom.tokens(c);
        const s = page.section(c, "pager", "A list shown a page at a time: click a page, or click the pager and use the arrow keys.");
        defer s.end();
        const pages = (invoice_count + per_page - 1) / per_page;
        {
            const list = controls.custom.surface(c, .{}, .{ .fill = t.surface, .border = t.border, .px = 14, .py = 6 });
            defer list.end();
            const first = l.page * per_page;
            for (first..@min(invoice_count, first + per_page)) |i| {
                const inv = invoice(i);
                const row = ui.div(c).row().wFull().itemsCenter().gap(12).py(6);
                defer row.end();
                ui.textf(c, .{ .size = 12, .mono = true, .color = t.muted }, "INV-{d}", .{1001 + i});
                ui.text(c, inv.customer, .{ .size = 13 });
                ui.spacer(c);
                ui.textf(c, .{ .size = 12, .mono = true }, "${s}.{d:0>2}", .{ controls.format.grouped(c, inv.cents / 100), inv.cents % 100 });
            }
        }
        const bar = ui.div(c).row().wFull().itemsCenter().gap(12);
        defer bar.end();
        _ = controls.pager(c, &l.page, pages, .{ .label = "Invoices" });
        ui.spacer(c);
        ui.textf(c, .{ .size = controls.custom.textSize(.sm), .color = t.muted }, "Page {d} of {d}, {d} invoices", .{ l.page + 1, pages, invoice_count });
    }
};

/// Invoice `i`, made up, the same on every run.
fn invoice(i: usize) Invoice {
    return .{ .customer = customers[(i * 5 + 3) % customers.len], .cents = @intCast(((i * 7919) % 4800 + 120) * 100 + (i * 37) % 100) };
}
