//! Text edited where it stands: a name or a title that turns into a field
//! when clicked, or when Space or Enter is pressed once Tab reaches it,
//! and back into text when the edit ends. Return keeps the new text and
//! Escape puts the old one back, the keyboard going back to the text
//! either way; leaving the field, by Tab or a click elsewhere, keeps the
//! new text as Return does.
//!
//! The caller keeps the text, and the field's buffer as nanoui's text
//! fields need it. The new text comes back once, as the edit ends; the
//! caller changes its own text, and until it does the old one shows:
//!
//!     if (controls.editableText(c, device.name, &s.name_field, .{ .label = "Name", .size = .lg, .weight = .semibold })) |name| s.rename(name);
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const measure = @import("measure.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");
const tips = @import("tooltip.zig");
const focus = @import("focus.zig");
const parts = @import("parts.zig");
const surface = @import("surface.zig");
const shape_mod = @import("shape.zig");

pub const Options = struct {
    /// What a screen reader calls it; empty, the text names it.
    label: []const u8 = "",
    /// The text's size on the type scale; `text_size` in points, over it.
    size: theme.Size = .md,
    text_size: ?f32 = null,
    /// The text's weight, at rest and while edited.
    weight: ui.Weight = .regular,
    /// In the theme's monospaced font.
    mono: bool = false,
    /// Shown muted while the text is empty.
    placeholder: []const u8 = "",
    /// Misspelled words are underlined while the text is edited, and a
    /// screen reader is told of them, as nanoui's text field does (checked
    /// on macOS): for prose, not for names of files, paths or code.
    spelling: bool = false,
    /// The parent's width, or in a row the room the rest leaves; `.auto`
    /// is as wide as its text, and grows with it while it is edited. A
    /// width in points is multiplied by `scale`.
    width: ui.Length = .fill,
    /// Why the caller refused the last text: under it in the theme's
    /// danger color while it isn't being edited, and said once as it
    /// appears. The caller clears it.
    error_text: []const u8 = "",
    /// Under it after an empty text went back, until the next edit, `{}`
    /// standing for the text kept.
    empty_text: []const u8 = "Can't be empty: kept “{}”.",
    /// An empty text is kept, as one cleared, rather than going back.
    allow_empty: bool = false,
    /// The caller's change is out: the text sent shows in the old one's
    /// place, `pending_text` beside it, and it can't be edited until the
    /// caller answers and clears it.
    pending: bool = false,
    pending_text: []const u8 = "Saving…",
    /// Its tooltip, and what a screen reader hears it does.
    edit_text: []const u8 = "Rename",
    /// Dimmed, its text alone: not edited, and not reached by Tab.
    disabled: bool = false,
    scale: f32 = 1,
};

/// The room around the text across, in points before `scale`.
const pad_x: f32 = 10;
/// The room around it down, before `scale`, over nanoui's bare field's
/// own (`field_pad_y`): 7 points down with the two.
const pad_y: f32 = 5;
/// nanoui's bare text field's padding down, which it doesn't scale: the
/// text at rest has it too, so it sits where the field's text will.
const field_pad_y: f32 = 2;

/// What it keeps between frames, under its own box's id.
const State = struct {
    editing: bool = false,
    /// The field had the keyboard as the last frame left it.
    had: bool = false,
    /// An empty text went back: a line says so until the next edit.
    emptied: bool = false,
    /// A change went out, in frame `sent_at`: while the caller says it is
    /// `pending`, the text sent shows.
    sent: bool = false,
    sent_at: u64 = 0,
    /// The field's id, to tell where the keyboard went.
    field: u64 = 0,
};

