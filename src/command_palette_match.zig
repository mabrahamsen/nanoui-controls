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
const letters_mod = @import("letters.zig");
const isMark = letters_mod.isMark;
const same = letters_mod.same;
const startsWith = letters_mod.startsWith;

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
    const empty: Listed = .{ .rows = &.{}, .more = if (typed) 0 else items.len, .typed = typed, .words = found.items };
    if (!typed) {
        const order = a.alloc(usize, @min(max, items.len)) catch return empty;
        grouped(a, items, order) catch return empty;
        return .{ .rows = order, .more = items.len - order.len, .typed = false, .words = found.items };
    }

    const order = a.alloc(usize, items.len) catch return empty;
    const scores = a.alloc(i32, items.len) catch return empty;
    var n: usize = 0;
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
    const shown = @min(n, max);
    return .{ .rows = order[0..shown], .more = n - shown, .typed = true, .words = found.items };
}

/// Fill just the listed rows, in first-seen group order. A group can
/// have members anywhere, but only the first `order.len` groups can fit.
fn grouped(a: std.mem.Allocator, items: []const Item, order: []usize) !void {
    if (order.len == 0) return;
    // When the first group fills the list there is no need to index
    // the other groups, or even to read the remaining items.
    var used: usize = 0;
    for (items, 0..) |item, i| {
        if (!std.mem.eql(u8, items[0].group, item.group)) continue;
        order[used] = i;
        used += 1;
        if (used == order.len) return;
    }
    const left = order.len - used;
    var groups: std.StringArrayHashMapUnmanaged(usize) = .empty;
    for (items) |item| {
        if (std.mem.eql(u8, items[0].group, item.group)) continue;
        if (groups.count() < left) {
            const g = try groups.getOrPutValue(a, item.group, 0);
            g.value_ptr.* += 1;
        } else if (groups.getPtr(item.group)) |count| {
            count.* += 1;
        }
    }
    // Each count becomes the next place in the group.
    var start = used;
    for (groups.values()) |*count| {
        const n = count.*;
        count.* = start;
        start += n;
    }
    for (items, 0..) |item, i| {
        const next = groups.getPtr(item.group) orelse continue;
        if (next.* >= order.len) continue;
        order[next.*] = i;
        next.* += 1;
        used += 1;
        if (used == order.len) return;
    }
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
}

test "each prefix of interleaved groups is in first-seen order, even when the last group only partly fits" {
    const items = [_]Item{
        .{ .title = "A" },
        .{ .title = "B", .group = "Files" },
        .{ .title = "C", .group = "Edit" },
        .{ .title = "D", .group = "View" },
        .{ .title = "E", .group = "Files", .disabled = true },
        .{ .title = "F" },
        .{ .title = "G", .group = "Edit" },
        .{ .title = "H", .group = "Files" },
    };
    var arena: std.heap.ArenaAllocator = .init(testing.allocator);
    defer arena.deinit();
    var order: [items.len]usize = undefined;
    const want = [_]usize{ 0, 5, 1, 4, 7, 2, 6, 3 };
    for (0..items.len + 1) |n| {
        @memset(&order, items.len);
        try grouped(arena.allocator(), &items, order[0..n]);
        try testing.expectEqualSlices(usize, want[0..n], order[0..n]);
    }
}
