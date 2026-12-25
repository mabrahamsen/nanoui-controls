//! Toasts: short messages that come and go in a corner of the window, over
//! everything else: "Saved", "Restored 120 files" with "Show in Finder",
//! "The server didn't answer". Each slides in, goes after a few seconds
//! (not while the pointer rests on it) or stays until closed, and slides
//! out, the rest gliding into its place; with reduced motion they come and
//! go at once. A screen reader hears each as it comes. The stack keeps
//! within the window's height, less what the app keeps clear (`insets`, a
//! footer's): a toast that doesn't fit waits, its time
//! not running, until those before it go.
//!
//! The app keeps the toasts (`Toasts`) and draws them once a frame, last,
//! so they are over what the frame drew:
//!
//!     _ = s.toasts.show("Restored 120 files", .{ .status = .success, .action = "Show in Finder", .tag = show_files });
//!     ...
//!     if (controls.toasts(c, &s.toasts, .{})) |hit| if (hit.tag == show_files) s.showInFinder();
//!
//! They allocate nothing: they keep up to `max` in fixed buffers, with
//! an action, a tag and a payload to tell them apart, and the same
//! message shown twice shown once.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const parts = @import("parts.zig");
const buttons = @import("buttons.zig");
const focus = @import("focus.zig");
const measure = @import("measure.zig");
const shape_mod = @import("shape.zig");

/// The most toasts kept at once: one more pushes out one leaving, else the
/// oldest whose time runs out, else the oldest.
pub const max = 6;
/// The most bytes of a title, a text and an action kept; past them, a
/// toast's texts are cut short at a character's start.
pub const max_title = 64;
pub const max_text = 200;
pub const max_action = 32;

/// What `Toasts.show` takes.
pub const Show = struct {
    /// Its icon's and its edge's color; neutral has no icon, and the
    /// border's edge.
    status: theme.Status = .neutral,
    /// A line above the text, in its weight ("Backup failed").
    title: []const u8 = "",
    /// A button's words in it ("Undo", "Show in Finder"); `toasts` says
    /// when it is clicked.
    action: []const u8 = "",
    /// How long it stays, in seconds; 0 stays until it is closed.
    seconds: f32 = 4,
    /// A thin bar along its foot, in its status's color, that empties as
    /// its time runs out and stands still while it is stopped, so the user
    /// sees how long an action is offered. With reduced motion it empties
    /// a second at a time. None with `seconds` 0.
    time_bar: bool = false,
    /// The caller's own numbers: which kind of toast it is, and which
    /// thing it is about (an index, an id), given back with its action.
    tag: u32 = 0,
    payload: u64 = 0,
};

/// A toast kept: its texts are copies.
pub const Toast = struct {
    id: u32,
    tag: u32,
    payload: u64,
    status: theme.Status,
    seconds: f32,
    time_bar: bool,

    // The rest is the toast's own: callers read the texts with the
    // methods.
    /// When its time is up, on the frame's clock (`c.time`): null until it
    /// is drawn, and while the pointer rests on it.
    ends: ?f64 = null,
    /// The seconds it has left from when `ends` is set again.
    left: f32 = 0,
    announced: bool = false,
    /// Closed, and sliding out: gone once it has.
    leaving: bool = false,
    /// Its height as it was last laid out; 0 until it has been.
    height: f32 = 0,
    /// The last frame showed it, so `height` is its own box's.
    shown: bool = false,
    /// What `height` was measured at while it waited, unseen; null when it
    /// is to be measured again.
    fit: ?Fit = null,
    title_buf: [max_title]u8 = undefined,
    title_len: u8 = 0,
    text_buf: [max_text]u8 = undefined,
    text_len: u8 = 0,
    action_buf: [max_action]u8 = undefined,
    action_len: u8 = 0,

    pub fn title(t: *const Toast) []const u8 {
        return t.title_buf[0..t.title_len];
    }

    pub fn text(t: *const Toast) []const u8 {
        return t.text_buf[0..t.text_len];
    }

    pub fn action(t: *const Toast) []const u8 {
        return t.action_buf[0..t.action_len];
    }
};

/// What a toast's height follows, beside its words: the toasts' width, the
/// text's size and the scale.
const Fit = struct { w: f32, size: f32, scale: f32 };

