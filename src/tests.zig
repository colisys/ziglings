const std = @import("std");

test {
    _ = @import("cli.zig");
    _ = @import("manifest.zig");
    _ = @import("project.zig");
    _ = @import("state.zig");
    _ = @import("profile.zig");
    _ = @import("achievements.zig");
    _ = @import("fireworks.zig");
    _ = @import("verify.zig");
    _ = @import("term.zig");
    _ = @import("commands.zig");
    _ = @import("watch.zig");
    _ = @import("dev.zig");
    _ = @import("main.zig");
    std.testing.refAllDecls(@This());
}
