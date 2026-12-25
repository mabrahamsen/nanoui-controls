//! Taking the keyboard for a control whose own box mustn't take clicks,
//! shared by the grid, the sidebar, the swatches and the choices, with
//! the entry at its keys where a screen reader finds the keyboard; a box
//! that is a button; where the keyboard goes as a box that has it goes;
//! and the look every control gives the keyboard's ring, when it shows,
//! and something disabled. Not a control of its own.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const core = @import("core.zig");
const theme = @import("theme.zig");
const design = @import("design.zig");

/// The ring around a control that has the keyboard: the app's
/// (`c.focus_ring`), so every focusable box shows the keyboard alike, or
/// else the theme's accent.
pub fn ring(c: *ui.Context) ui.Color {
    return ringIn(c, theme.tokens(c).primary.alpha(design.wash.ring));
}

/// The ring for a control tinted its own way: the app's, or else `color`.
pub fn ringIn(c: *const ui.Context, color: ui.Color) ui.Color {
    return if (c.focus_ring) |r| r.color else color;
}

/// The ring's width: the app's, or a point.
pub fn ringWidth(c: *const ui.Context) f32 {
    return if (c.focus_ring) |r| r.width else 1;
}

/// When a control's ring shows.
pub const RingShows = enum {
    /// While the control has the keyboard and the keyboard or a screen
    /// reader put it there, as nanoui rings a focusable box
    /// (`c.focus_indicated`): a click hides it until the next key.
    focused,
    /// Only while the keyboard is in use (`c.keyboard_modality`: a key
    /// shows it, the pointer hides it), as on a Mac; and a click on a
    /// control that is a button leaves the keyboard where it was.
    keyboard,
};

/// When every control's ring shows: the app's, set once with
/// `setRingShows`.
var ring_shows: RingShows = .focused;

/// Sets when every control's ring shows, once, as the app sets
/// `c.focus_ring`.
pub fn setRingShows(shows: RingShows) void {
    ring_shows = shows;
}

/// A control that has the keyboard (`focused`) shows its ring now.
pub fn showRing(c: *const ui.Context, focused: bool) bool {
    return focused and switch (ring_shows) {
        .focused => core.focusShown(c),
        .keyboard => core.keyboardInUse(c),
    };
}

/// Puts the keyboard back on `was` after a press on the box of `it`
/// moved it, to the box (a Tab stop) or to none (a box that isn't one),
/// as a press on a button beside an editor leaves the editor typing.
pub fn keepKeyboard(c: *ui.Context, it: *ui.Interaction, was: u64) void {
    const now = c.focusedId();
    if (!c.input.pressed or now == was or !it.hovered) return;
    if (now != it.id and now != 0) return;
    core.moveFocus(c, was);
    it.focused = false;
}

/// The interaction of a disabled box: hovered, for a hint, with no hand
/// and no activation of any kind (a click, a double, right, middle or
/// secondary one, a press, a key, a screen reader's press), and the
/// keyboard left where it was.
pub fn disabled(c: *ui.Context, index: u32) ui.Interaction {
    const hand = core.handOnClick(c, false);
    defer _ = core.handOnClick(c, hand);
    const was = c.focusedId();
    const it = c.interact(index, .{});
    // A press begun here, or still held when disabled, must not click
    // the box if it is enabled again before release.
    core.cancelPress(c, it.id);
    core.moveFocus(c, was);
    return .{ .id = it.id, .rect = it.rect, .hovered = it.hovered, .pressed = false, .clicked = false, .focused = false };
}

/// Interacts with a box that is a button, `focusable` or not, as
/// `c.interact` does: Tab reaches it, and Enter or Space clicks it. With
/// `.keyboard`, a click on it leaves the keyboard where it was, and the
/// ring nanoui draws round it (the app's `c.focus_ring`) comes off while
/// the pointer is in use; the control draws its own ring when
/// `showRing` says.
pub fn button(c: *ui.Context, index: u32, focusable: bool) ui.Interaction {
    const style = c.node(index).style;
    const was = c.focusedId();
    var it = c.interact(index, .{ .focusable = focusable });
    if (ring_shows == .focused) return it;
    keepKeyboard(c, &it, was);
    if (!showRing(c, it.focused)) {
        const n = c.node(index);
        n.style.border = style.border;
        n.style.border_width = style.border_width;
    }
    return it;
}

/// A key, as `c.input.key` has it.
pub const Key = core.Key;

