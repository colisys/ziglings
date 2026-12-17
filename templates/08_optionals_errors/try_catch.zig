//! 08_optionals_errors / errors_try_catch：`try` 与 `catch`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 返回 `!T` 的函数调用结果是错误联合，不能直接当 `T` 用（报 `expected type 'u32'`）。
//!   - `try expr`：出错时立刻把错误向上传播（外层函数也必须返回 `!T`）。
//!   - `expr catch fallback` 提供回退值；`catch |err| switch (err) { ... }` 精确处理；
//!     确定不会出错时可用 `catch unreachable`。
//!   - `if (expr) |v| { ... } else |err| { ... }` 同时处理成功与失败。
//!   - `std.testing.expectError(error.X, expr)` 断言错误。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 一旦函数把「可能失败」写进返回类型，调用它的地方就必须表态：要么把失败原样往上传给更上层，要么就地给一个替代值或做分类处理。每次手写「先判断有没有出错，再决定是返回还是取值」太啰嗦，所以 Zig 提供了 `try` 和 `catch` 两种简写，一个负责上传，一个负责就地消化，而且让失败路径在代码里看得见。
//
// 基本示例：
//   const x: u32 = try parseU32("42");       // 出错就把错误向上返回
//   const y: u32 = parseU32("oops") catch 13; // 出错就用回退值 13
//   if (parseU32("7")) |v| { _ = v; } else |err| { _ = err; }
//   // parseU32 是一个返回 !u32 的函数。
//
// 要点：
//  - 返回错误联合的函数，其调用结果不能当成普通值赋值或运算，编译器会拦住你，要求先解包。
//  - `try expr`：成功就取出值继续执行，失败就立刻用同一个错误从当前函数返回；它只能出现在本身返回错误联合的函数（或测试块，错误会变成测试失败）里。
//  - `expr catch 回退值` 就地给默认值；`catch |err| switch (err)` 按错误种类分支；确定绝不会出错时才用 `catch unreachable`，真出错就是未定义行为。
//  - `if (expr) |v| { ... } else |err| { ... }` 同时处理成功与失败两支；这些写法都只是解包的不同方式，选哪种取决于失败时你要做什么：上传、替换，还是分类处理。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const ParseError = error{ InvalidChar, Overflow };

fn parseU32(text: []const u8) ParseError!u32 {
    var result: u32 = 0;
    for (text) |c| {
        if (c < '0' or c > '9') return error.InvalidChar;
        const digit: u32 = c - '0';

        const mul = @mulWithOverflow(result, 10);
        if (mul[1] != 0) return error.Overflow;
        const add = @addWithOverflow(mul[0], digit);
        if (add[1] != 0) return error.Overflow;
        result = add[0];
    }
    return result;
}

fn doubleParsed(text: []const u8) ParseError!u32 {
    // TODO: parseU32 返回 ParseError!u32（错误联合），请加上 `try` 把错误向上传播。
    const x: u32 = parseU32(text);
    return x * 2;
}

test "try 传播错误" {
    try std.testing.expectEqual(@as(u32, 84), try doubleParsed("42"));
    try std.testing.expectError(error.InvalidChar, doubleParsed("4x"));
    try std.testing.expectError(error.Overflow, doubleParsed("99999999999"));
}

test "catch 提供回退值" {
    try std.testing.expectEqual(@as(u32, 13), parseU32("oops") catch 13);
    try std.testing.expectEqual(@as(u32, 7), parseU32("7") catch 13);
    // 确定不会失败时可以直接 catch unreachable
    try std.testing.expectEqual(@as(u32, 9), (parseU32("9") catch unreachable));
}

test "catch |err| switch 精确处理" {
    const v: u32 = parseU32("12a") catch |err| switch (err) {
        error.InvalidChar => 0,
        error.Overflow => unreachable,
    };
    try std.testing.expectEqual(@as(u32, 0), v);

    var name_len: usize = 0;
    const ok: u32 = parseU32("123") catch |err| blk: {
        name_len = @errorName(err).len;
        break :blk 0;
    };
    try std.testing.expectEqual(@as(u32, 123), ok);
    try std.testing.expectEqual(@as(usize, 0), name_len);
}

test "if (expr) |v| else |err|" {
    var got: u32 = 0;
    if (parseU32("55")) |v| {
        got = v;
    } else |_| got = 0;
    try std.testing.expectEqual(@as(u32, 55), got);

    if (parseU32("x")) |_| {
        return error.TestUnexpectedResult;
    } else |err| try std.testing.expectEqual(error.InvalidChar, err);
}
