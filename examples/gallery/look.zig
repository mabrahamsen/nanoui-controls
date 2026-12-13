//! The gallery's two looks: the standard one, and another an app might
//! choose (square corners, no glows, a green accent), applied as an app
//! applies its theme, at the start of each frame: the controls' shape
//! with `controls.setShape`, the accent in the window's theme, which the
//! window gives afresh each frame. ⌘⇧L or the palette switches between
//! them, so every view shows what follows a design and what doesn't.
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;

pub const Look = enum { standard, other };

/// The key that switches the look.
pub const key: ui.Shortcut = .{ .key = 'l', .cmd = true, .shift = true };

const green: ui.Color = .hex(0x1f9d6b);

/// Puts `look` on the controls and on this frame's theme.
pub fn apply(c: *ui.Context, look: Look) void {
    switch (look) {
        .standard => controls.setShape(.{}),
        .other => {
            controls.setShape(.{ .corner = 0, .glow = 0 });
            c.theme.accent = green;
            c.theme.accent_hover = green.mix(if (c.theme.dark) .white else .black, 0.15);
        },
    }
}