/// `text`, which a click, or Space or Enter, turns into a field editing
/// `buffer`. Returns the new text, trimmed, in the frame's memory, once:
/// in the frame an edit ends with a change. Else null: the same text,
/// with or without spaces around it, an edit put back, or an empty text
/// without `allow_empty`.
pub fn editableText(c: *ui.Context, text: []const u8, buffer: *ui.TextBuffer, opts: Options) ?[]const u8 {
    const t = theme.tokens(c);
    const k = opts.scale;
    const style: ui.TextStyle = .{ .size = opts.text_size orelse design.text(opts.size), .weight = opts.weight, .mono = opts.mono };
    var outer = ui.div(c).column().gap(2 * k);
    defer outer.end();
    // Kept in the control's own box, so each keeps its own: a copy while
    // it builds, as its tooltip and its error can move nanoui's store of
    // state, written back before the box ends.
    var kept = core.stateIn(c, State, "editable-text").*;
    defer core.stateIn(c, State, "editable-text").* = kept;
    const s = &kept;
    // The text sent shows while the caller says it is out, and goes once
    // the caller answers.
    if (s.sent and !opts.pending and c.frame > s.sent_at) s.sent = false;
    const shown = if (opts.pending and s.sent) trimmed(buffer.text()) else text;
    var result: ?[]const u8 = null;

    if (opts.disabled) outer = outer.opacity(focus.dimmed);
    // The box the text sits in, at rest and while edited: the button the
    // keyboard comes back to.
    var frame = ui.div(c).row().wFull().itemsCenter().gap(6 * k).px(pad_x * k).py(pad_y * k).rounded(shape_mod.corner(t.radius) * k);
    const own = c.node(frame.index).id;

    if (s.editing) {
        if (opts.disabled or opts.pending) {
            // It can't be edited now: the text goes back.
            if (inField(c, s)) c.focusId(own);
            stop(c, s);
        } else if (inField(c, s) and escaped(c, s.field)) {
            core.takeKey(c);
            core.takeTyping(c, s.field);
            c.focusId(own);
            stop(c, s);
        } else if (pressedOutside(c, own) or (s.had and !inField(c, s))) {
            // Left by a click elsewhere, or the keyboard gone: kept. A
            // button that leaves the keyboard where it was leaves it on
            // the text.
            if (inField(c, s)) c.focusId(own);
            result = commit(c, s, buffer, text, opts);
        }
    }

    if (s.editing) {
        frame = frame.bg(t.surface).border(t.primary);
        // A press on the frame's room keeps the keyboard in the field.
        _ = parts.still(c, frame);
        const at = core.nextIndex(c);
        const r = ui.textField(c, buffer, .{ .placeholder = opts.placeholder, .label = opts.label, .width = .fill, .size = style.size, .weight = style.weight, .mono = style.mono, .spelling = opts.spelling, .bare = true });
        if (core.made(c, at)) s.field = c.node(at).id;
        if (r.submitted) {
            c.focusId(own);
            result = commit(c, s, buffer, text, opts);
        } else if (s.had and !r.focused) {
            // Tab took the keyboard on: kept, and the keyboard goes on.
            result = commit(c, s, buffer, text, opts);
        } else s.had = r.focused;
        frame.end();
        const words = if (buffer.text().len > 0) buffer.text() else opts.placeholder;
        c.node(outer.index).style.width = widthOf(c, opts, style, words, 0);
        return result;
    }

    const editable = !opts.disabled and !opts.pending;
    // The hand only over a text that can be edited.
    const hand = core.handOnClick(c, false);
    if (editable) _ = core.handOnClick(c, hand);
    // Pending, it keeps the keyboard it has, but doesn't act on it.
    const it = if (opts.disabled) focus.disabled(c, frame.index) else focus.button(c, frame.index, true);
    _ = core.handOnClick(c, hand);
    if (editable and it.hovered) frame = frame.bg(t.surface_hover).border(t.border);
    if (!opts.disabled and focus.showRing(c, it.focused)) frame = frame.border(focus.ring(c)).borderW(focus.ringWidth(c));
    if (editable) tips.show(c, it, opts.edit_text, .{});
    const empty = shown.len == 0;
    {
        defer frame.end();
        const line = ui.div(c).row().wFull().itemsCenter().gap(6 * k).py(field_pad_y);
        defer line.end();
        // Cut short with "…" where its room ends, as nanoui shrinks it
        // in its row, with what is pending beside it.
        var words = style;
        words.color = if (empty) t.muted else t.foreground;
        words.truncate = .ellipsis;
        ui.text(c, if (empty) opts.placeholder else shown, words);
        if (opts.pending) ui.text(c, opts.pending_text, .{ .size = style.size, .mono = style.mono, .color = t.muted });
    }
    ui.access.describe(c, frame.index, .{
        .role = if (editable) .button else .static_text,
        .label = if (opts.label.len > 0) opts.label else if (empty) opts.placeholder else shown,
        .value = if (opts.label.len > 0) shown else "",
        .hint = if (opts.pending) opts.pending_text else if (editable) opts.edit_text else "",
        .enabled = !opts.disabled,
    });
    const pending_w = if (opts.pending) 6 * k + @ceil(measure.textWidth(c, opts.pending_text, .{ .size = style.size, .mono = style.mono })) else 0;
    c.node(outer.index).style.width = widthOf(c, opts, style, if (empty) opts.placeholder else shown, pending_w);

    const under = if (s.emptied) fill(c, opts.empty_text, text) else opts.error_text;
    if (under.len > 0) {
        parts.announceOnce(c, under);
        const box = ui.div(c).row().wFull().pl(pad_x * k);
        defer box.end();
        ui.text(c, under, .{ .size = @min(style.size, design.text(theme.Size.sm)), .color = parts.readable(t, t.danger, 0), .wrap = true });
    }

    if (editable and it.clicked) {
        buffer.set(text);
        buffer.want_selection = .{ 0, buffer.text().len };
        buffer.focus();
        s.* = .{ .editing = true, .field = s.field };
        // The field shows in this frame.
        c.changed = true;
    }
    return result;
}

