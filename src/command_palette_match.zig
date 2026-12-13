//! What the command palette lists as a query is typed: the items each
//! word finds, a word's letters in order in an item's title, not
//! necessarily together ("lgn" finds "login"), or the word whole in its
//! keywords, group or detail, the likeliest first. Case is set aside, in
//! Latin, Greek and Cyrillic, and a Latin letter's marks too, so
//! "kjokken" finds "Kjøkken", whether a mark is written in one character
//! with its letter (é) or after it (e and U+0301). Private to the
//! palette.
const std = @import("std");
const nanoui = @import("nanoui");
const ui = nanoui.ui;
const Item = @import("command_palette.zig").Item;

/// The longest word matched loosely, in characters: a longer one (a path
/// pasted) matches only where the title holds it whole, and lights no
/// letters.
pub const max_word = 64;
/// How far into a title a word is looked for, in characters.
pub const max_text = 256;

/// A word found loosely in a text: how well it matches, and how many
/// byte offsets of its letters were written (0 for a word held whole).
pub const Found = struct {
    score: i32,
    len: usize,
};

/// What the list shows: the rows, as indices in the items, in order; how
/// many more match than are listed; and the words typed, if any.
pub const Listed = struct {
    rows: []const usize,
    more: usize,
    typed: bool,
    words: []const []const u8,
};

/// The items `query` finds, the likeliest first, or with nothing typed
/// every item in the caller's order, each group's together where its
/// first item is; at most `max`.
pub fn list(c: *ui.Context, items: []const Item, query: []const u8, max: usize) Listed {
    const a = c.alloc();
    var found: std.ArrayList([]const u8) = .empty;
    var it = std.mem.tokenizeAny(u8, query, " \t");
    while (it.next()) |word| found.append(a, word) catch break;
    const typed = found.items.len > 0;
    const order = a.alloc(usize, items.len) catch return .{ .rows = &.{}, .more = 0, .typed = typed, .words = found.items };
    var n: usize = 0;
    if (!typed) {
        for (items, 0..) |item, i| {
            const seen = for (items[0..i]) |before| {
                if (std.mem.eql(u8, before.group, item.group)) break true;
            } else false;
            if (seen) continue;
            for (items[i..], i..) |other, j| if (std.mem.eql(u8, other.group, item.group)) {
                order[n] = j;
                n += 1;
            };
        }
    } else {
        const scores = a.alloc(i32, items.len) catch return .{ .rows = &.{}, .more = 0, .typed = typed, .words = found.items };
        for (items, 0..) |item, i| if (scoreOf(item, found.items)) |s| {
            scores[i] = s;
            order[n] = i;
            n += 1;
        };
        // The best first; alike, in the caller's order.
        std.sort.block(usize, order[0..n], scores, struct {
            fn better(s: []i32, x: usize, y: usize) bool {
                return s[x] > s[y];
            }
        }.better);
    }
    const shown = @min(n, max);
    return .{ .rows = order[0..shown], .more = n - shown, .typed = typed, .words = found.items };
}

/// How well `words` find `item`, or null where one doesn't: each loosely
/// in its title, else held in its keywords, its group or its detail,
/// ranked in that order.
fn scoreOf(item: Item, words_typed: []const []const u8) ?i32 {
    var total: i32 = 0;
    for (words_typed) |word| total += if (loose(word, item.title, null)) |f|
        1000 + f.score
    else if (holds(item.keywords, word)) |s|
        600 + s
    else if (holds(item.group, word)) |s|
        400 + s
    else if (holds(item.detail, word)) |s|
        200 + s
    else
        return null;
    return total;
}

/// Where `word` matches loosely in `text`, or null: its score, and in
/// `at`, if given, the byte offset in `text` of each of its letters. A
/// word of more than `max_word` characters matches where `text` holds it
/// whole. An empty word matches anything, scoring 0.
pub fn loose(word: []const u8, text: []const u8, at: ?*[max_word]u16) ?Found {
    var w: [max_word]Letter = undefined;
    const wn = letters(word, &w, false) orelse {
        const s = holds(text, word) orelse return null;
        return .{ .score = s + @as(i32, @intCast(@min(word.len, 200))), .len = 0 };
    };
    if (wn == 0) return .{ .score = 0, .len = 0 };
    var t: [max_text]Letter = undefined;
    const tn = letters(text, &t, true) orelse return null;
    if (wn > tn) return null;
    const ww = w[0..wn];
    const tt = t[0..tn];
    // The last place each letter can take and leave room for the rest.
    var last: [max_word]usize = undefined;
    if (!lastPlaces(ww, tt, &last)) return null;
    var best: ?i32 = null;
    var best_at: [max_word]usize = undefined;
    var places: [max_word]usize = undefined;
    // From each place the first letter can start, the rest placed after
    // it as well as they go; the best of them.
    var start: usize = 0;
    while (start <= last[0]) : (start += 1) {
        if (!same(tt[start].cp, ww[0].cp)) continue;
        places[0] = start;
        for (1..wn) |i| places[i] = place(ww[i].cp, tt, places[i - 1] + 1, last[i]);
        const s = score(tt, places[0..wn]);
        if (best == null or s > best.?) {
            best = s;
            @memcpy(best_at[0..wn], places[0..wn]);
        }
    }
    if (at) |out| for (best_at[0..wn], 0..) |p, i| {
        out[i] = tt[p].at;
    };
    return .{ .score = best orelse return null, .len = wn };
}

