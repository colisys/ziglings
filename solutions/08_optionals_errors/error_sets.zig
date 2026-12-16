//! 08_optionals_errors / errors_sets：错误集与 `expectError`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `error{ AccessDenied, OutOfMemory }` 定义一个显式错误集，类型是错误集类型。
//!   - 函数返回 `FileError!void` 时，只能 `return error.X` 且 X 必须在 `FileError` 里，
//!     否则编译报 `error 'X' not a member of destination error set`。
//!   - 返回类型写 `!T` 时，错误集由编译器根据函数体推导（推导错误集）。
//!   - `error.NotFound == error.NotFound` 跨错误集比较相等；`@errorName(err)` 取名。
//!   - `std.testing.expectError(error.X, expr)` 断言错误。
//!
//! 修复要点：把 `FileNotFound` 加进 `FileError`。

const std = @import("std");

const FileError = error{ AccessDenied, OutOfMemory, FileNotFound };

fn openFile(path: []const u8) FileError!void {
    if (path.len == 0) {
        return error.FileNotFound;
    }
    return;
}

/// 推导错误集：写 `!u8`，错误集由函数体决定
fn parseDigit(c: u8) !u8 {
    if (c < '0' or c > '9') return error.InvalidChar;
    return c - '0';
}

test "显式错误集与 expectError" {
    try std.testing.expectError(error.FileNotFound, openFile(""));
    try openFile("main.zig"); // 正常返回
}

test "推导错误集" {
    try std.testing.expectError(error.InvalidChar, parseDigit('x'));
    try std.testing.expectEqual(@as(u8, 7), try parseDigit('7'));
}

test "错误值与错误名" {
    try std.testing.expect(error.NotFound == error.NotFound);
    try std.testing.expect(error.AccessDenied != error.OutOfMemory);
    try std.testing.expectEqualStrings("NotFound", @errorName(error.NotFound));
}
