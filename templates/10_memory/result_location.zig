//! 10_memory/result_location.zig — 结果位置（result location）语义
//
// 学习目标：
// 1. `.{}`、`.init(...)`、`.default` 这类写法本身**没有类型**，它们的类型来自"结果位置"：
//    变量声明上的类型标注、函数返回类型、函数参数、结构体字段默认值、嵌套字面量。
// 2. 没有类型来源时 `const x = .{};` / `const x = .init(5);` 直接编译失败
//    （`type '@EnumLiteral()' not a function` / `unable to infer struct`）。
// 3. `.default` 要求该类型真的声明了 `pub const default: T = ...`，
//    否则报 `struct ... has no member named 'default'`。
//
// 任务（两处）：
// (a) `const c = .init(5);` 缺少类型标注 -> 请写成 `const c: Counter = .init(5);`。
// (b) 用了 `.default`，但 `Counter` 没有 default 声明 -> 请在结构体里补上
//     `pub const default: @This() = .{ .n = 0 };`。

// 知识铺垫（开始练习前先读）
// 有些写法本身不告诉你它是什么类型：`.{ ... }` 是“一个结构体”，可名字都没写；`.init(5)` 是“调用一个构造方法”，调用谁不清楚；`.default` 更是全靠上下文。语言允许你省略类型名，是因为上下文提供了目标类型——这个上下文就是“结果位置”（result location）。理解了它，`.{}` 为什么常常不用写类型就不再神秘。
//
// 基本示例：
//   const Counter = struct {
//       n: i32,
//       pub fn init(n: i32) @This() { return .{ .n = n }; }
//       pub const default: @This() = .{ .n = 0 };
//   };
//   const c: Counter = .init(5); // 左侧类型提供结果位置
//   const z: Counter = .default;
//
// 要点：
//  - `.{ ... }`、`.default`、`.init(...)` 这些写法都**不带类型**，它们的类型来自结果位置：变量声明上的类型标注、函数返回类型、函数参数的类型、结构体字段的默认值，以及嵌套字面量外层的类型。
//  - 没有结果位置就等于没有类型信息来源：`const x = .{ ... };` 这种写法会编译失败——这不是语法错，而是“推不出类型”。补上变量的类型标注，类型来源就有了。
//  - `.default` 不是语言魔法，而是约定：该类型必须自己声明过一个名叫 `default` 的**公开**常量；类型里没有就报“没有这个成员”，要补的是类型本身而不是使用处。
//  - 函数参数位置也是结果位置：`valueOf(.{ .n = 7 })` 能推断出内部字面量的类型，正因为接收方的类型看得见。同理，函数返回类型和嵌套字面量也会把类型往下传。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Counter = struct {
    n: i32,

    pub fn init(n: i32) @This() {
        return .{ .n = n };
    }

    // TODO: (b) 这里需要声明 pub const default: @This() = .{ .n = 0 };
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
    // 错误 (a)：`c` 没有类型标注，`.init(5)` 的 "结果类型" 无从得知
    const c = .init(5);
    try std.testing.expectEqual(@as(i32, 5), c.n);

    // 错误 (b)：Counter 没有声明 `default`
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
