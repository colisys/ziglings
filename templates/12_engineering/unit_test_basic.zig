//! # 单元测试基础（unit tests）
//!
//! 任务：
//! 1. 下面有两个函数实现有 bug，测试会失败。
//! 2. 修正 `add`（应为加法）以及 `greet` 的行为，让所有断言通过。
//! 3. 运行 `zig test exercises/12_engineering/unit_test_basic.zig`。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 单元测试把“这个函数应该表现成什么样”写成可执行的断言，以后改动代码时能立刻发现哪条约定被破坏了。Zig 把测试做成了语言自带的 `test` 块加标准库 `std.testing`，不需要额外框架，`zig test 文件` 就会编译并逐条运行。
//
// 基本示例：
//   fn add(a: i32, b: i32) i32 { return a + b; }
//   test "add" {
//       try std.testing.expectEqual(@as(i32, 3), add(1, 2));
//       try std.testing.expect(add(2, 2) == 4);
//   }
//
// 要点：
//  - `test "名字" { ... }` 是语言内建的，测试可以直接和被测函数写在同一个文件里；测试块隐式返回 `!void`，断言本身会返回错误，所以要在前面写 `try` 把它传播出去，否则既编译不过也算不出失败。
//  - 断言要按数据类型挑：`expect` 查布尔、`expectEqual` 比值、`expectEqualStrings` 比字符串、`expectEqualSlices` 比切片、`expectError` 断言会返回某个错误。
//  - 测试测的是名字、注释和期望所表达的意图，不是当前实现的巧合；先读清楚期望什么，再看实现对不上哪里。
//  - 返回 `![]const u8` 的函数表示“成功给一段字节、失败给错误”，空输入时用 `error.EmptyName` 这类具体错误值表达，字符串字面量是静态数据，可以直接返回。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

fn add(a: i32, b: i32) i32 {
    // BUG: 这里做成了减法，应该是加法。
    return a - b;
}

fn greet(name: []const u8) ![]const u8 {
    if (name.len == 0) return error.EmptyName;
    // BUG: 返回的问候语和测试期望的 "Hello, Zig!" 不一致。
    return "Hello!";
}

test "add 应当做加法" {
    try std.testing.expectEqual(@as(i32, 3), add(1, 2));
}

test "greet 返回问候语" {
    try std.testing.expectEqualStrings("Hello, Zig!", try greet("world"));
}

test "greet 对空名字报错" {
    try std.testing.expectError(error.EmptyName, greet(""));
}

test "expect 与 expectEqualSlices" {
    try std.testing.expect(add(2, 2) == 4);
    try std.testing.expectEqualSlices(i32, &.{ 1, 3, 5 }, &.{ add(0, 1), add(1, 2), add(2, 3) });
}
