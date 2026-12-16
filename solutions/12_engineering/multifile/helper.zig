//! 辅助模块：由 main.zig 通过 `@import("helper.zig")` 导入。

/// 圆周率近似值，已经声明为 `pub`，可以从其他文件访问。
pub const PI: f64 = 3.14;

/// 加法函数，声明为 `pub` 以便其他文件调用。
pub fn secretAdd(a: i32, b: i32) i32 {
    return a + b;
}

/// 求平方，已经是 `pub`，可以直接使用。
pub fn square(x: i32) i32 {
    return x * x;
}
