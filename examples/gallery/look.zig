//! The gallery's theme: what a theme can set for the controls, applied
//! as an app applies its own, at the start of each frame: the controls'
//! shape with `controls.setShape`, and the colors, the shadows' color
//! and light or dark in the window's theme, which the window gives afresh
//! each frame. A look sets all of it at once (the standard one, Square,
//! Instrument, Paper, High contrast); the Theme view then changes any of
//! it, and ⌘⇧L or the palette steps to the next look.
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

    /// Its name, as the picker and the palette show it.
    pub fn name(l: Look) []const u8 {
        return switch (l) {
            .standard => "Standard",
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

/// Light, dark, or as the system is.
pub const Appearance = enum { system, light, dark };

/// The accents to choose from; null keeps the theme's.
pub const accents = [_]?ui.Color{ null, .hex(0x1f9d6b), .hex(0x7c3aed), .hex(0xd97706), .hex(0xe11d48) };

/// The key that steps to the next look.
pub const key: ui.Shortcut = .{ .key = 'l', .cmd = true, .shift = true };

/// What the gallery's theme sets, from a look and then by hand.
pub const Theme = struct {
    /// The look it started from.
    look: Look = .standard,
    shape: controls.Shape = .{},
    /// The shadows' opacity, times the theme's: 0 is flat.
    shadow: f32 = 1,
    /// One of `accents`, by index.
    accent: usize = 0,
    /// Edges and muted text darker.
    contrast: bool = false,
    appearance: Appearance = .system,

    /// The theme `look` sets, keeping light or dark as chosen.
    pub fn of(look: Look, appearance: Appearance) Theme {
        return switch (look) {
            .standard => .{ .appearance = appearance },
            .square => .{ .look = look, .shape = .{ .corner = 0, .glow = 0, .capsule = .corners }, .shadow = 0, .accent = 1, .appearance = appearance },
            .instrument => .{ .look = look, .shape = .{ .corner = 0.35, .glow = 1.4, .capsule = .corners }, .shadow = 0.5, .appearance = appearance },
            .paper => .{ .look = look, .shape = .{ .glow = 0 }, .shadow = 0, .appearance = appearance },
            .high_contrast => .{ .look = look, .shape = .{ .glow = 0 }, .shadow = 0, .contrast = true, .appearance = appearance },
        };
    }

    /// Starts again from `look`.
    pub fn pick(th: *Theme, look: Look) void {
        th.* = of(look, th.appearance);
    }

    /// Whether it was changed by hand since its look set it.
    pub fn custom(th: Theme) bool {
        return !std.meta.eql(th, of(th.look, th.appearance));
    }

    /// Puts it on the controls and on this frame's theme, the window's
    /// as `given` keeps it.
    pub fn apply(th: Theme, c: *ui.Context, given: *Given) void {
        given.restore(c);
        switch (th.appearance) {
            .system => {},
            .light => c.theme = ui.Theme.light,
            .dark => c.theme = ui.Theme.dark_theme,
        }
        controls.setShape(th.shape);
        const w = &c.theme;
        w.shadow = w.shadow.alpha(th.shadow);
        if (accents[th.accent]) |a| {
            w.accent = a;
            w.accent_hover = a.mix(if (w.dark) .white else .black, 0.15);
        }
        if (th.contrast) {
            w.border = w.muted;
            w.muted = w.text.mix(w.muted, 0.4);
        }
    }
};

/// The window's theme as nanoui gave it this frame, before the gallery's
/// theme was put on it. nanoui gives it once a frame, but builds the view
/// again in the same frame when a build changed what it shows (a click, a
/// menu closing), so a theme put on what the last build left would be put
/// on twice for a frame: its shadows fainter and its edges darker, or a
/// look just chosen over the one before.
pub const Given = struct {
    /// The frame it was kept in, by number and time: a frame whose scroll
    /// alone moved is drawn again without a build or a new number.
    frame: u64 = 0,
    time: f64 = -1,
    theme: ui.Theme = undefined,

    /// Keeps the window's theme at a frame's first build, and puts it back
    /// at the next ones.
    pub fn restore(g: *Given, c: *ui.Context) void {
        if (c.frame == g.frame and c.time == g.time) {
            c.theme = g.theme;
        } else g.* = .{ .frame = c.frame, .time = c.time, .theme = c.theme };
    }
};
