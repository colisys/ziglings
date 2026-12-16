const std = @import("std");
const pkg = @import("pkg");
const build_options = @import("build_options");

test "依赖模块 pkg 与 build_options" {
    const answer: i32 = build_options.answer;
    try std.testing.expectEqual(@as(i32, 42), pkg.double(answer));
    try std.testing.expectEqual(@as(i32, 42), pkg.double(21));
}
