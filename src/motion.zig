//! How the controls move. Only this file chooses nanoui's animation
//! curves, transitions and when a layer enters or leaves.
const ui = @import("nanoui").ui;
const m = ui.motion;
const core = @import("core.zig");

const quick = 0.12;
const fade = 0.2;
const dim = 0.18;
const fold = 0.22;
const settle = 0.35;
const move = m.Spring.snappy;
const hover_speed = 20;

/// How far a button has moved towards its hovered and pressed colors.
pub fn button(c: *ui.Context, it: ui.Interaction, live: bool) struct { hover: f32, press: f32 } {
    return .{
        .hover = c.animate(it.id, 0, if (live and it.hovered) 1 else 0, hover_speed),
        .press = c.animate(it.id, 1, if (live and it.pressed) 1 else 0, 30),
    };
}

/// How far a checkbox or switch has moved towards its new state.
pub fn check(c: *ui.Context, it: ui.Interaction, live: bool, on: bool) struct { on: f32, hover: f32 } {
    return .{
        .on = c.animate(it.id, 0, if (on) 1 else 0, 22),
        .hover = c.animate(it.id, 1, if (live and it.hovered) 1 else 0, hover_speed),
    };
}

/// A reading approaching its new value.
pub fn reading(c: *ui.Context, key: []const u8, value: f32) f32 {
    return m.number(c, key, value, .{ .tween = .{ .duration = settle } });
}

/// How much of a group or section is visible.
pub fn openness(c: *ui.Context, open: bool) f32 {
    return m.number(c, "fold", if (open) 1 else 0, .{ .tween = .{ .duration = fold, .ease = .ease_in_out } });
}

/// A control fading as it becomes disabled.
pub fn opacity(c: *ui.Context, target: f32) f32 {
    return m.number(c, "opacity", target, .{ .tween = .{ .duration = fade, .ease = .ease_out } });
}

/// A button gives under a press, unless motion is reduced.
pub fn pressScale(c: *ui.Context, pressed: bool) f32 {
    if (core.reducedMotion(c)) return 1;
    return m.number(c, "scale", if (pressed) 0.965 else 1, .{ .spring = m.Spring.bouncy });
}

/// The wash over a sidebar row.
pub fn wash(c: *ui.Context, on: bool) f32 {
    return m.number(c, "wash", if (on) 1 else 0, .{ .tween = .{ .duration = quick } });
}

/// A sidebar's selection following its row.
pub fn selection(c: *ui.Context, y: f32, height: f32, snap: bool) m.Frame {
    return m.frame(c, .{ .target = .{ .y = y, .height = height }, .transition = if (snap) .instant else .{ .spring = move } });
}

/// The fade of a grid's rows.
pub fn easeOut(u: f32) f32 {
    return m.Easing.sample(.ease_out, u)[0];
}

/// A progress bar slowing at either end.
pub fn easeInOut(u: f32) f32 {
    return m.Easing.sample(.ease_in_out, u)[0];
}

/// The shade behind the palette.
pub fn shade(c: *ui.Context, live: bool) ?m.Frame {
    return m.present(c, "command-palette-dim", live, .{ .initial = .{ .opacity = 0 }, .exit = .{ .opacity = 0 }, .transition = .{ .tween = .{ .duration = dim } } });
}

/// The palette, until it has left the window.
pub fn palette(c: *ui.Context, live: bool, k: f32) ?m.Frame {
    return m.present(c, "command-palette", live, .{
        .initial = .{ .opacity = 0, .scale = 0.96, .y = -8 * k },
        .exit = .{ .opacity = 0, .scale = 0.98 },
        .transition = .{ .spring = move },
    });
}

/// A hint appearing over a box.
pub fn hint(c: *ui.Context, id: u64) ?m.Frame {
    return m.present(c, c.print("hint-{x}", .{id}), true, .{ .initial = .{ .opacity = 0, .scale = 0.96 }, .transition = .{ .tween = .{ .duration = quick } } });
}

/// A toast enters along one axis.
pub const Offset = union(enum) { x: f32, y: f32 };

/// A toast sliding in and out and following its place in the stack.
pub fn toast(c: *ui.Context, id: u32, live: bool, from: Offset) ?m.Frame {
    const start: m.Target = switch (from) {
        .x => |x| .{ .x = x, .opacity = 0 },
        .y => |y| .{ .y = y, .opacity = 0 },
    };
    return m.present(c, c.print("toast-{d}", .{id}), live, .{
        .initial = start,
        .exit = start,
        .layout = true,
        .transition = .{ .spring = move },
    });
}
