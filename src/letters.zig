//! Letters compared as people type them: case set aside in Latin, Greek
//! and Cyrillic, and a Latin letter's marks too, whether a mark is
//! written in one character with its letter (é) or after it (e and
//! U+0301). For the command palette's query and the names typed in the
//! sidebar. Not a control of its own.
const std = @import("std");

/// Whether `text` begins with `prefix`, letter by letter, case and marks
/// aside. Both are UTF-8.
pub fn startsWith(text: []const u8, prefix: []const u8) bool {
    var ti = std.unicode.Utf8View.initUnchecked(text).iterator();
    var pi = std.unicode.Utf8View.initUnchecked(prefix).iterator();
    while (nextLetter(&pi)) |want| {
        const got = nextLetter(&ti) orelse return false;
        if (!same(got, want)) return false;
    }
    return true;
}

/// The next character of `it` that isn't a mark on the one before.
fn nextLetter(it: *std.unicode.Utf8Iterator) ?u21 {
    while (it.nextCodepoint()) |cp| if (!isMark(cp)) return cp;
    return null;
}

/// Whether `cp` is a mark written after its letter, which it combines
/// with (U+0301, an acute): set aside, as a letter's marks are.
pub fn isMark(cp: u21) bool {
    return switch (cp) {
        0x300...0x36F, 0x1AB0...0x1AFF, 0x1DC0...0x1DFF, 0x20D0...0x20FF, 0xFE20...0xFE2F => true,
        else => false,
    };
}

/// The byte after the marks that start at `i` in `s`, which is UTF-8:
/// `i` itself where none do.
pub fn pastMarks(s: []const u8, i: usize) usize {
    var at = i;
    while (at < s.len) {
        const n = std.unicode.utf8ByteSequenceLength(s[at]) catch return at;
        if (at + n > s.len) return at;
        const cp = std.unicode.utf8Decode(s[at .. at + n]) catch return at;
        if (!isMark(cp)) return at;
        at += n;
    }
    return at;
}

/// Whether `a` and `b` are the same letter, case and marks aside.
pub fn same(a: u21, b: u21) bool {
    return a == b or fold(a) == fold(b);
}

/// `cp` small, and a Latin letter with a mark as the plain letter (é as
/// e, ø as o, ł as l, š as s); Greek and Cyrillic small too, a Greek
/// vowel's accent set aside, and a final sigma as a sigma.
fn fold(cp: u21) u21 {
    if (cp < 128) return std.ascii.toLower(@intCast(cp));
    return switch (cp) {
        0xC0...0xC6, 0xE0...0xE6 => 'a',
        0xC7, 0xE7 => 'c',
        0xC8...0xCB, 0xE8...0xEB => 'e',
        0xCC...0xCF, 0xEC...0xEF => 'i',
        0xD0, 0xF0 => 'd',
        0xD1, 0xF1 => 'n',
        0xD2...0xD6, 0xD8, 0xF2...0xF6, 0xF8 => 'o',
        0xD9...0xDC, 0xF9...0xFC => 'u',
        0xDD, 0xFD, 0xFF => 'y',
        0xDE => 0xFE,
        0xDF => 's',
        0x100...0x17F => latin_extended_a[cp - 0x100],
        0x391...0x3A1, 0x3A3...0x3A9 => cp + 0x20,
        0x3C2 => 0x3C3,
        0x386, 0x3AC => 0x3B1,
        0x388, 0x3AD => 0x3B5,
        0x389, 0x3AE => 0x3B7,
        0x38A, 0x3AA, 0x3AF, 0x3CA, 0x390 => 0x3B9,
        0x38C, 0x3CC => 0x3BF,
        0x38E, 0x3AB, 0x3CD, 0x3CB, 0x3B0 => 0x3C5,
        0x38F, 0x3CE => 0x3C9,
        0x400...0x40F => cp + 0x50,
        0x410...0x42F => cp + 0x20,
        // The pairs after them, the capital first; from Ӂ to ӎ the small
        // one first.
        0x460...0x481, 0x48A...0x4BF, 0x4D0...0x4FF => cp | 1,
        0x4C1...0x4CE => if (cp & 1 == 1) cp + 1 else cp,
        else => cp,
    };
}

