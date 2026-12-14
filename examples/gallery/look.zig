//! The gallery's looks: the standard one, and others an app might choose,
//! each what a theme can set today, applied as an app applies its theme,
//! at the start of each frame: the controls' shape with
//! `controls.setShape`, the colors and the shadows' color in the window's
//! theme, which the window gives afresh each frame. ⌘⇧L steps through
//! them and the palette names them, so every view shows what follows a
//! design and what doesn't.
const std = @import("std");
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;

pub const Look = enum {
    /// The controls as they come.
    standard,
    /// Square, its capsules too, without glows or shadows, in green.
    square,
    /// An instrument's panel: small corners, capsules in them, stronger
    /// glows and fainter shadows.
    instrument,
    /// Paper: nothing glows or floats.
    paper,
    /// Edges and muted text darker, without glows or shadows: whether a
    /// border's color alone gives a heavier edge.
    high_contrast,

    /// Its name, as the palette lists it.
    pub fn name(l: Look) []const u8 {
        return switch (l) {
            .standard => "The standard look",
            .square => "Square",
            .instrument => "Instrument",
            .paper => "Paper",
            .high_contrast => "High contrast",
        };
    }

    /// The look after it, round to the first.
    pub fn next(l: Look) Look {
        const all = std.enums.values(Look);
        const at = std.mem.indexOfScalar(Look, all, l).?;
        return all[(at + 1) % all.len];
    }
};

/// The key that steps to the next look.
pub const key: ui.Shortcut = .{ .key = 'l', .cmd = true, .shift = true };

const green: ui.Color = .hex(0x1f9d6b);

/// Puts `look` on the controls and on this frame's theme.
pub fn apply(c: *ui.Context, look: Look) void {
    const th = &c.theme;
    switch (look) {
        .standard => controls.setShape(.{}),
        .square => {
            controls.setShape(.{ .corner = 0, .glow = 0, .capsule = .corners });
            th.accent = green;
            th.accent_hover = green.mix(if (th.dark) .white else .black, 0.15);
            // Flat: every shadow is in the theme's shadow color.
            th.shadow = th.shadow.alpha(0);
        },
        .instrument => {
            controls.setShape(.{ .corner = 0.35, .glow = 1.4, .capsule = .corners });
            th.shadow = th.shadow.alpha(0.5);
        },
        .paper => {
            controls.setShape(.{ .glow = 0 });
            th.shadow = th.shadow.alpha(0);
        },
        .high_contrast => {
            controls.setShape(.{ .glow = 0 });
            th.shadow = th.shadow.alpha(0);
            th.border = th.muted;
            th.muted = th.text.mix(th.muted, 0.4);
        },
    }
}
