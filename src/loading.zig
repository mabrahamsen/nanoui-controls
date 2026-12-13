//! What shows while something is awaited: a spinner, a progress bar and a
//! placeholder that breathes where content will be, in the kit's look.
//! The spinner and the placeholder are drawn once and moved by the GPU
//! (nanoui's `spin` and `pulse` styles): the window draws its last scene
//! again turned or faded, and the view isn't built again for them. Under
//! Reduce Motion nothing moves. Not a control of its own.
//!
//!     loading.spinner(c, .{ .size = 14, .color = t.primary });
//!     loading.progress(c, null, .{ .height = 3 });
//!     loading.skeleton(c, .{ .height = 12 });
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");

/// Whether the system asks for less motion.
fn still(c: *const ui.Context) bool {
    return c.reduce_motion or c.reduced_motion;
}

/// A turn every 0.8 s, in radians a second, clockwise.
const spin_per_second: f32 = 1.25 * 2 * std.math.pi;

/// The beat the ring moves on where the window waits for a later frame:
/// a dot's turn.
const tick_seconds: f32 = 1.0 / (1.25 * 8.0);

/// Whether the window will wait for a later frame (`frameIn`) and so
/// stop turning the ring meanwhile, as far as can be told while the view
/// is built: one was asked for already, or a caret blinks.
fn windowWaits(c: *const ui.Context) bool {
    return c.frame_in != null or (c.focus_is_text and c.input.window_active and c.window_focused);
}

pub const SpinnerOptions = struct {
    /// Its width across, in points.
    size: f32 = 16,
    /// Null takes the theme's muted text.
    color: ?ui.Color = null,
};

/// Eight dots in a ring, the one at the top brightest and those behind it
/// fading, the ring turning clockwise.
pub fn spinner(c: *ui.Context, opts: SpinnerOptions) void {
    const col = opts.color orelse theme.tokens(c).muted;
    const box = ui.div(c).w(opts.size).h(opts.size);
    defer box.end();
    if (!still(c)) {
        c.node(box.index).style.spin = spin_per_second;
        // Where the window waits for a later frame, it turns in steps, a
        // dot at a time: a ring turned a whole dot looks as at rest.
        if (windowWaits(c)) {
            const left: f32 = tick_seconds - @as(f32, @floatCast(@mod(c.time, tick_seconds)));
            c.frameIn(if (left < tick_seconds / 4) left + tick_seconds else left);
        }
    }
    const n = 8;
    const dot = @max(1.5, opts.size * 0.2);
    const r = (opts.size - dot) / 2;
    for (0..n) |i| {
        const a = @as(f32, @floatFromInt(i)) / n * 2 * std.math.pi;
        // Brightest at the top, fading behind it (counterclockwise).
        const behind: f32 = @floatFromInt((n - i) % n);
        const alpha = 0.2 + 0.8 * (1 - behind / n);
        _ = c.leaf(.{
            .absolute = true,
            .offset = .{ .x = opts.size / 2 + r * @sin(a) - dot / 2, .y = opts.size / 2 - r * @cos(a) - dot / 2 },
            .width = .{ .px = dot },
            .height = .{ .px = dot },
            .radius = dot / 2,
            .background = col.alpha(alpha),
        }, .none, null);
    }
}

pub const ProgressOptions = struct {
    /// Its thickness, in points.
    height: f32 = 6,
    width: ui.Length = .fill,
};

/// A bar `value` (0 to 1) full in the theme's accent, easing there; null,
/// a part of it running back and forth (it isn't known how far along it
/// is), or under Reduce Motion lit in its middle.
pub fn progress(c: *ui.Context, value: ?f32, opts: ProgressOptions) void {
    const t = theme.tokens(c);
    const track = ui.div(c).row().h(opts.height).roundedFull().bg(t.surface_hover.mix(t.border, 0.5)).clip();
    // The parts in it have no width of their own: a bar as wide as it
    // likes is 200 points, whatever its value.
    const preferred = 200;
    c.node(track.index).style.width = if (opts.width == .auto) .{ .px = preferred } else opts.width;
    defer track.end();
    const fraction: ?f32 = if (value) |v| if (std.math.isNan(v)) null else std.math.clamp(v, 0, 1) else null;
    if (fraction) |v| {
        const shown = ui.motion.number(c, "progress", v, .{ .tween = .{ .duration = 0.35 } });
        _ = c.leaf(.{ .grow = shown, .height = .fill, .radius = opts.height / 2, .background = t.primary }, .none, null);
        _ = c.leaf(.{ .grow = 1 - shown }, .none, null);
        return;
    }
    if (still(c)) {
        _ = c.leaf(.{ .grow = 0.3 }, .none, null);
        _ = c.leaf(.{ .grow = 0.4, .height = .fill, .radius = opts.height / 2, .background = t.primary }, .none, null);
        _ = c.leaf(.{ .grow = 0.3 }, .none, null);
        return;
    }
    const w = (track.interaction().rect orelse ui.Rect{ .x = 0, .y = 0, .w = preferred, .h = 0 }).w;
    const u: f32 = @floatCast(@mod(c.time * 0.8, 1));
    const e = ui.motion.Easing.sample(.ease_in_out, u)[0];
    _ = c.leaf(.{ .absolute = true, .offset = .{ .x = -0.4 * w + 1.4 * w * e, .y = 0 }, .width = .{ .px = w * 0.4 }, .height = .fill, .radius = opts.height / 2, .background = t.primary }, .none, null);
    c.animationFrame();
}

pub const SkeletonOptions = struct {
    width: ui.Length = .fill,
    height: f32 = 14,
    radius: f32 = 6,
};

/// A placeholder where content will be, fading to 45% and back every
/// 1.6 s.
pub fn skeleton(c: *ui.Context, opts: SkeletonOptions) void {
    const t = theme.tokens(c);
    var st: ui.Style = .{ .width = opts.width, .height = .{ .px = opts.height }, .radius = opts.radius, .background = t.surface_hover.mix(t.border, 0.4) };
    if (!still(c)) st.pulse = .{ .period = 1.6, .scale_amp = 0, .alpha_low = 0.45 };
    _ = c.leaf(st, .none, null);
}

test {
    _ = @import("loading_tests.zig");
}