/// When even a narrow estimate of the space for the words leaves room
/// for the first toast, show it straight away. A close fit is measured
/// by the layout instead. Allow for the buttons, icon and gaps before
/// wrapping the words, rounding out at each edge.
fn fitsNow(c: *ui.Context, toast: *const Toast, fit: Fit, room: f32) bool {
    const k = fit.scale;
    const button = design.height(.xs) * k;
    var width = fit.w - 34 * k - button;
    if (toast.status != .neutral) width -= 24 * k;
    if (toast.action_len > 0) {
        const text = design.text(.xs);
        width -= (10 + 2 * text) * k + measure.textWidth(c, toast.action(), .{ .size = text, .weight = .medium });
    }
    width = @floor(width) - 2;
    if (width <= 0) return false;
    var h = ui.measureText(c, toast.text(), .{ .size = fit.size, .wrap = true }, width).h;
    if (toast.title_len > 0) h += 2 * k + ui.measureText(c, toast.title(), .{ .size = fit.size, .weight = .semibold, .wrap = true }, width).h;
    return @ceil(20 * k + @max(button, 14 * k, h)) + 2 <= room;
}

/// The toasts shown, oldest first, kept by the app.
pub const Toasts = struct {
    list: [max]Toast = undefined,
    n: usize = 0,
    next_id: u32 = 1,

    /// Shows `message`, returning its id, for `close` and `dismiss`. The
    /// same toast shown already (the same status, title, text, action, tag
    /// and payload: a request failing each time it is retried) starts
    /// `seconds` again instead of showing twice, comes back if it was
    /// leaving, and is said again.
    pub fn show(t: *Toasts, message: []const u8, opts: Show) u32 {
        const text = parts.cutAt(message, max_text);
        const title = parts.cutAt(opts.title, max_title);
        const act = parts.cutAt(opts.action, max_action);
        for (t.list[0..t.n]) |*x| if (x.status == opts.status and x.tag == opts.tag and x.payload == opts.payload and
            std.mem.eql(u8, x.text(), text) and std.mem.eql(u8, x.title(), title) and std.mem.eql(u8, x.action(), act))
        {
            x.seconds = opts.seconds;
            x.time_bar = opts.time_bar;
            x.ends = null;
            x.left = opts.seconds;
            x.leaving = false;
            x.announced = false;
            return x.id;
        };
        if (t.n == max) {
            const i = t.leastMissed();
            std.mem.copyForwards(Toast, t.list[i .. max - 1], t.list[i + 1 .. max]);
            t.n -= 1;
        }
        var x: Toast = .{ .id = t.next_id, .tag = opts.tag, .payload = opts.payload, .status = opts.status, .seconds = opts.seconds, .time_bar = opts.time_bar, .left = opts.seconds };
        t.next_id +%= 1;
        x.title_len = @intCast(title.len);
        @memcpy(x.title_buf[0..x.title_len], title);
        x.text_len = @intCast(text.len);
        @memcpy(x.text_buf[0..x.text_len], text);
        x.action_len = @intCast(act.len);
        @memcpy(x.action_buf[0..x.action_len], act);
        t.list[t.n] = x;
        t.n += 1;
        return x.id;
    }

    /// The toast one more pushes out: one sliding out already, else the
    /// oldest that would go by itself, else, all of them staying until
    /// they are closed, the oldest.
    fn leastMissed(t: *const Toasts) usize {
        for (t.items(), 0..) |x, i| if (x.leaving) return i;
        for (t.items(), 0..) |x, i| if (x.seconds > 0) return i;
        return 0;
    }

    /// Closes toast `id`: it slides out, and is gone once it has.
    pub fn close(t: *Toasts, id: u32) void {
        for (t.list[0..t.n]) |*x| if (x.id == id) {
            x.leaving = true;
        };
    }

    /// Removes toast `id` at once, without sliding out.
    pub fn dismiss(t: *Toasts, id: u32) void {
        for (t.list[0..t.n], 0..) |x, i| if (x.id == id) {
            std.mem.copyForwards(Toast, t.list[i .. t.n - 1], t.list[i + 1 .. t.n]);
            t.n -= 1;
            return;
        };
    }

    /// The toasts, those leaving too, oldest first.
    pub fn items(t: *const Toasts) []const Toast {
        return t.list[0..t.n];
    }
};

