//! The parts the controls are built with, for a control of the app's own
//! that acts and looks as they do beside them: a box that is a button, a
//! stop for Tab whose clicks go to what is in it, keys taken before the
//! app's shortcuts, the keyboard's ring when theirs shows, something
//! disabled dimmed as they dim it, a box's size from the last frame, text
//! cut short, a box in a `Surface`'s look, and the theme's colors and the
//! type scale as the controls use them. They keep their names as
//! the rest of the API does.
//!
//!     var box = controls.custom.surface(c, opts.card, .{ .fill = t.surface, .px = 10, .py = 8 });
//!     defer box.end();
//!     const it = controls.custom.button(c, box.index, .{ .disabled = opts.disabled });
//!     if (controls.custom.showRing(c, it.focused)) box = box.border(controls.custom.ring(c)).borderW(controls.custom.ringWidth(c));
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const focus = @import("focus.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const measure = @import("measure.zig");
const parts = @import("parts.zig");
const surface_mod = @import("surface.zig");
const shape_mod = @import("shape.zig");

// The keyboard and its ring.

/// How `button` takes the pointer and the keyboard.
pub const ButtonOptions = struct {
    /// Takes no activation of any kind (a click, a double, right, middle
    /// or secondary one, a press, a key, a screen reader's press), and Tab
    /// passes it by; it is still hovered, for a tooltip, without the hand. Describe it to a screen
    /// reader with `.enabled = false`.
    disabled: bool = false,
    /// Whether Tab reaches it. Off, a click still clicks it, as the
    /// pager's pages are clicked but reached by the keys another way.
    tab_stop: bool = true,
};

/// Interacts with a box that is a button: Tab reaches it with `tab_stop`,
/// and Enter or Space clicks it; disabled, nothing does. While the app
/// shows rings only for the keyboard (`setFocusRingShows(.keyboard)`), a
/// click leaves the keyboard where it was, as the controls' buttons do;
/// draw the ring when `showRing` says.
pub fn button(c: *ui.Context, index: u32, opts: ButtonOptions) ui.Interaction {
    return if (opts.disabled) focus.disabled(c, index) else focus.button(c, index, opts.tab_stop);
}
/// A box of no size in the open `box` that takes the keyboard for it, for
/// a control whose own box mustn't take clicks from what is in it (rows,
/// a scrollbar): Tab, `c.focusNext` just before `box`, or a click the
/// control passes on with `focusOn(c, own.id)`.
pub const take = focus.take;
/// Gives box `id` the keyboard, or none with 0: a click a control passes
/// on to the box `take` made. It is nanoui's `c.focusId`, which spends
/// the key and typing that led to it.
pub const focusOn = ui.focusId;
/// As `take`, only while the control wants the keyboard: not while it is
/// disabled or has nothing in it.
pub const takeIf = focus.takeIf;
/// Makes the shortcut nanoui offers for one of `keys` that key, before
/// the app's shortcuts see it: for a control with the keyboard that moves
/// with the arrows, Home and End, the page keys, Enter, Escape or
/// Backspace.
pub const keysOf = focus.keysOf;
/// A key, as `c.input.key` has it, for `keysOf`.
pub const Key = focus.Key;
/// Whether a control that has the keyboard (`focused`) shows its ring
/// now: as `setFocusRingShows` says.
pub const showRing = focus.showRing;
/// The ring's color: the app's (`c.focus_ring`), or the theme's accent.
pub const ring = focus.ring;
/// The ring's color for a control tinted its own way: the app's, or
/// `color`.
pub const ringIn = focus.ringIn;
/// The ring's width: the app's, or a point.
pub const ringWidth = focus.ringWidth;
/// The opacity of something disabled, as the controls dim it.
pub const dimmed = focus.dimmed;

// A screen reader.

/// Says `text` to a screen reader after this frame, joined with what the
/// controls say in it (a toast, a form's error): nanoui speaks one
/// announcement a frame, and one made with `ui.access.announce` is
/// replaced by a control's after it. Call it once for each message, when
/// it comes. False when it doesn't fit after what is said already:
/// another frame is drawn, to say it again in.
pub const announce = parts.say;

// The look.

/// The window theme's colors as the controls name and use them
/// (`surface`, `primary`, `muted`, `radius` and the rest).
pub const tokens = theme.tokens;
/// What `tokens` gives.
pub const Tokens = theme.Tokens;
/// The text size of a `Size` on the controls' type scale, in points, as
/// their text is sized.
pub const textSize = design.text;
/// The height of a control at a `Size`, in points, as the controls'
/// buttons and rows are: multiply it by `scale`.
pub const controlHeight = design.height;
/// A corner your control chooses itself, in the app's shape (`setShape`),
/// as the controls' corners are: `corner(t.radius) * scale`.
pub const corner = shape_mod.corner;
/// A glow's opacity your control chooses itself, in the app's shape.
pub const glow = shape_mod.glow;
/// A box as a capsule, its ends round or in the shape's corners as the
/// app's capsules are: `capsule(div, corner(5) * scale)`.
pub const capsule = shape_mod.capsule;

// Measuring.

/// A box's size as the last frame laid it out, or null in its first
/// frame; then, or when it changes, another frame is drawn at once.
pub const lastSize = measure.lastSize;
/// Whether the text just drawn was cut short, for a tooltip with the
/// whole of it; call it right after `ui.text`.
pub const cutOff = measure.cutOff;

// Surfaces.

/// A box in the caller's `Surface` over the control's own look
/// (`SurfaceOwn`), a column open for what goes in it; the caller ends it.
/// The boxed controls take their `card` this way.
pub const surface = surface_mod.open;
/// A control's own look where the caller's `Surface` leaves a field null:
/// its fill and border, corners, padding, gap, width and `scale`.
pub const SurfaceOwn = surface_mod.Own;
/// A length with `scale` applied: one in points grows, one relative to
/// the parent doesn't.
pub const scaled = surface_mod.scaled;

test {
    _ = @import("custom_tests.zig");
}