/// Takes the shortcut nanoui offers for a key in `keys` before the key
/// itself (on the Mac, every key, while no text field has the keyboard),
/// and makes it that key, for a control with the keyboard to
/// handle as it does the key: its keys are then its own, and the app's
/// shortcuts don't see them first. Not with ⌘, ⌃ or ⌥, nor with a Shift
/// that `c.input.shift` doesn't say, so the control reads the key as it
/// was pressed.
pub fn keysOf(c: *ui.Context, keys: []const Key) void {
    const s = c.input.shortcut orelse return;
    if (s.cmd or s.ctrl or s.alt or s.shift != c.input.shift) return;
    const S = ui.Shortcut;
    const key: Key = switch (s.key) {
        S.up => .up,
        S.down => .down,
        S.left => .left,
        S.right => .right,
        S.home => .home,
        S.end => .end,
        S.page_up => .page_up,
        S.page_down => .page_down,
        S.enter => .enter,
        S.escape => .escape,
        S.backspace => .backspace,
        else => return,
    };
    if (std.mem.indexOfScalar(Key, keys, key) == null or !core.takeShortcut(c, s)) return;
    core.setKey(c, key);
}

/// The opacity of something disabled: there, but not now.
pub const dimmed = 0.45;

/// A box of no size, made in the open `box`, that takes the keyboard for
/// it: from Tab, from a click the control passes on (`c.focusId(own.id)`),
/// or from `c.focusNext` just before `box` was made, which names `box`
/// and is moved to it. It has no size, as `box` taking clicks would take
/// them from what is in it, such as a scrollbar.
pub fn take(c: *ui.Context, box: ui.Div) ui.Interaction {
    return takeIf(c, box, true);
}

/// As `take`, when the control `wants` the keyboard: one that is disabled
/// or has nothing in it doesn't take Tab. The box is made either way, so
/// what follows it keeps its place. It is focused only while it wants the
/// keyboard: disabled with it, it takes no key in that frame.
pub fn takeIf(c: *ui.Context, box: ui.Div, wants: bool) ui.Interaction {
    return grab(c, c.node(box.index).id, wants);
}

/// As `takeIf`, for a control that moves its keys among entries (rows,
/// options): the box that takes the keyboard is keyed by `at`, the entry
/// at the keys, so the keyboard moves to a box of another id as they
/// move, and the entry's element takes that id (`atKeys`). A screen
/// reader then hears the entry as the keyboard comes and as the keys
/// move, as it hears a box that takes the keyboard itself. `named` is the
/// id `c.focusNext` names just before the control: the id of its first
/// box, keyed or not.
pub fn takeAt(c: *ui.Context, named: u64, wants: bool, at: u64) ui.Interaction {
    const key = c.print("keys-at-{x}", .{at});
    // The id the box had the last time it was made, which the keyboard
    // follows to this one.
    const kept = c.state(struct { id: u64 = 0 }, "keys-at");
    const last = kept.id;
    kept.id = c.peekId(key);
    ui.key(c, key);
    var own = grab(c, named, wants);
    if (wants and last != 0 and c.focusedId() == last and last != own.id) {
        core.moveFocus(c, own.id);
        own.focused = true;
    }
    return own;
}

/// Makes the element described for box `index`, the entry at a control's
/// keys, the one a screen reader finds where the keyboard is: its id
/// becomes `own`, the id of the box that has the keyboard (`takeAt`).
/// Call it while the control has the keyboard. Its place in the order a
/// screen reader walks stays as it is. A screen reader's press on it
/// presses `own` (`clicked`): the control acts on it as on a click on
/// the entry.
pub fn atKeys(c: *ui.Context, own: u64, index: u32) void {
    core.describeAs(c, index, own);
}

/// A click from the keys or a screen reader, not the pointer: Enter or
/// Space on a box that has the keyboard, or a screen reader's press. The
/// pointer's comes as it is let go.
pub fn byKeys(c: *const ui.Context, it: ui.Interaction) bool {
    return it.clicked and !c.input.released;
}

/// Gives the keyboard on `id`, a box that goes this frame (a callout's ✕
/// that closed it), to the stop for Tab before it: what is before it
/// keeps its id as the boxes after it move up, so the next Tab goes on to
/// what followed it. With no stop before it, nothing has the keyboard,
/// and Tab starts at the top, at what followed it.
pub fn stepBack(c: *ui.Context, id: u64) void {
    const ids = core.stops(c);
    const at = std.mem.indexOfScalar(u64, ids, id) orelse return;
    c.focusId(if (at > 0) ids[at - 1] else 0);
}

/// The box of no size that takes the keyboard (`takeIf`), and the
/// keyboard moved to it from `named`.
fn grab(c: *ui.Context, named: u64, wants: bool) ui.Interaction {
    const taker = ui.div(c).absolute().w(0).h(0);
    // The control takes Enter and Space itself, and draws its own ring, as
    // a text field does: nanoui is not to click it with them.
    var own = c.interact(taker.index, .{ .focusable = wants, .text = true });
    taker.end();
    // nanoui says a box is focused while the keyboard is on it, until the
    // frame ends, whether it still takes the keyboard or not.
    if (!wants) own.focused = false;
    if (wants and c.focusedId() == named) {
        core.moveFocus(c, own.id);
        own.focused = true;
    }
    return own;
}

test {
    _ = @import("focus_tests.zig");
    _ = @import("focus_keys_tests.zig");
}
