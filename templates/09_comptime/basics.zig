//! 09_comptime/basics.zig — comptime（编译期求值）基础
//
// 学习目标：
// 1. `comptime` 让表达式在**编译阶段**而不是运行时求值。
// 2. 顶层 `const` 的值如果来自函数调用，该函数会在编译期被完整求值。
// 3. 编译期断言 `comptime std.testing.expect(cond)` 若为假，编译就失败。
// 4. 编译期求值步骤太多时，可用 `@setEvalBranchQuota` 提高配额。
//
// 任务：
// 下面的 `fibonacci` 少了第二项递推（正确的递推是 fib(n-1) + fib(n-2)），
// 于是 `try comptime std.testing.expect(fibonacci(7) == 13);` 在编译期直接失败。
// 请修正 `fibonacci`，让编译期断言和运行期断言都通过。

// 知识铺垫（开始练习前先读）
// 写程序时你习惯了“程序一跑起来才算”，但有些判断其实不必等到那时候：类型多大、某个数算得对不对，编译时就能知道。Zig 把这种能力做成了语言的一部分，叫 `comptime`（编译期求值），于是“算错了”不表现为输出错，而表现为**编译直接失败**。这部分知识就是解释为什么这类错误来得这么早，以及同一个函数为什么既能编译期算又能运行时算。
//
// 基本示例：
//   fn fib(n: u32) u32 {
//       if (n < 2) return n;
//       return fib(n - 1) + fib(n - 2);
//   }
//   const fib7: u32 = fib(7);   // 编译期算好：13
//   const v = comptime fib(8);  // 强制编译期求值：21
//
// 要点：
//  - 编译期与运行期是两个阶段：`@sizeOf`、`@typeName`、类型本身这些东西只存在于编译阶段，最终机器码里没有“类型”这个运行时值。
//  - 只要函数内部没有依赖运行时才能知道的东西（外部输入、运行时变量的值），它就可以在编译期被完整求值，也可以运行时调用，两边结果一致。
//  - 顶层 `const` 的初始值如果是表达式或函数调用，那段计算在编译期就做完了，运行时只是读一个常量；所以它的值也是判断配方写没写对的线索。
//  - 编译期求值有步数配额上限（默认很小），递归或循环步骤多时会报 quota 相关错误，`@setEvalBranchQuota` 就是用来提高它的；这与逻辑正确性是两件不同的事。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// 这个函数既能在编译期调用，也能在运行期调用。
fn fibonacci(index: u32) u32 {
    if (index < 2) return index;
    // 错误：只加了一项，正确的递推还有 fibonacci(index - 2)
    return fibonacci(index - 1);
}

// 顶层常量：初始化的表达式在编译期求值。
const fib7: u32 = fibonacci(7);

test "comptime basics" {
    // 编译期断言：条件为假时 zig test 直接编译失败（不会走到运行时）。
    try comptime std.testing.expect(fibonacci(7) == 13);
    try comptime std.testing.expect(@sizeOf(u32) == 4);

    // 顶层常量在编译期就算好了，运行时只读一个常量。
    try std.testing.expectEqual(@as(u32, 13), fib7);

    // 同样的函数也能在运行时调用，结果一致。
    try std.testing.expectEqual(@as(u32, 55), fibonacci(10));

    // 用 comptime 强制某个表达式在编译期求值。
    const v = comptime fibonacci(8);
    try std.testing.expectEqual(@as(u32, 21), v);

    // 编译期循环/递归步骤很多时，提高求值配额（默认只有几百步）。
    @setEvalBranchQuota(10_000);
    try std.testing.expectEqual(@as(u32, 144), comptime fibonacci(12));
}
