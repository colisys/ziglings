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
//! 修复要点：`doubleParsed` 里给 `parseU32(text)` 加上 `try`。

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
    const x: u32 = try parseU32(text);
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
