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
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 函数失败时需要把「为什么失败」告诉调用者，C 时代通常用错误码或全局 errno，很容易被忽略。Zig 让错误成为一种普通的值：返回类型写成 `T` 是错误联合，意思是「要么成功拿到 T，要么带着某个错误返回」。错误的名字就是它的值，而且函数能返回哪些错误明明白白写在类型里，编译器会检查你没有把错误扔到清单之外。
//
// 基本示例：
//   const FileError = error{ AccessDenied, FileNotFound };
//   fn open(path: []const u8) FileError!void {
//       if (path.len == 0) return error.FileNotFound;
//       return;
//   }
//
// 要点：
//  - `T` 是错误联合类型，读作「成功时是一个 T，失败时是一个错误值」；`void` 那部分表示只关心成败、成功时不带数据。
//  - 错误集 `error{ ... }` 是一份「允许的错误名单」；返回类型用显式错误集时，`return error.X` 的 X 必须在名单里，否则编译报错。
//  - 返回类型只写 `!T` 表示让编译器从函数体推导错误集：函数体里出现的错误名自动进入集合，这是声明最小错误集的好习惯。
//  - 错误值只按名字比较，来自不同错误集的同名错误仍然相等；`@errorName(err)` 把错误变成字符串名字，`std.testing.expectError(error.X, expr)` 断言表达式确实返回了该错误。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// TODO: 显式错误集里缺少 FileNotFound，请补上
const FileError = error{ AccessDenied, OutOfMemory };

fn openFile(path: []const u8) FileError!void {
    if (path.len == 0) {
        // 编译报错：error 'FileNotFound' not a member of destination error set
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