/// Where the toasts stack.
pub const Corner = enum { bottom_right, bottom_center, bottom_left, top_right, top_center, top_left };

pub const Options = struct {
    corner: Corner = .bottom_right,
    /// A toast's width, and the room left to the window's edges, in points
    /// before `scale`. A window narrower than the width and its margins
    /// narrows the toasts to fit.
    width: f32 = 340,
    margin: f32 = 16,
    /// Room kept clear at the window's edges, past which the margin
    /// starts: a footer's height at the bottom, so its buttons can be
    /// read and clicked under a toast that stays. In points as the frame
    /// lays them out, as a box is measured, so `scale` doesn't multiply
    /// them.
    insets: ui.Edges = .{},
    /// The text's size: the type scale's at `size` and half a point;
    /// `text_size` in points, over it. The title is the text's size, in
    /// its weight.
    size: theme.Size = .sm,
    text_size: ?f32 = null,
    /// The close button's tooltip, and its name to a screen reader.
    close_text: []const u8 = "Close",
    /// Over popovers (layer 20), under tooltips (30).
    layer: u8 = design.layer.toasts,
    scale: f32 = 1,
};

/// A toast's action was clicked; it is closing.
pub const Hit = struct {
    id: u32,
    tag: u32,
    payload: u64,
};

