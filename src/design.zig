//! The controls' design: the values they are drawn with besides the
//! theme's colors (`theme.zig`) and the app's shape (`shape.zig`), each
//! named once for what it is, so the design changes in one place. The
//! type scale, how long things take to move, how high a box stands,
//! which layer an overlay is on, and how strongly a color is laid on.
//! Their values are the controls' own look (they began as the kit's); a
//! value a control uses once and only there stays in the control. Not a control of its own.
//!
//!     ui.text(c, label, .{ .size = design.text(opts.size) - 1 });
//!     d = d.shadow(design.toast.of(t, k));
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const theme = @import("theme.zig");

/// The text and height of each size, `xs` to `lg`.
pub const Scale = struct {
    text: [4]f32 = .{ 11, 12.5, 14, 16 },
    height: [4]f32 = .{ 22, 28, 34, 42 },
};

/// The type scale the controls draw with.
var scale: Scale = .{};

/// The text size, in points, of a control at `size`.
pub fn text(size: theme.Size) f32 {
    return scale.text[@backingInt(size)];
}

/// The height, in points, of a control at `size`: a button's, a row's.
pub fn height(size: theme.Size) f32 {
    return scale.height[@backingInt(size)];
}

/// Sets the type scale, for the tests that every control takes it.
pub fn setScale(s: Scale) void {
    scale = s;
}

/// How long things take to move, in seconds, and how they spring.
pub const motion = struct {
    /// A tooltip appearing, a row's wash under the pointer.
    pub const quick: f32 = 0.12;
    /// A button dimming as it is disabled.
    pub const fade: f32 = 0.2;
    /// The window dimming under the command palette.
    pub const dim: f32 = 0.18;
    /// A section or a group opening and closing.
    pub const fold: f32 = 0.22;
    /// A value easing to a new one: a meter, a gauge, a chart's parts, a
    /// progress bar.
    pub const settle: f32 = 0.35;
    /// A selection sliding to its row, a panel or a toast arriving.
    pub const move = ui.motion.Spring.snappy;
    /// A button giving under a press and springing back.
    pub const press = ui.motion.Spring.bouncy;
};

/// How high a box stands: its shadow, in the theme's shadow color at
/// `opacity`, `blur` across and `y` down.
pub const Elevation = struct {
    opacity: f32,
    blur: f32,
    y: f32,

    /// The shadow, its lengths times `k`.
    pub fn of(e: Elevation, t: theme.Tokens, k: f32) ui.Shadow {
        return .{ .color = t.shadow.alpha(e.opacity), .blur = e.blur * k, .y = e.y * k };
    }
};

/// A button lifted a little off the page.
pub const raised: Elevation = .{ .opacity = 0.4, .blur = 2, .y = 1 };
/// A tooltip over what it explains.
pub const floating: Elevation = .{ .opacity = 0.5, .blur = 8, .y = 2 };
/// A toast over the window.
pub const toast: Elevation = .{ .opacity = 0.9, .blur = 24, .y = 8 };
/// A panel over a dimmed window: the command palette.
pub const dialog: Elevation = .{ .opacity = 1, .blur = 40, .y = 16 };
/// How far a glow (a lit bar, a meter's segment) spreads, in points.
pub const glow_blur: f32 = 6;

/// The layers the overlays are drawn on, over the page: between the kit's
/// popovers (20) and its tooltips (30), the toasts under the tooltips.
pub const layer = struct {
    /// What dims the window under the command palette.
    pub const dim: u8 = 22;
    /// The command palette.
    pub const palette: u8 = 23;
    /// The toasts.
    pub const toasts: u8 = 25;
    /// A tooltip, over everything else.
    pub const tooltip: u8 = 30;
};

/// How strongly a color is laid on what it marks, from 0 to 1.
pub const wash = struct {
    /// A chosen row's or a tinted box's fill: the sidebar's selection, an
    /// icon tile, a chip.
    pub const selected: f32 = 0.12;
    /// A count that alerts, on the danger color.
    pub const alert: f32 = 0.14;
    /// A box's edge in its status's color: a panel's, a form section's.
    pub const edge: f32 = 0.5;
    /// A ring in a control's own color, before the app's `focus_ring`.
    pub const ring: f32 = 0.6;
    /// A row or a box under the pointer, of the hovered surface.
    pub const hovered: f32 = 0.6;
    /// A track where no bar or part is: the hovered surface toward the
    /// border.
    pub const track: f32 = 0.5;
};

test {
    _ = @import("design_tests.zig");
}
