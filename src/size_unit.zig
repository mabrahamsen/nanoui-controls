//! Decimal units shared by format.size and a chart's scale in bytes.
const names = [_][]const u8{ "B", "KB", "MB", "GB", "TB", "PB", "EB" };

/// The unit a size is written in, and the power of ten it stands for.
pub const Unit = struct {
    name: []const u8,
    bytes: f64,
    exponent: i32,
};

/// The unit for a figure rounded to tenths. At 999.95 the next unit
/// says it as 1.
pub fn of(bytes: f64) Unit {
    var i: usize = 0;
    var factor: f64 = 1;
    while (@abs(bytes) / factor >= 999.95 and i + 1 < names.len) : (i += 1) factor *= 1000;
    return .{ .name = names[i], .bytes = factor, .exponent = @intCast(3 * i) };
}
