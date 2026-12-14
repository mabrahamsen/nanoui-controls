//! The app's shape: how round the controls' corners are and how strongly
//! what glows in them glows, set once for every control, as a theme sets
//! their colors. It scales what a control chooses itself: a corner fixed
//! in it or taken from the tokens' `radius`, and a glow fixed in it or an
//! option left to its default. A number the caller gives draws as given.
//! A capsule's ends (a pill, a chip, a count) are round, or take the
//! shape's corners (`capsule`); what is round by what it is (a dot, a
//! swatch, a knob) stays round. A shadow under a box is not a glow: it is
//! in the window theme's shadow color, which a flat theme makes clear.
//!
//! The shape is the app's, one for every window, where the colors are
//! each window's (`c.theme`): an app whose windows have different themes
//! sets it with each window's theme, as it draws that window.
//!
//!     controls.setShape(.{ .corner = 0.35, .glow = 1.4, .capsule = .corners });
const nanoui = @import("nanoui");
const ui = nanoui.ui;

/// How a capsule's ends are drawn.
pub const Capsule = enum {
    /// Fully round, whatever the corners.
    round,
    /// The corners a box of its size takes in the shape: square where
    /// `corner` is 0.
    corners,
};

/// How round and how glowing the controls are, over their own look.
pub const Shape = struct {
    /// The corners the controls choose themselves, times this: 0 is
    /// square.
    corner: f32 = 1,
    /// The glows the controls choose themselves, times this: 0 is none.
    glow: f32 = 1,
    /// A capsule's ends: a pill's, a filter chip's, a count's, a tag
    /// drawn as a pill and a progress bar's track.
    capsule: Capsule = .round,
};

/// The app's, set with `setShape`.
var current: Shape = .{};

/// Sets the shape of every control, once or each frame from the app's
/// theme.
pub fn setShape(s: Shape) void {
    current = s;
}

/// The shape every control is drawn in.
pub fn shape() Shape {
    return current;
}

/// A corner a control chooses itself, `r` in its own look, in the app's
/// shape.
pub fn corner(r: f32) f32 {
    return @max(0, r * current.corner);
}

/// A glow's opacity a control chooses itself, `g` in its own look, in the
/// app's shape.
pub fn glow(g: f32) f32 {
    return @max(0, g * current.glow);
}

/// `d` as a capsule: its ends fully round, or, where the shape's capsules
/// take its corners, corners of `r`, a corner already in the shape
/// (`corner`) or given.
pub fn capsule(d: ui.Div, r: f32) ui.Div {
    return switch (current.capsule) {
        .round => d.roundedFull(),
        .corners => d.rounded(@max(0, r)),
    };
}

const std = @import("std");

test "a shape scales the corners and glows controls choose themselves, never below none" {
    defer setShape(.{});
    try std.testing.expectEqual(@as(f32, 8), corner(8));
    setShape(.{ .corner = 0.25, .glow = 0 });
    try std.testing.expectEqual(@as(f32, 2), corner(8));
    try std.testing.expectEqual(@as(f32, 0), glow(0.8));
    setShape(.{ .corner = -1 });
    try std.testing.expectEqual(@as(f32, 0), corner(8));
}

test {
    _ = @import("shape_tests.zig");
}