/// U+0100 to U+017F, each as its plain small letter: Ā to ą as a, …, ſ
/// as s; Ĳ as i and Œ as o.
const latin_extended_a: *const [0x80]u8 = "aaaaaa" ++ "cccccccc" ++ "dddd" ++ "eeeeeeeeee" ++ "gggggggg" ++ "hhhh" ++
    "iiiiiiiiii" ++ "ii" ++ "jj" ++ "kkk" ++ "llllllllll" ++ "nnnnnnnnn" ++ "oooooo" ++ "oo" ++ "rrrrrr" ++
    "ssssssss" ++ "tttttt" ++ "uuuuuuuuuuuu" ++ "ww" ++ "yyy" ++ "zzzzzz" ++ "s";

/// Where the first of `labels` from `from` is, round to it again, that
/// begins with `prefix`: one whose marks are as typed before one with
/// others, so "å" goes to "Ålesund" and not "Archive", and "a" to
/// "Ålesund" when nothing begins with a plain a. A label or a prefix that
/// isn't UTF-8 is compared byte by byte, ASCII case aside.
pub fn beginning(labels: anytype, from: usize, prefix: []const u8) ?usize {
    var other: ?usize = null;
    for (0..labels.len) |n| {
        const i = (from + n) % labels.len;
        const label: []const u8 = labels[i].label;
        if (!std.unicode.utf8ValidateSlice(label) or !std.unicode.utf8ValidateSlice(prefix)) {
            if (std.ascii.startsWithIgnoreCase(label, prefix)) return i;
            continue;
        }
        if (!startsWith(label, prefix)) continue;
        if (asTyped(label, prefix)) return i;
        if (other == null) other = i;
    }
    return other;
}

/// Whether `text` begins with `prefix`, each letter with the same marks,
/// in one character with it or after it, case aside in ASCII, Latin-1 and
/// the letters `markOf` knows. In others another case isn't as typed, so
/// `beginning` takes it only when no label has the same.
fn asTyped(text: []const u8, prefix: []const u8) bool {
    var ti = std.unicode.Utf8View.initUnchecked(text).iterator();
    var pi = std.unicode.Utf8View.initUnchecked(prefix).iterator();
    while (Marked.next(&pi)) |want| {
        const got = Marked.next(&ti) orelse return false;
        if (!std.meta.eql(got, want)) return false;
    }
    return true;
}

/// A letter, small, and the marks on it, in order: as many as a letter
/// has in the languages people type, and those past them set aside.
const Marked = struct {
    letter: u21,
    marks: [3]u21 = @splat(0),

    fn next(it: *std.unicode.Utf8Iterator) ?Marked {
        const cp = it.nextCodepoint() orelse return null;
        const mark = markOf(cp);
        var m: Marked = .{ .letter = if (mark != 0) fold(cp) else small(cp) };
        m.marks[0] = mark;
        var n: usize = @intFromBool(mark != 0);
        while (true) {
            const at = it.i;
            const after = it.nextCodepoint() orelse return m;
            if (!isMark(after)) {
                it.i = at;
                return m;
            }
            if (n < m.marks.len) m.marks[n] = after;
            n += 1;
        }
    }
};