/// Whether `text` holds `word` whole, case and marks aside: 10 where it
/// starts a word of `text`, 0 elsewhere, null where it isn't there or
/// either isn't UTF-8.
pub fn holds(text: []const u8, word: []const u8) ?i32 {
    if (!std.unicode.utf8ValidateSlice(text) or !std.unicode.utf8ValidateSlice(word)) return null;
    if (word.len == 0) return 0;
    var found: ?i32 = null;
    var prev: u21 = ' ';
    var i: usize = 0;
    while (i < text.len) {
        const n = std.unicode.utf8ByteSequenceLength(text[i]) catch return found;
        const cp = std.unicode.utf8Decode(text[i .. i + n]) catch return found;
        if (isMark(cp)) {
            i += n;
            continue;
        }
        if (startsWith(text[i..], word)) {
            if (startsWord(prev, cp)) return 10;
            found = 0;
        }
        prev = cp;
        i += n;
    }
    return found;
}

/// Whether `text` begins with `prefix`, letter by letter, case and marks
/// aside. Both are UTF-8.
fn startsWith(text: []const u8, prefix: []const u8) bool {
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
fn isMark(cp: u21) bool {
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

/// A letter of a text, and the byte it starts at.
const Letter = struct { cp: u21, at: u16 };

/// The letters of `s` into `out`, its marks set aside, and how many;
/// null where `s` isn't UTF-8, or holds more than `out` and isn't to be
/// `cut` short there.
fn letters(s: []const u8, out: []Letter, cut: bool) ?usize {
    var n: usize = 0;
    var i: usize = 0;
    while (i < s.len) {
        if (n == out.len or i > std.math.maxInt(u16)) return if (cut) n else null;
        const len = std.unicode.utf8ByteSequenceLength(s[i]) catch return null;
        if (i + len > s.len) return null;
        const cp = std.unicode.utf8Decode(s[i .. i + len]) catch return null;
        i += len;
        if (isMark(cp)) continue;
        out[n] = .{ .cp = cp, .at = @intCast(i - len) };
        n += 1;
    }
    return n;
}

/// In `last`, the last place in `t` each letter of `w` can take with the
/// rest of `w` still in order after it, found in one pass from the end.
/// False where `w` isn't in `t` in order at all.
fn lastPlaces(w: []const Letter, t: []const Letter, last: []usize) bool {
    var i = t.len;
    var k = w.len;
    while (k > 0) {
        k -= 1;
        while (true) {
            if (i == 0) return false;
            i -= 1;
            if (same(t[i].cp, w[k].cp)) break;
        }
        last[k] = i;
    }
    return true;
}

/// Where `want` goes from place `from` on, at most at `last`: at `from`
/// itself, running on from the letter before; else where it starts a
/// word; else where it first comes. `lastPlaces` made sure it comes.
fn place(want: u21, t: []const Letter, from: usize, last: usize) usize {
    if (same(t[from].cp, want)) return from;
    var first: ?usize = null;
    for (from..last + 1) |i| {
        if (!same(t[i].cp, want)) continue;
        if (startsWord(t[i - 1].cp, t[i].cp)) return i;
        if (first == null) first = i;
    }
    return first orelse last;
}

/// Whether `cp`, after `prev`, starts a word: after a space or a mark
/// that isn't a letter or a digit, or a capital after a small letter
/// ("itemRow").
fn startsWord(prev: u21, cp: u21) bool {
    if (prev < 128 and !std.ascii.isAlphanumeric(@intCast(prev))) return true;
    return prev < 128 and cp < 128 and std.ascii.isLower(@intCast(prev)) and std.ascii.isUpper(@intCast(cp));
}

/// How well letters at `at` in `t` match: each letter counts, more where
/// it runs on from the one before or starts a word, most at the text's
/// start, and more again where the match ends a word; less the later it
/// starts and the wider it spreads.
fn score(t: []const Letter, at: []const usize) i32 {
    var s: i32 = 0;
    for (at, 0..) |p, i| {
        s += 1;
        if (i > 0 and p == at[i - 1] + 1) s += 8;
        if (p == 0) s += 10 else if (startsWord(t[p - 1].cp, t[p].cp)) s += 6;
    }
    const end = at[at.len - 1];
    if (end + 1 == t.len or (t[end + 1].cp < 128 and !std.ascii.isAlphanumeric(@intCast(t[end + 1].cp)))) s += 6;
    s -= @intCast(@min(at[0], 32) / 4);
    s -= @intCast(@min(end - at[0] + 1 - at.len, 20));
    return s;
}

fn same(a: u21, b: u21) bool {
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

const testing = std.testing;

/// The byte offsets of `word`'s letters where it matches `text`.
fn placesOf(word: []const u8, text: []const u8) ![]const u16 {
    const S = struct {
        var at: [max_word]u16 = undefined;
    };
    const f = loose(word, text, &S.at) orelse return error.NoMatch;
    return S.at[0..f.len];
}

test "a word's letters in order match, case aside; out of order or more of them don't" {
    try testing.expect(loose("lgn", "login", null) != null);
    try testing.expect(loose("LOG", "Open the log", null) != null);
    try testing.expect(loose("nlg", "login", null) == null);
    try testing.expect(loose("logins", "login", null) == null);
    try testing.expectEqual(@as(i32, 0), loose("", "anything", null).?.score);
}

test "the letters go where they run together and start words" {
    // "log" in "log", not the l of "failed" with the o and g after it.
    try testing.expectEqualSlices(u16, &.{ 22, 23, 24 }, try placesOf("log", "Open the failed run's log"));
    try testing.expectEqualSlices(u16, &.{ 0, 7, 11 }, try placesOf("uac", "Update all clones"));
    try testing.expectEqualSlices(u16, &.{ 0, 4 }, try placesOf("ir", "itemRow"));
}

test "a better match scores higher: together over apart, early over late" {
    const whole = loose("sync", "Sync now", null).?.score;
    const inside = loose("sync", "Async jobs", null).?.score;
    const spread = loose("sync", "Show your new clones", null).?.score;
    try testing.expect(whole > inside);
    try testing.expect(inside > spread);
    try testing.expect(loose("cl", "Clones", null).?.score > loose("cl", "Update all clones", null).?.score);
}

test "letters of more than one byte: offsets in bytes, marks and case aside" {
    try testing.expectEqualSlices(u16, &.{ 0, 8 }, try placesOf("Çb", "Ça va, bien"));
    try testing.expectEqualSlices(u16, &.{ 0, 1, 2 }, try placesOf("kjo", "Kjøkken"));
    try testing.expect(loose("kjokken", "Kjøkken", null) != null);
    try testing.expect(loose("é", "cafe", null) != null);
    try testing.expect(loose("ü", "cafe", null) == null);
    try testing.expect(loose("lodz", "Łódź", null) != null);
    try testing.expect(loose("dvorak", "Dvořák", null) != null);
    try testing.expect(loose("москва", "МОСКВА", null) != null);
    try testing.expect(loose("αθηνα", "Αθήνα", null) != null);
    try testing.expect(loose("οδος", "ΟΔΟΣ", null) != null);
    try testing.expect(loose("x", "\xff", null) == null);
}

test "a word too long to match loosely matches where the title holds it whole" {
    const path = "/Users/someone/Library/Application Support/Example/Backups/2026-12-01/config.json";
    try testing.expect(path.len > max_word);
    try testing.expectEqual(@as(usize, 0), loose(path, "in " ++ path, null).?.len);
    try testing.expect(loose(path, path[0..40] ++ "x" ++ path[40..], null) == null);
}

test "a text holds a word whole, more where it starts one of its words" {
    try testing.expectEqual(@as(?i32, 10), holds("sign in, log on", "LOG"));
    try testing.expectEqual(@as(?i32, 0), holds("catalog", "log"));
    try testing.expectEqual(@as(?i32, 10), holds("Kjøkken", "kjokk"));
    try testing.expectEqual(@as(?i32, null), holds("login", "lgn"));
    try testing.expectEqual(@as(?i32, null), holds("\xff", "a"));
}

test "a mark written after its letter is set aside, in the word and in the text, either way round" {
    const decomposed = "E\u{0301}clair";
    try testing.expect(loose("E\u{0301}cl", "Éclair", null) != null);
    try testing.expect(loose("écl", decomposed, null) != null);
    try testing.expect(loose("ecl", decomposed, null) != null);
    try testing.expect(loose("e\u{0301}cl", decomposed, null) != null);
    // The letters' offsets pass over the mark.
    try testing.expectEqualSlices(u16, &.{ 0, 3, 4 }, try placesOf("ecl", decomposed));
    try testing.expectEqual(@as(?i32, 10), holds("Cre\u{0300}me bru\u{0302}le\u{0301}e", "brulee"));
    try testing.expectEqual(@as(?i32, 10), holds("Crème brûlée", "bru\u{0302}le\u{0301}e"));
    try testing.expectEqual(@as(?i32, 10), holds("Cre\u{0300}me bru\u{0302}le\u{0301}e", "brûlée"));
    try testing.expectEqual(@as(usize, 3), pastMarks(decomposed, 1));
    try testing.expectEqual(@as(usize, 3), pastMarks(decomposed, 3));
}
