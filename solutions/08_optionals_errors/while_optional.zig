//! 08_optionals_errors / optionals_while：`while (可选值) |v|` 与错误联合循环。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 序列生成函数（每次调用返回下一个值，结束后返回 `null`）可以用
//!     `while (seq()) |value| { ... }` 遍历。
//!   - 循环第一次拿到 `null` 就结束，此时 `else { ... }` 会执行一次。
//!   - 返回错误联合的序列写 `while (seq()) |value| { ... } else |err| { ... }`，
//!     错误作为 `err` 捕获。
//!   - 注意生成函数的终止条件：必须恰好产出 N 个非空值后再返回 `null`。
//!
//! 修复要点：把 `if (self.i >= 4)` 改成 `>= 5`，让它依次产出 1..5。

const std = @import("std");

const Counter = struct {
    i: u32 = 0,

    /// 依次产出 1,2,3,4,5，第 6 次调用返回 null
    fn next(self: *Counter) ?u32 {
        if (self.i >= 5) return null;
        self.i += 1;
        return self.i;
    }
};

test "while (optional) |value| 遍历序列" {
    var counter: Counter = .{};
    var count: u32 = 0;
    var sum: u32 = 0;
    var ran_else = false;

    while (counter.next()) |value| {
        count += 1;
        sum += value;
    } else {
        // 第一次拿到 null 时执行一次
        ran_else = true;
    }

    try std.testing.expectEqual(@as(u32, 5), count);
    try std.testing.expectEqual(@as(u32, 15), sum);
    try std.testing.expect(ran_else);
    try std.testing.expect(counter.next() == null);
}

const ErrorSeq = struct {
    i: u32 = 0,

    /// 依次产出 1,2,3，然后返回 error.Done
    fn next(self: *ErrorSeq) error{Done}!u32 {
        if (self.i >= 3) return error.Done;
        self.i += 1;
        return self.i;
    }
};

test "while (error union) |value| else |err|" {
    var seq: ErrorSeq = .{};
    var sum: u32 = 0;
    var caught: ?anyerror = null;

    while (seq.next()) |value| {
        sum += value;
    } else |err| {
        caught = err;
    }

    try std.testing.expectEqual(@as(u32, 6), sum);
    try std.testing.expect(caught != null);
    try std.testing.expectEqual(error.Done, caught.?);
}