/// The mark on `cp`, as it is written after a letter, for a Latin letter
/// or a Greek vowel in one character with one (é: U+0301); else 0, as for
/// ø and ł, which are letters of their own.
fn markOf(cp: u21) u21 {
    return switch (cp) {
        0xC0, 0xC8, 0xCC, 0xD2, 0xD9, 0xE0, 0xE8, 0xEC, 0xF2, 0xF9 => 0x300,
        0xC1, 0xC9, 0xCD, 0xD3, 0xDA, 0xDD, 0xE1, 0xE9, 0xED, 0xF3, 0xFA, 0xFD, 0x106, 0x107, 0x139, 0x13A, 0x143, 0x144, 0x154, 0x155, 0x15A, 0x15B, 0x179, 0x17A, 0x386, 0x388, 0x389, 0x38A, 0x38C, 0x38E, 0x38F, 0x3AC, 0x3AD, 0x3AE, 0x3AF, 0x3CC, 0x3CD, 0x3CE => 0x301,
        0xC2, 0xCA, 0xCE, 0xD4, 0xDB, 0xE2, 0xEA, 0xEE, 0xF4, 0xFB, 0x108, 0x109, 0x11C, 0x11D, 0x124, 0x125, 0x134, 0x135, 0x15C, 0x15D, 0x174, 0x175, 0x176, 0x177 => 0x302,
        0xC3, 0xD1, 0xD5, 0xE3, 0xF1, 0xF5, 0x128, 0x129, 0x168, 0x169 => 0x303,
        0x100, 0x101, 0x112, 0x113, 0x12A, 0x12B, 0x14C, 0x14D, 0x16A, 0x16B => 0x304,
        0x102, 0x103, 0x114, 0x115, 0x11E, 0x11F, 0x12C, 0x12D, 0x14E, 0x14F, 0x16C, 0x16D => 0x306,
        0x10A, 0x10B, 0x116, 0x117, 0x120, 0x121, 0x130, 0x17B, 0x17C => 0x307,
        0xC4, 0xCB, 0xCF, 0xD6, 0xDC, 0xE4, 0xEB, 0xEF, 0xF6, 0xFC, 0xFF, 0x178, 0x3AA, 0x3AB, 0x3CA, 0x3CB => 0x308,
        0xC5, 0xE5, 0x16E, 0x16F => 0x30A,
        0x150, 0x151, 0x170, 0x171 => 0x30B,
        0x10C, 0x10D, 0x10E, 0x10F, 0x11A, 0x11B, 0x13D, 0x13E, 0x147, 0x148, 0x158, 0x159, 0x160, 0x161, 0x164, 0x165, 0x17D, 0x17E => 0x30C,
        0xC7, 0xE7, 0x122, 0x123, 0x136, 0x137, 0x13B, 0x13C, 0x145, 0x146, 0x156, 0x157, 0x15E, 0x15F, 0x162, 0x163 => 0x327,
        0x104, 0x105, 0x118, 0x119, 0x12E, 0x12F, 0x172, 0x173 => 0x328,
        else => 0,
    };
}

/// `cp` small in ASCII and Latin-1 (Ø as ø).
fn small(cp: u21) u21 {
    return switch (cp) {
        'A'...'Z', 0xC0...0xD6, 0xD8...0xDE => cp + 0x20,
        else => cp,
    };
}

/// Whether `text` is one letter, with its marks.
pub fn isOne(text: []const u8) bool {
    if (!std.unicode.utf8ValidateSlice(text) or text.len == 0) return false;
    return pastMarks(text, std.unicode.utf8ByteSequenceLength(text[0]) catch return false) == text.len;
}

/// The letter `text` is, typed again and again ("aaa", "Åå"), with its
/// marks; null when it is one letter, or more than one of them.
pub fn repeated(text: []const u8) ?[]const u8 {
    if (!std.unicode.utf8ValidateSlice(text) or text.len == 0) return null;
    const first = pastMarks(text, std.unicode.utf8ByteSequenceLength(text[0]) catch return null);
    if (first == text.len) return null;
    var i = first;
    while (i < text.len) {
        const end = pastMarks(text, i + (std.unicode.utf8ByteSequenceLength(text[i]) catch return null));
        if (!asTyped(text[i..end], text[0..first]) or !asTyped(text[0..first], text[i..end])) return null;
        i = end;
    }
    return text[0..first];
}

const testing = std.testing;

const Label = struct { label: []const u8 };

