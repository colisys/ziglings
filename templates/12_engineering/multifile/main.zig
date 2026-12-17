//! # 多文件导入（multifile import）
//!
//! `@import("helper.zig")` 会把另一个文件当成结构体命名空间导入。
//! 只有标了 `pub` 的声明才能被其他文件访问。
//!
//! 任务：
//! 1. `helper.zig` 中的 `secretAdd` 忘记写 `pub`，导致本文件调用它时编译失败。
//! 2. 打开 `helper.zig`，把该函数改成 `pub fn secretAdd(...)`。
//! 3. 运行 `zig test exercises/12_engineering/multifile/main.zig` 让所有测试通过。

// 知识铺垫（开始练习前先读）
// 项目不能全塞在一个文件里，于是需要跨文件使用代码。Zig 没有 `#include` 或单独的 package 语法：`@import("helper.zig")` 直接把另一个文件当成一个结构体命名空间，里面的东西用点号访问。为了不让别人随意依赖你的内部实现，Zig 默认“文件里的声明都是私有的”，必须用 `pub` 主动公开。
//
// 基本示例：
//   const helper = @import("helper.zig"); // 文件当命名空间
//   const x = helper.square(4);           // 只能访问 pub 声明
//   // helper.zig 里：pub fn square(n: i32) i32 { return n * n; }
//
// 要点：
//  - `@import("helper.zig")` 返回一个命名空间，用法像 struct：`helper.square(...)`、`helper.PI`。
//  - 只有标了 `pub` 的声明才能被其他文件访问；没标 `pub` 的函数从外部看等于不存在，编译错误通常指向调用处或导入方的解析。
//  - `const helper = @import(...)` 只是本文件里的一个名字绑定，它不改变被导入文件里任何声明的可见性。
//  - 因此修复点在定义处（给声明加上对外可见的修饰），调用处和写法都不用动；`@import` 的路径是相对源文件的字符串。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");
const helper = @import("helper.zig");

test "导入 helper.zig 的 pub 函数" {
    try std.testing.expectEqual(@as(i32, 9), helper.square(3));
}

test "访问 helper.zig 的 pub 常量" {
    try std.testing.expect(helper.PI == 3.14);
}

test "调用 helper.zig 的加法函数" {
    // BUG（需要到 helper.zig 修复）：secretAdd 还没有被标记为 pub。
    try std.testing.expectEqual(@as(i32, 5), helper.secretAdd(2, 3));
}