/// Draws the toasts, ages them, closes those whose time is up and drops
/// those that have slid out; returns the one whose action was clicked, if
/// one was.
pub fn toasts(c: *ui.Context, list: *Toasts, opts: Options) ?Hit {
    if (list.n == 0) return null;
    const t = theme.tokens(c);
    const k = opts.scale;
    const m = opts.margin * k;
    // The part of the window the toasts have.
    const area: ui.Size = .{ .w = @max(0, c.size.w - opts.insets.left - opts.insets.right), .h = @max(0, c.size.h - opts.insets.top - opts.insets.bottom) };
    const w = @max(0, @min(opts.width * k, area.w - 2 * m));
    const size = opts.text_size orelse design.text(opts.size) + 0.5;
    const top = opts.corner == .top_right or opts.corner == .top_center or opts.corner == .top_left;
    // They come from the side they sit at, or from below or above when
    // centered.
    const from: ui.motion.Target = switch (opts.corner) {
        .bottom_right, .top_right => .{ .x = 40 * k, .opacity = 0 },
        .bottom_left, .top_left => .{ .x = -40 * k, .opacity = 0 },
        .bottom_center => .{ .y = 24 * k, .opacity = 0 },
        .top_center => .{ .y = -24 * k, .opacity = 0 },
    };
    // A layer over that part that takes no pointer itself, the toasts at
    // the corner's edge of it.
    var layer = ui.div(c).fixed().offset(opts.insets.left, opts.insets.top).w(area.w).h(area.h).layer(opts.layer).column().p(m);
    layer = if (top) layer else layer.justifyEnd();
    layer = switch (opts.corner) {
        .bottom_right, .top_right => layer.itemsEnd(),
        .bottom_center, .top_center => layer.itemsCenter(),
        .bottom_left, .top_left => layer.itemsStart(),
    };
    defer layer.end();
    const stack = ui.div(c).column().w(w).gap(8 * k);
    defer stack.end();

    var hit: ?Hit = null;
    var gone: ?u32 = null;
    var stops: Stops = .{};
    var soonest: f32 = std.math.inf(f32);
    // The room down that part, and what the toasts shown take of it.
    const room = area.h - 2 * m;
    const gap = 8 * k;
    var used: f32 = 0;
    var full = false;
    const fit: Fit = .{ .w = w, .size = size, .scale = k };
    for (list.list[0..list.n]) |*toast| {
        // Check even the oldest. Until it fits none after it can take
        // its place or be announced.
        if (!toast.shown and !std.meta.eql(toast.fit, fit)) toast.height = 0;
        const before = if (used > 0) gap else 0;
        if (w <= 0 or used + before + toast.height > room) full = true;
        if (full) {
            if (toast.leaving) gone = gone orelse toast.id;
            if (toast.ends) |e| toast.left = @floatCast(@max(0, e - c.time));
            toast.ends = null;
            // Its height as it was shown may be from before what made it
            // wait: the next frame measures it.
            if (toast.shown) {
                toast.shown = false;
                toast.fit = null;
                c.animationFrame();
            }
            continue;
        }
        const shown = toast.height > 0 or (used == 0 and fitsNow(c, toast, fit, room));
        if (!shown) {
            full = true;
            c.frameIn(0);
        }
        toast.shown = shown;
        const counted = @max(toast.height, 1);
        if (shown) used += before + counted;
        const f: ?ui.motion.Frame = if (shown) ui.motion.present(c, c.print("toast-{d}", .{toast.id}), !toast.leaving, .{
            .initial = from,
            .exit = from,
            .layout = true,
            .transition = .{ .spring = design.motion.move },
        }) else null;
        if (f == null and (shown or toast.leaving)) {
            gone = gone orelse toast.id;
            continue;
        }
        const col = parts.statusColor(t, toast.status, null, .border);
        // One measured is keyed by what it is measured at, so its last size
        // is of that.
        ui.key(c, if (shown) c.print("toast-box-{d}", .{toast.id}) else c.print("toast-fit-{d}-{d}-{d}-{d}", .{ toast.id, w, size, k }));
        var box = ui.div(c).row().wFull().itemsCenter().gap(10 * k).px(12 * k).py(10 * k).rounded(shape_mod.corner(t.radius + 2) * k)
            .bg(t.popover).border(if (toast.status == .neutral) t.border else col.alpha(0.55))
            .shadow(design.toast.of(t, k)).occlude();
        // Past the window's side and out of the stack, one measured moves
        // none of those shown.
        box = if (f) |frame| box.motion(frame) else box.absolute().offset(2 * c.size.w, 0).w(w).opacity(0);
        if (toast.time_bar) c.node(box.index).style.clip = true;
        // Over the page: its clicks, wheel and scrollbars stop at the toast.
        const it = parts.still(c, box);
        defer box.end();
        if (measure.lastSize(c, box.index)) |s| {
            toast.height = s.h;
            if (shown) {
                // Those after it have the room it leaves now.
                used += @max(s.h, 1) - counted;
            } else {
                toast.fit = fit;
            }
        }
        if (!shown) ui.access.hide(c, box.index);
        const said = if (toast.title_len > 0) c.print("{s}. {s}", .{ toast.title(), toast.text() }) else toast.text();
        // One that doesn't fit after what else is said in the frame is
        // said in the next.
        if (shown and !toast.announced) toast.announced = parts.say(c, said);
        if (toast.status != .neutral) ui.icon(c, parts.statusIcon(toast.status), .{ .size = 14 * k, .color = col });
        {
            // Growing, as a callout's: the text takes the room, and wraps.
            // One element to a screen reader.
            const words = ui.div(c).column().grow().gap(2 * k);
            defer words.end();
            if (toast.title_len > 0) ui.text(c, toast.title(), .{ .size = size, .weight = .semibold, .color = t.foreground, .wrap = true });
            ui.text(c, toast.text(), .{ .size = size, .color = t.foreground, .wrap = true });
            ui.access.describe(c, words.index, .{ .role = .static_text, .label = said });
        }
        if (toast.leaving) continue;
        // A click on its buttons leaves the keyboard where it was: the
        // toast goes as it is pressed. One being measured has them, for
        // their room, but Tab doesn't reach them and they do nothing.
        var keyed = false;
        var by_keys = false;
        var first: u64 = 0;
        if (toast.action_len > 0) {
            ui.key(c, c.print("toast-action-{d}", .{toast.id}));
            const act = buttons.button(c, toast.action(), .{ .variant = .ghost, .size = .xs, .keep_keyboard = true, .tab_stop = shown, .scale = k });
            if (shown) {
                keyed = act.focused;
                by_keys = focus.byKeys(c, act);
                first = act.id;
                stops.add(act.id);
                if (act.clicked) {
                    hit = .{ .id = toast.id, .tag = toast.tag, .payload = toast.payload };
                    toast.leaving = true;
                }
            }
        }
        ui.key(c, c.print("toast-close-{d}", .{toast.id}));
        const close = buttons.closeButton(c, opts.close_text, .{ .keep_keyboard = true, .tab_stop = shown, .scale = k });
        if (!shown) continue;
        keyed = keyed or close.focused;
        by_keys = by_keys or focus.byKeys(c, close);
        if (first == 0) first = close.id;
        stops.add(close.id);
        if (close.clicked) toast.leaving = true;
        if (by_keys) stops.closed = stops.n;
        // Its time passes on the clock while neither the pointer nor the
        // keyboard is on it, not by the frames drawn: a window that draws
        // nothing else wakes only when it is up.
        if (shown and toast.seconds > 0 and !toast.leaving) {
            if (it.hovered or keyed) {
                if (toast.ends) |e| toast.left = @floatCast(@max(0, e - c.time));
                toast.ends = null;
            } else {
                const e = toast.ends orelse c.time + toast.left;
                toast.ends = e;
                if (c.time >= e) toast.leaving = true else soonest = @min(soonest, @as(f32, @floatCast(e - c.time)));
            }
        }
        if (toast.leaving) {
            c.changed = true;
        } else {
            stops.firsts[stops.n] = first;
            stops.n += 1;
        }
        if (shown and toast.time_bar and toast.seconds > 0 and toast.height > 0 and !toast.leaving) timeBar(c, toast, w, k);
    }
    // One gone a frame is plenty.
    if (gone) |id| {
        list.dismiss(id);
        c.changed = true;
    }
    if (std.math.isFinite(soonest)) c.frameIn(soonest);
    stops.keep(c);
    return hit;
}

