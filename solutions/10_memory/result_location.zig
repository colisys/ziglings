//! 10_memory/result_location.zig — 结果位置（result location）语义
//
// 学习目标：
// 1. `.{}`、`.init(...)`、`.default` 这类写法本身**没有类型**，它们的类型来自"结果位置"：
//    变量声明上的类型标注、函数返回类型、函数参数、结构体字段默认值、嵌套字面量。
// 2. 没有类型来源时 `const x = .{};` / `const x = .init(5);` 直接编译失败。
// 3. `.default` 要求该类型真的声明了 `pub const default: T = ...`。

const std = @import("std");

const Counter = struct {
    n: i32,

    pub fn init(n: i32) @This() {
        return .{ .n = n };
    }

    // `.default` 需要类型里真的存在这个声明
    pub const default: @This() = .{ .n = 0 };
};

// 返回值也是结果位置：`.{}` 由函数返回类型推断
fn makePair(a: i32, b: i32) struct { left: i32, right: i32 } {
    return .{ .left = a, .right = b };
}

// 函数参数同样是结果位置
fn valueOf(c: Counter) i32 {
    return c.n;
}

test "result location" {
    // 类型标注提供结果位置，`.init(5)` 才能被解析
    const c: Counter = .init(5);
    try std.testing.expectEqual(@as(i32, 5), c.n);

    const zero: Counter = .default;
    try std.testing.expectEqual(@as(i32, 0), zero.n);

    // 带类型标注的 .{} 最清晰
    const explicit: Counter = .{ .n = 9 };
    try std.testing.expectEqual(@as(i32, 9), explicit.n);

    // 参数位置可以省略类型名
    try std.testing.expectEqual(@as(i32, 7), valueOf(.{ .n = 7 }));

    // 嵌套的结果位置：外层 `.{}` 的类型带动内层的 `.{}`
    const nested: struct { inner: Counter } = .{ .inner = .{ .n = 3 } };
    try std.testing.expectEqual(@as(i32, 3), nested.inner.n);

    const pair = makePair(1, 2);
    try std.testing.expectEqual(@as(i32, 3), pair.left + pair.right);
}
