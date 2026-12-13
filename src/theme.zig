//! What the controls read from the window's theme: its colors, named for
//! what they paint (`tokens`), a status's color (`statusColor`), and the
//! names for a size and a status that the controls' options take. The
//! colors come from `c.theme` each frame, as nanoui's kit takes them, so
//! the controls follow each app's theme, light and dark, and sit beside
//! the kit's own controls in the same colors.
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

test "the colors are the kit's, in nanoui's themes and in one that sets its own" {
    var own = ui.Theme.light;
    own.info = .hex(0x114488);
    own.warning = .hex(0xaa3300);
    own.danger_text = .black;
    var own_dark = ui.Theme.dark_theme;
    own_dark.info = .hex(0x88aaff);
    for ([_]ui.Theme{ ui.Theme.light, ui.Theme.dark_theme, own, own_dark }) |th| {
        var c: ui.Context = undefined;
        c.theme = th;
        const want = nanoui.kit.tokens(&c);
        const got = tokens(&c);
        // Every color the kit names, so one it adds shows here.
        inline for (@typeInfo(nanoui.kit.Tokens).@"struct".field_names) |name| {
            try std.testing.expectEqual(@field(want, name), @field(got, name));
        }
        for ([_]Status{ .neutral, .info, .success, .warning, .danger }) |s| {
            try std.testing.expectEqual(nanoui.kit.statusColor(want, s), statusColor(got, s));
        }
    }
}