/// The toasts' buttons this frame, for the keyboard as one closes from
/// the keys.
const Stops = struct {
    /// The first button of each toast that stays, in order, and where the
    /// one closed from the keys was among them.
    firsts: [max]u64 = undefined,
    n: usize = 0,
    closed: ?usize = null,
    /// Every button.
    all: [2 * max]u64 = undefined,
    all_n: usize = 0,

    fn add(s: *Stops, id: u64) void {
        s.all[s.all_n] = id;
        s.all_n += 1;
    }

    /// After a toast closed from the keys, gives the keyboard to the next
    /// toast's first button, or the one before it; with none left, back
    /// to where it was before Tab reached the toasts, if that box is still
    /// there. Keeps where the keyboard is while it isn't on a toast.
    fn keep(s: *const Stops, c: *ui.Context) void {
        ui.key(c, "toasts-keys");
        defer core.endKey(c);
        const before = &c.state(struct { id: u64 = 0 }, "toasts-keys").id;
        if (s.closed) |at| {
            const there = c.wasFocusable(before.*);
            c.focusId(if (at < s.n) s.firsts[at] else if (at > 0) s.firsts[at - 1] else if (there) before.* else 0);
            c.changed = true;
        }
        if (c.focusedId() != 0 and std.mem.indexOfScalar(u64, s.all[0..s.all_n], c.focusedId()) == null) before.* = c.focusedId();
    }
};

/// The time `toast` has left as a bar along its foot, `w` wide at full
/// time; it asks for the frames that move it while its time runs.
fn timeBar(c: *ui.Context, toast: *const Toast, w: f32, k: f32) void {
    const still = core.reducedMotion(c);
    const running = toast.ends != null;
    const left: f32 = if (toast.ends) |e| @floatCast(@max(0, e - c.time)) else toast.left;
    // With reduced motion, a second at a time: the whole seconds left.
    const shown = if (still) @ceil(left) else left;
    const share = std.math.clamp(shown / toast.seconds, 0, 1);
    if (running) {
        if (still) c.frameIn(@max(0.01, left - @floor(left))) else c.animationFrame();
    }
    const h = 2 * k;
    // From the box's padding to its foot; the box's corners clip its ends.
    ui.div(c).absolute().offset(-12 * k, toast.height - 10 * k - h).w(w * share).h(h).bg(parts.statusColor(theme.tokens(c), toast.status, null, .accent)).end();
}

test {
    _ = @import("toasts_tests.zig");
    _ = @import("toasts_insets_tests.zig");
}
