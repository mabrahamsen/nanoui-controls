//! What the library's own source is held to, read from the files in
//! `src/`: a control reads nanoui's input (`c.input`), and changes it only
//! through `src/core.zig`.
const std = @import("std");

test "only core.zig writes to nanoui's input" {
    const gpa = std.testing.allocator;
    const io = std.testing.io;
    var src = try std.Io.Dir.cwd().openDir(io, "src", .{ .iterate = true });
    defer src.close(io);
    var files = src.iterate();
    var read: usize = 0;
    var writes: usize = 0;
    while (try files.next(io)) |file| {
        // Tests give a frame its input themselves.
        if (!std.mem.endsWith(u8, file.name, ".zig") or std.mem.endsWith(u8, file.name, "_tests.zig")) continue;
        if (std.mem.eql(u8, file.name, "core.zig")) continue;
        const source = try src.readFileAlloc(io, file.name, gpa, .limited(1 << 20));
        defer gpa.free(source);
        read += 1;
        var lines = std.mem.splitScalar(u8, source, '\n');
        var n: usize = 0;
        while (lines.next()) |line| {
            n += 1;
            if (!writesInput(line)) continue;
            writes += 1;
            std.debug.print("src/{s}:{d} writes to nanoui's input: take or set it through core.zig\n  {s}\n", .{ file.name, n, std.mem.trim(u8, line, " \r") });
        }
    }
    // The files were found, where the test runs.
    try std.testing.expect(read > 40);
    try std.testing.expectEqual(@as(usize, 0), writes);
}

/// Whether a line of source assigns to a context's `input` or a field of
/// it, or takes its address, by which it could be. A tester's own
/// (`t.ctx.input`) is let be, and no other.
fn writesInput(line: []const u8) bool {
    const code = line[0 .. std.mem.indexOf(u8, line, "//") orelse line.len];
    var from: usize = 0;
    while (std.mem.indexOfPos(u8, code, from, ".input")) |at| {
        from = at + ".input".len;
        var start = at;
        while (start > 0 and isPath(code[start - 1])) start -= 1;
        // `.input = ` in a literal names no context.
        if (start == at) continue;
        if (std.mem.eql(u8, code[start..at], "t.ctx")) continue;
        var end = from;
        while (end < code.len and isPath(code[end])) end += 1;
        // Another name that begins so (`.input_box`).
        if (end > from and code[from] != '.') continue;
        if (start > 0 and code[start - 1] == '&') return true;
        const rest = std.mem.trimStart(u8, code[end..], " ");
        if (rest.len == 0) continue;
        if (rest[0] == '=' and (rest.len == 1 or (rest[1] != '=' and rest[1] != '>'))) return true;
        if (rest.len > 1 and rest[1] == '=' and std.mem.indexOfScalar(u8, "+-*/|&^%", rest[0]) != null) return true;
    }
    return false;
}

fn isPath(ch: u8) bool {
    return std.ascii.isAlphanumeric(ch) or ch == '_' or ch == '.';
}

test "a write to the input is told from a read" {
    for ([_][]const u8{
        "        c.input.key = null;",
        "    if (c.input.key == .tab) c.input.key = null;",
        "    g.c.input.chars = \"\";",
        "    c.input.mouse.x += 4;",
        "    c.input = .{};",
        "    ctx.input.key = null;",
        "    s.ctx.input.chars = \"\";",
        "    const in = &c.input;",
    }) |line| try std.testing.expect(writesInput(line));
    for ([_][]const u8{
        "    if (c.input.key == .escape) return true;",
        "    const key = c.input.key orelse return;",
        "    for (c.input.ops, 0..) |op, i| {",
        "    // c.input.key = null",
        "    const box: Box = .{ .input = 3 };",
        "    const w = c.input_box.w; x = 1;",
        "    t.ctx.input.key = .down;",
        "    if (c.input.shift) to = 1;",
    }) |line| try std.testing.expect(!writesInput(line));
}
