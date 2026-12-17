//! # 内联汇编（assembly）
//!
//! 0.17 的内联汇编写法：
//!   return asm (
//!       \\ movq %[a], %[ret]
//!       \\ addq %[b], %[ret]
//!       : [ret] "=r" (-> u64),
//!       : [a] "r" (a), [b] "r" (b),
//!   );
//! 输出类型写作 `(-> T)`，`asm volatile` 表示有副作用、不能被优化掉。
//!
//! 任务：
//! 1. 模板的 `addAsm` 使用了 `subq`（减法），测试期望加法结果。
//! 2. 把助记符改为 `addq`。
//! 3. 运行 `zig test exercises/13_advanced/assembly.zig`。

// 知识铺垫（开始练习前先读）
// 绝大多数计算用 Zig 写就够了，但有些场合需要指定某条 CPU 指令（性能敏感的瓶颈、只有特定指令才提供的功能、极底层的系统代码）。内联汇编让你把一小段汇编直接嵌进 Zig 表达式里，并用“约束”告诉编译器哪些值要放进寄存器、结果从哪里读出来，不用另建 `.s` 文件。
//
// 基本示例：
//   return asm (\\ movq %[a], %[ret]
//       \\ addq %[b], %[ret]
//       : [ret] "=r" (-> u64),
//       : [a] "r" (a), [b] "r" (b),
//   );
//
// 要点：
//  - `asm ( 模板 : 输出 : 输入 )` 的结构：汇编模板写在最前（用 `\\` 开头的行是续行），冒号后的第一段是输出、第二段是输入；模板里的 `%[name]` 引用方括号里定义的占位符，具体用哪个寄存器由编译器分配。
//  - 输出写成 `[名字] "=r" (-> u64)`，其中 `-> T` 表示整段汇编作为表达式产出的类型；输入写成 `[名字] "r" (表达式)`，`"r"` 是通用寄存器约束。
//  - `asm volatile` 表示这段代码有副作用、不能被优化删除或挪动；纯计算（输入决定输出）通常不需要 `volatile`，练习里那个 `volatile` 版本只是对照写法。
//  - 这里的 `movq`、`addq`、`subq` 是 x86_64 指令，非 x86_64 平台上的测试用 `error.SkipZigTest` 跳过，属正常结果。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");
const builtin = @import("builtin");

fn addAsm(a: u64, b: u64) u64 {
    // BUG: subq 做减法，应该用 addq 做加法。
    return asm (\\ movq %[a], %[ret]
        \\ subq %[b], %[ret]
        : [ret] "=r" (-> u64),
        : [a] "r" (a),
        [b] "r" (b),
    );
}

fn addAsmVolatile(a: u64, b: u64) u64 {
    return asm volatile (\\ movq %[a], %[ret]
        \\ addq %[b], %[ret]
        : [ret] "=r" (-> u64),
        : [a] "r" (a),
        [b] "r" (b),
    );
}

test "内联汇编实现加法" {
    if (builtin.target.cpu.arch != .x86_64) return error.SkipZigTest;
    try std.testing.expectEqual(@as(u64, 7), addAsm(3, 4));
    try std.testing.expectEqual(@as(u64, 30), addAsm(10, 20));
}

test "asm volatile 语法" {
    if (builtin.target.cpu.arch != .x86_64) return error.SkipZigTest;
    try std.testing.expectEqual(@as(u64, 3), addAsmVolatile(1, 2));
}