test "a text begins with a prefix, case and marks aside, a mark in one character or after its letter" {
    try testing.expect(startsWith("Ålesund", "å") and startsWith("Ålesund", "ale"));
    try testing.expect(startsWith("A\u{030A}lesund", "å") and startsWith("Ålesund", "a\u{030A}l"));
    try testing.expect(startsWith("ΑΘΗΝΑ", "αθή") and startsWith("Москва", "МОС"));
    try testing.expect(!startsWith("Oslo", "å") and !startsWith("Å", "ål"));
}

test "the bytes of the marks after a letter are passed" {
    const decomposed = "E\u{0301}clair";
    try testing.expectEqual(@as(usize, 3), pastMarks(decomposed, 1));
    try testing.expectEqual(@as(usize, 3), pastMarks(decomposed, 3));
}

test "the first label that begins with what is typed: its marks as typed first, then marks aside" {
    const places = [_]Label{ .{ .label = "Archive" }, .{ .label = "Ålesund" }, .{ .label = "Oslo" }, .{ .label = "Ås" }, .{ .label = "Østfold" } };
    try testing.expectEqual(@as(?usize, 1), beginning(&places, 0, "å"));
    try testing.expectEqual(@as(?usize, 3), beginning(&places, 2, "Å"));
    try testing.expectEqual(@as(?usize, 1), beginning(&places, 4, "Å"));
    try testing.expectEqual(@as(?usize, 0), beginning(&places, 1, "a"));
    try testing.expectEqual(@as(?usize, 1), beginning(&places, 0, "al"));
    try testing.expectEqual(@as(?usize, 4), beginning(&places, 0, "øst"));
    try testing.expectEqual(@as(?usize, null), beginning(&places, 0, "b"));
    // Not UTF-8: as bytes.
    try testing.expectEqual(@as(?usize, 0), beginning(&[_]Label{.{ .label = "Log\xff" }}, 0, "lo"));
    try testing.expectEqual(@as(?usize, null), beginning(&[_]Label{}, 0, "a"));
}

test "a letter typed again is one letter, of any length" {
    try testing.expectEqualStrings("a", repeated("aaa").?);
    try testing.expectEqualStrings("Å", repeated("Åå").?);
    try testing.expectEqualStrings("A\u{030A}", repeated("A\u{030A}a\u{030A}").?);
    try testing.expect(repeated("Å") == null and repeated("a") == null and repeated("") == null);
    try testing.expect(repeated("aå") == null and repeated("åa") == null and repeated("oslo") == null);
}

test "a letter's marks are as typed however they are written, on the label or in what is typed" {
    const places = [_]Label{ .{ .label = "Archive" }, .{ .label = "Ålesund" } };
    try testing.expectEqual(@as(?usize, 1), beginning(&places, 0, "a\u{030A}"));
    try testing.expectEqual(@as(?usize, 1), beginning(&places, 0, "A\u{030A}l"));
    const apart = [_]Label{ .{ .label = "A\u{030A}lesund" }, .{ .label = "Archive" }, .{ .label = "A\u{030A}s" } };
    try testing.expectEqual(@as(?usize, 1), beginning(&apart, 0, "a"));
    try testing.expectEqual(@as(?usize, 0), beginning(&apart, 0, "å"));
    try testing.expectEqual(@as(?usize, 2), beginning(&apart, 1, "å"));
    // Only one with the letter's marks aside: it is found still.
    try testing.expectEqual(@as(?usize, 0), beginning(&apart, 0, "al"));
    // Another mark isn't as typed, and Latin past Latin-1 is, in either case.
    const more = [_]Label{ .{ .label = "Éa" }, .{ .label = "Èa" }, .{ .label = "Sa" }, .{ .label = "Ša" } };
    try testing.expectEqual(@as(?usize, 1), beginning(&more, 0, "e\u{0300}"));
    try testing.expectEqual(@as(?usize, 3), beginning(&more, 0, "s\u{030C}"));
    try testing.expectEqual(@as(?usize, 3), beginning(&more, 0, "š"));
    try testing.expectEqualStrings("Å", repeated("Åa\u{030A}").?);
}
