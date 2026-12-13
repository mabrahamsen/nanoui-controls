//! What the controls read from the window's theme: its colors, named for
//! what they paint (`tokens`), a status's color (`statusColor`), and the
//! names for a size and a status that the controls' options take. The
//! colors come from `c.theme` each frame, so the controls follow each
//! app's theme, light and dark, its own status colors too.
//!
//!     const t = theme.tokens(c);
//!     ui.text(c, "Saved", .{ .color = theme.statusColor(t, .success) });
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const Color = ui.Color;

/// A control's size, as the kit names its own: its text and its height
/// (`text()`, `height()`). The kit's type, so an app sizes the kit's
/// controls and these with one value.
pub const Size = nanoui.kit.Size;

/// How something stands: neutral, info, success, warning or danger. The
/// kit's type, as `Size` is.
pub const Status = nanoui.kit.Status;

/// The theme's colors, named for what they paint.
pub const Tokens = struct {
    background: Color,
    foreground: Color,
    muted: Color,
    border: Color,
    surface: Color,
    surface_hover: Color,
    primary: Color,
    primary_hover: Color,
    primary_foreground: Color,
    danger: Color,
    /// The text on a filled danger color: the theme's `danger_text`,
    /// white when it sets none.
    danger_foreground: Color,
    success: Color,
    warning: Color,
    info: Color,
    popover: Color,
    overlay: Color,
    shadow: Color,
    /// A box's corners, in points.
    radius: f32 = 8,

    /// The colors of `th`, with those a theme may leave out (`warning`,
    /// `info`, `danger_text`) filled in for its light or dark.
    pub fn fromTheme(th: ui.Theme) Tokens {
        return .{
            .background = th.background,
            .foreground = th.text,
            .muted = th.muted,
            .border = th.border,
            .surface = th.surface,
            .surface_hover = th.surface_hover,
            .primary = th.accent,
            .primary_hover = th.accent_hover,
            .primary_foreground = th.accent_text,
            .danger = th.danger,
            .danger_foreground = th.danger_text orelse .white,
            .success = th.success,
            .warning = th.warning orelse if (th.dark) .hex(0xe0a33a) else .hex(0xc27c0e),
            .info = th.info orelse if (th.dark) .hex(0x5aa8f0) else .hex(0x2f78c4),
            .popover = th.surface,
            .overlay = Color.black.alpha(if (th.dark) 0.55 else 0.35),
            .shadow = th.shadow,
        };
    }
};

/// The window's colors this frame.
pub fn tokens(c: *const ui.Context) Tokens {
    return .fromTheme(c.theme);
}

/// A status's color: the muted text for neutral.
pub fn statusColor(t: Tokens, status: Status) Color {
    return switch (status) {
        .neutral => t.muted,
        .info => t.info,
        .success => t.success,
        .warning => t.warning,
        .danger => t.danger,
    };
}

test "the colors follow the window's theme, light and dark, and a theme's own status colors" {
    var c: ui.Context = undefined;
    c.theme = ui.Theme.light;
    const light = tokens(&c);
    c.theme = ui.Theme.dark_theme;
    const dark = tokens(&c);
    try std.testing.expect(!std.meta.eql(light.background, dark.background));
    try std.testing.expect(!std.meta.eql(light.foreground, dark.foreground));
    var own = ui.Theme.light;
    own.info = .hex(0x114488);
    own.warning = .hex(0xaa3300);
    own.danger = .hex(0x990011);
    c.theme = own;
    const t = tokens(&c);
    try std.testing.expectEqual(own.info, statusColor(t, .info));
    try std.testing.expectEqual(own.warning, statusColor(t, .warning));
    try std.testing.expectEqual(own.danger, statusColor(t, .danger));
}
