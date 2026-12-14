//! The gallery's number to step through, its own: the figure between two
//! of the controls' icon buttons, one taking `step` off and one adding it,
//! from `min` to `max`. Tab reaches each button, and Enter or Space
//! presses it.
const nanoui = @import("nanoui");
const controls = @import("nanoui_controls");
const ui = nanoui.ui;

pub const Options = struct {
    min: f64,
    max: f64,
    step: f64 = 1,
    /// What it is, for a screen reader: its buttons are "Less" and "More"
    /// of it.
    label: []const u8,
    disabled: bool = false,
};

/// `value` between two buttons; true when one of them changed it.
pub fn stepper(c: *ui.Context, value: *f64, opts: Options) bool {
    const row = ui.div(c).row().itemsCenter().gap(4);
    defer row.end();
    var changed = false;
    if (controls.iconButton(c, "minus", .{ .variant = .default, .label = c.print("Less {s}", .{opts.label}), .disabled = opts.disabled or value.* <= opts.min }).clicked) {
        value.* = @max(opts.min, value.* - opts.step);
        changed = true;
    }
    {
        const figure = ui.div(c).w(44).center();
        defer figure.end();
        ui.text(c, c.print("{d}", .{value.*}), .{ .mono = true, .color = if (opts.disabled) controls.custom.tokens(c).muted else null });
    }
    if (controls.iconButton(c, "plus", .{ .variant = .default, .label = c.print("More {s}", .{opts.label}), .disabled = opts.disabled or value.* >= opts.max }).clicked) {
        value.* = @min(opts.max, value.* + opts.step);
        changed = true;
    }
    return changed;
}
