//! What shows while something is awaited: a spinner, a progress bar and a
//! placeholder that breathes where content will be, in the controls' look.
//! Each moves in steps, asking for the frame its next step is drawn in
//! (`frameIn`): a spinner 10 frames a second, a progress bar not yet
//! known 30, a placeholder 24, rather than a frame at every
//! refresh of the display. A window waits for such a frame on every
//! platform, whatever else asks for one later. Under Reduce Motion nothing
//! moves, and they ask for no frames.
//!
//!     controls.spinner(c, .{ .size = 14, .label = "Loading runs" });
//!     controls.progress(c, null, .{ .height = 3, .label = "Downloading" });
//!     controls.placeholder(c, .{ .height = 12 });
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const measure = @import("measure.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const shape_mod = @import("shape.zig");

/// How long the spinner's bright dot stays on a dot: round the ring every
/// 0.8 s.
pub const dot_seconds: f64 = 1.0 / (1.25 * 8.0);

/// How long a placeholder takes to fade and come back, and how often it
/// is drawn meanwhile.
pub const breathe_seconds: f64 = 1.6;
pub const breathe_step: f64 = 1.0 / 24.0;

pub const SpinnerOptions = struct {
    /// Its width across, in points.
    size: f32 = 16,
    /// Null takes the theme's muted text.
    color: ?ui.Color = null,
    /// What a screen reader hears it as, a progress indicator ("Loading
    /// runs"); empty leaves it out, for one beside words that say so.
    label: []const u8 = "",
};

/// Eight dots in a ring, one bright and those behind it fading, the bright
/// one running round clockwise; at the top under Reduce Motion.
pub fn spinner(c: *ui.Context, opts: SpinnerOptions) void {
    const col = opts.color orelse theme.tokens(c).muted;
    const box = ui.div(c).w(opts.size).h(opts.size);
    defer box.end();
    if (opts.label.len > 0) ui.access.describe(c, box.index, .{ .role = .progress_indicator, .label = opts.label });
    const n = 8;
    // Which dot is brightest, moving clockwise a dot a step; a frame woken
    // a little early counts as on the step it was asked for.
    var head: usize = 0;
    if (!core.reducedMotion(c)) {
        const steps = @floor(c.time / dot_seconds + 0.01);
        head = @intFromFloat(@mod(steps, n));
        c.frameIn(@floatCast(@max(0.001, (steps + 1) * dot_seconds - c.time)));
    }
    const dot = @max(1.5, opts.size * 0.2);
    const r = (opts.size - dot) / 2;
    for (0..n) |i| {
        const a = @as(f32, @floatFromInt(i)) / n * 2 * std.math.pi;
        // Brightest at the head, fading behind it (counterclockwise).
        const behind: f32 = @floatFromInt((head + n - i) % n);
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
    /// What a screen reader hears it as, a progress indicator with how far
    /// along it is ("Downloading, 40%"); empty leaves it out.
    label: []const u8 = "",
    /// The bar's fill, known or not; null takes the theme's accent.
    color: ?ui.Color = null,
};

/// How often a progress bar not yet known moves a step, in seconds.
pub const sweep_step: f64 = 1.0 / 30.0;

/// A bar `value` (0 to 1) full in the theme's accent, easing there; null,
/// a part of it running back and forth (it isn't known how far along it
/// is), or under Reduce Motion lit in its middle.
pub fn progress(c: *ui.Context, value: ?f32, opts: ProgressOptions) void {
    const t = theme.tokens(c);
    // The track's ends and the fill's: round, or the shape's corners.
    const ends: f32 = if (shape_mod.shape().capsule == .round) opts.height / 2 else shape_mod.corner(2);
    const track = shape_mod.capsule(ui.div(c).row().h(opts.height), ends).bg(t.surface_hover.mix(t.border, design.wash.track)).clip();
    // The parts in it have no width of their own: a bar as wide as it
    // likes is 200 points, whatever its value.
    const preferred = 200;
    c.node(track.index).style.width = if (opts.width == .auto) .{ .px = preferred } else opts.width;
    defer track.end();
    const fraction: ?f32 = if (value) |v| if (std.math.isNan(v)) null else std.math.clamp(v, 0, 1) else null;
    const fill = opts.color orelse t.primary;
    if (opts.label.len > 0) ui.access.describe(c, track.index, .{ .role = .progress_indicator, .label = opts.label, .value = if (fraction) |v| c.print("{d:.0}%", .{v * 100}) else "" });
    if (fraction) |v| {
        const shown = ui.motion.number(c, "progress", v, .{ .tween = .{ .duration = design.motion.settle } });
        _ = c.leaf(.{ .grow = shown, .height = .fill, .radius = ends, .background = fill }, .none, null);
        _ = c.leaf(.{ .grow = 1 - shown }, .none, null);
        return;
    }
    if (core.reducedMotion(c)) {
        _ = c.leaf(.{ .grow = 0.3 }, .none, null);
        _ = c.leaf(.{ .grow = 0.4, .height = .fill, .radius = ends, .background = fill }, .none, null);
        _ = c.leaf(.{ .grow = 0.3 }, .none, null);
        return;
    }
    const w = if (measure.lastSize(c, track.index)) |size| size.w else preferred;
    // In steps, each asking for the frame the next is drawn in; a frame
    // woken a little early counts as on the step it was asked for.
    const steps = @floor(c.time / sweep_step + 0.01);
    const u: f32 = @floatCast(@mod(steps * sweep_step * 0.8, 1));
    const e = ui.motion.Easing.sample(.ease_in_out, u)[0];
    _ = c.leaf(.{ .absolute = true, .offset = .{ .x = -0.4 * w + 1.4 * w * e, .y = 0 }, .width = .{ .px = w * 0.4 }, .height = .fill, .radius = ends, .background = fill }, .none, null);
    c.frameIn(@floatCast(@max(0.001, (steps + 1) * sweep_step - c.time)));
}

pub const PlaceholderOptions = struct {
    width: ui.Length = .fill,
    height: f32 = 14,
    radius: f32 = 6,
};

/// A placeholder where content will be, fading to 45% and back every
/// 1.6 s.
pub fn placeholder(c: *ui.Context, opts: PlaceholderOptions) void {
    const t = theme.tokens(c);
    var st: ui.Style = .{ .width = opts.width, .height = .{ .px = opts.height }, .radius = shape_mod.corner(opts.radius), .background = t.surface_hover.mix(t.border, 0.4) };
    if (!core.reducedMotion(c)) {
        const phase = @mod(c.time, breathe_seconds) / breathe_seconds;
        st.opacity = @floatCast(1 - 0.55 * (0.5 - 0.5 * @cos(2 * std.math.pi * phase)));
        c.frameIn(@floatCast(breathe_step));
    }
    _ = c.leaf(st, .none, null);
}

test {
    _ = @import("loading_tests.zig");
}