/// Ends the edit, and keeps its text: the new text, trimmed, when it
/// differs from `text` and may be kept, which goes out as the caller's
/// change.
fn commit(c: *ui.Context, s: *State, buffer: *ui.TextBuffer, text: []const u8, opts: Options) ?[]const u8 {
    stop(c, s);
    const typed = trimmed(buffer.text());
    if (std.mem.eql(u8, typed, trimmed(text))) return null;
    if (typed.len == 0 and !opts.allow_empty) {
        s.emptied = true;
        return null;
    }
    s.sent = true;
    s.sent_at = c.frame;
    return c.print("{s}", .{typed});
}

/// The field has the keyboard.
fn inField(c: *const ui.Context, s: *const State) bool {
    return s.field != 0 and c.focusedId() == s.field;
}

/// Ends the edit, and the text shows at rest in this frame.
fn stop(c: *ui.Context, s: *State) void {
    s.editing = false;
    s.had = false;
    c.changed = true;
}

/// Escape was pressed, as a key or as a text field's command (as the
/// Mac's text system sends it) for `field`, before the field reads it.
fn escaped(c: *ui.Context, field: u64) bool {
    focus.keysOf(c, &.{.escape});
    if (c.input.key == .escape) return true;
    for (c.input.opsFor(field)) |op| switch (op) {
        .command => |cmd| if (cmd == .cancel) return true,
        else => {},
    };
    return false;
}

/// The pointer went down outside box `id`, as the last frame laid it
/// out: on a box that takes the keyboard, or on one that leaves it where
/// it was.
fn pressedOutside(c: *const ui.Context, id: u64) bool {
    if (!c.input.pressed) return false;
    const r = c.rects.get(id) orelse return false;
    const m = c.input.mouse;
    return m.x < r.x or m.y < r.y or m.x >= r.x + r.w or m.y >= r.y + r.h;
}

/// The width of the outer box: `opts.width`, or with `.auto` the room
/// `words` and `extra` points take in it.
fn widthOf(c: *ui.Context, opts: Options, style: ui.TextStyle, words: []const u8, extra: f32) ui.Length {
    if (opts.width != .auto) return surface.scaled(opts.width, opts.scale);
    // The caret's room after the last character.
    const caret: f32 = 2;
    return .{ .px = @ceil(measure.textWidth(c, words, style)) + extra + caret + 2 * pad_x * opts.scale };
}

/// `pattern` with `{}` standing for `kept`.
fn fill(c: *ui.Context, pattern: []const u8, kept: []const u8) []const u8 {
    const at = std.mem.indexOf(u8, pattern, "{}") orelse return pattern;
    return c.print("{s}{s}{s}", .{ pattern[0..at], kept, pattern[at + 2 ..] });
}

/// `s` without the spaces and line ends around it.
fn trimmed(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}

test {
    _ = @import("editable_text_tests.zig");
}
