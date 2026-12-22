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

/// Whether `text` begins with `prefix` with its marks as they are, case
/// aside in ASCII and Latin-1. In other letters another case isn't as
/// typed, so `beginning` takes it only when no label has the same.
fn asTyped(text: []const u8, prefix: []const u8) bool {
    var ti = std.unicode.Utf8View.initUnchecked(text).iterator();
    var pi = std.unicode.Utf8View.initUnchecked(prefix).iterator();
    while (pi.nextCodepoint()) |want| {
        const got = ti.nextCodepoint() orelse return false;
        if (small(got) != small(want)) return false;
    }
    return true;
}

/// `cp` small, its marks kept, in ASCII and Latin-1 (Å as å, Ø as ø).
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
