//! 练习 strings_mem：用 std.mem / std.ascii 处理字符串
//
// 任务说明：
//  findIgnoreCase() 调用的是 `std.ascii.indexOfIgnoreCase`，
//  这个 API 在 0.17 已被移除，编译报
//      root source file struct 'ascii' has no member named 'indexOfIgnoreCase'
//  新名字是 `std.ascii.findIgnoreCase(haystack, needle)`：只有两个参数，
//  返回 `?usize`（忽略 ASCII 大小写查找）。配套的大小写无关比较是
//  `std.ascii.eqlIgnoreCase`。
//
// 要点：
//  - `std.mem.eql(u8, a, b)` 比较内容；`std.mem.startsWith` 判断前缀。
//  - `std.mem.indexOf(u8, s, needle)` 返回 `?usize`。
//  - `std.mem.count(u8, s, needle)` 统计非重叠出现次数。
//  - `std.mem.tokenizeScalar(u8, s, ',')` 生成切片迭代器（自动跳过空段），
//    用 `while (it.next()) |tok|` 遍历。
//
// 修好后运行：
//     zig test exercises/06_pointers/string_mem.zig

// 知识铺垫（开始练习前先读）
// 处理文本时经常要查找子串、比大小写、数出现次数、按分隔符切段。Zig 没有把方法挂在字符串上，而是把这些工具放进标准库 `std.mem` 和 `std.ascii`，用切片作为入参。了解每个函数做什么、返回值是“下标或空（`?usize`）”这种约定，能省下大量手写循环；同时这也是发现标准库 API 改名的途径。
//
// 基本示例：
//   const idx = std.mem.indexOf(u8, "hello world", "world"); // ?usize，值 6
//   const starts = std.mem.startsWith(u8, "hello", "he");    // true
//   const same = std.ascii.eqlIgnoreCase("AbC", "abc");      // true
//
// 要点：
//  - `std.mem.eql(u8, a, b)` 按内容比较，`std.mem.startsWith(u8, s, 前缀)` 判断前缀；`std.mem.indexOf(u8, s, needle)` 返回 `?usize`，找不到是 `null`。
//  - 忽略 ASCII 大小写：`std.ascii.eqlIgnoreCase(a, b)` 与 `std.ascii.findIgnoreCase(haystack, needle)`（只有两个参数，返回 `?usize`）。
//  - `std.mem.count(u8, s, needle)` 统计**非重叠**出现次数；`std.mem.tokenizeScalar(u8, s, ',')` 生成迭代器，用 `while (it.next()) |tok|` 逐段取，且会自动**跳过空段**（`"a,b,,c"` 只有 3 段，别按逗号个数猜）。
//  - 遇到报错 “has no member named ...” 说明这个 API 在该版本改名或改签名了，先查新名字与参数个数，不要沿用旧写法。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// ASCII 大小写无关查找（bug：indexOfIgnoreCase 已被移除）
fn findIgnoreCase(haystack: []const u8, needle: []const u8) ?usize {
    return std.ascii.indexOfIgnoreCase(haystack, needle);
}

test "findIgnoreCase 与 eqlIgnoreCase" {
    try std.testing.expectEqual(@as(?usize, 0), findIgnoreCase("Hello", "he"));
    try std.testing.expectEqual(@as(?usize, 6), findIgnoreCase("Hello World", "world"));
    try std.testing.expectEqual(@as(?usize, null), findIgnoreCase("hello", "zz"));
    try std.testing.expect(std.ascii.eqlIgnoreCase("AbC", "abc"));
    try std.testing.expect(!std.ascii.eqlIgnoreCase("abc", "abd"));
}

test "std.mem 常用函数" {
    try std.testing.expect(std.mem.eql(u8, "hello", "h\x65llo"));
    try std.testing.expect(!std.mem.eql(u8, "hello", "Hello"));
    try std.testing.expect(std.mem.startsWith(u8, "hello world", "hello"));
    try std.testing.expectEqual(@as(?usize, 6), std.mem.indexOf(u8, "hello world", "world"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, "banana", "an"));
}

test "tokenizeScalar 遍历" {
    var it = std.mem.tokenizeScalar(u8, "a,b,,c", ',');
    var count: usize = 0;
    while (it.next()) |tok| {
        // 空段会被跳过，所以 "a,b,,c" 只有 3 个 token
        try std.testing.expect(tok.len > 0);
        count += 1;
    }
    try std.testing.expectEqual(@as(usize, 3), count);
}
