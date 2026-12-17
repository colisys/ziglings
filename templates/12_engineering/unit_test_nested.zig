//! # 嵌套单元测试（nested tests）
//!
//! 任务：
//! 1. 容器（struct）内的 `test` 需要被顶层测试引用才会执行，这里用
//!    `std.testing.refAllDecls(Suite)` 来引用。
//! 2. 修复 `Suite.slowAdd`：它应当返回 `a + b`，而不是 `a + b + 1`。
//! 3. 运行 `zig test exercises/12_engineering/unit_test_nested.zig`。
//!    注意：`return error.SkipZigTest;` 的测试会被报告为 SKIP，整个命令仍退出 0。

// 知识铺垫（开始练习前先读）
// 真实项目会把相关的函数和它们的测试一起放进容器（比如 struct 或单独文件）里。Zig 的编译模型是“用到才分析”：没人引用的容器不会被展开，里面的 `test` 也不会自动进测试运行。所以嵌套测试需要有人显式引用那个容器。另外还有“这个测试现在不适用，跳过”的机制。
//
// 基本示例：
//   const Suite = struct {
//       test "inner" { try std.testing.expect(true); }
//   };
//   test {
//       std.testing.refAllDecls(Suite); // 引用容器，里面的 test 才会执行
//   }
//
// 要点：
//  - `test` 可以写在容器内部，但 Zig 只分析被引用到的声明；顶层没有被引用的容器，它的 `test` 根本不会被编译出来。
//  - `std.testing.refAllDecls(SomeType)` 会去引用该容器的全部声明，等于告诉编译器“把这些都拉进来分析”，是让嵌套测试被发现并执行的惯用写法。
//  - 返回 `error.SkipZigTest` 是跳过测试的约定：输出显示 SKIP，整条命令仍然退出 0；常用在“当前平台不适用”的场合，比如依赖特定 CPU 架构的测试。
//  - `@import("builtin")` 里的 `is_test` 在测试构建里为 `true`，同一份源码可以据此在测试和生产构建里走不同分支。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");
const builtin = @import("builtin");

const Suite = struct {
    fn slowAdd(a: i32, b: i32) i32 {
        // BUG: 多加了 1
        return a + b + 1;
    }

    test "嵌套的 add 测试" {
        try std.testing.expectEqual(@as(i32, 4), slowAdd(2, 2));
    }
};

test {
    // 顶层测试引用 Suite 的声明，让里面的 test 被发现并执行。
    std.testing.refAllDecls(Suite);
}

test "expectEqualSlices 比较切片" {
    const expected = [_]i32{ 1, 2, 3 };
    const actual = [_]i32{ 1, 2, 3 };
    try std.testing.expectEqualSlices(i32, &expected, &actual);
}

test "测试构建中 is_test 为 true" {
    try std.testing.expect(builtin.is_test);
}

test "演示跳过测试" {
    return error.SkipZigTest;
}
