const std = @import("std");
const Io = std.Io;
const term = @import("term.zig");
const Output = term.Output;

const max_width: usize = 74;
const height: usize = 11;

const Palette = enum {
    none,
    red,
    green,
    yellow,
    blue,
    magenta,
    cyan,
    bright_yellow,
    bright_cyan,
    bright_magenta,
    bright_white,
    dim,
};

const Cell = struct {
    ch: u8 = ' ',
    color: Palette = .none,
};

const Grid = [height][max_width]Cell;

fn mapColor(p: Palette) Io.Terminal.Color {
    return switch (p) {
        .none => .reset,
        .red => .red,
        .green => .green,
        .yellow => .yellow,
        .blue => .blue,
        .magenta => .magenta,
        .cyan => .cyan,
        .bright_yellow => .bright_yellow,
        .bright_cyan => .bright_cyan,
        .bright_magenta => .bright_magenta,
        .bright_white => .bright_white,
        .dim => .dim,
    };
}

fn plot(grid: *Grid, width: usize, x: i32, y: i32, ch: u8, color: Palette) void {
    if (x < 0 or y < 0) return;
    const ux: usize = @intCast(x);
    const uy: usize = @intCast(y);
    if (ux >= width or uy >= height) return;
    const existing = grid[uy][ux];
    if (existing.ch == ' ' or ch != '.') {
        grid[uy][ux] = .{ .ch = ch, .color = color };
    }
}

fn clearGrid(grid: *Grid, width: usize) void {
    var y: usize = 0;
    while (y < height) : (y += 1) {
        var x: usize = 0;
        while (x < width) : (x += 1) {
            grid[y][x] = .{ .ch = ' ', .color = .none };
        }
    }
}

fn buildFrame(grid: *Grid, width: usize, seed: u64, frame: usize) void {
    clearGrid(grid, width);

    const starts = [_]usize{ 0, 1, 2 };
    const colors = [_]Palette{ .bright_yellow, .bright_cyan, .bright_magenta };
    const positions = [_]f64{ 0.18, 0.50, 0.80 };
    const pi: f64 = 3.141592653589793;

    var bi: usize = 0;
    while (bi < starts.len) : (bi += 1) {
        if (frame < starts[bi]) continue;
        const age = frame - starts[bi];
        if (age > 3) continue;

        const width_f: f64 = @floatFromInt(width);
        const jitter_x: i32 = @intCast((seed + bi * 7) % 7);
        const jitter_y: i32 = @intCast((seed + bi * 5) % 3);
        const cx: i32 = @as(i32, @intFromFloat(positions[bi] * width_f)) + jitter_x - 3;
        const cy: i32 = 4 + jitter_y - 1;

        if (age == 0) {
            plot(grid, width, cx, cy, '*', .bright_white);
            plot(grid, width, cx - 1, cy, '+', colors[bi]);
            plot(grid, width, cx + 1, cy, '+', colors[bi]);
            plot(grid, width, cx, cy - 1, '+', colors[bi]);
            plot(grid, width, cx, cy + 1, '+', colors[bi]);
            continue;
        }

        const radius: f64 = switch (age) {
            1 => 2.0,
            2 => 4.0,
            3 => 5.6,
            else => 0.0,
        };
        const count: usize = if (age == 3) 16 else 20;
        const phase: f64 = @as(f64, @floatFromInt(seed % 360)) * 0.017453292519943295;
        var i: usize = 0;
        while (i < count) : (i += 1) {
            const angle = phase + (2.0 * pi * @as(f64, @floatFromInt(i))) / @as(f64, @floatFromInt(count)) +
                @as(f64, @floatFromInt(bi)) * 0.4;
            const dx = @cos(angle) * radius * 1.7;
            const dy = @sin(angle) * radius * 0.62;
            const x = cx + @as(i32, @intFromFloat(@round(dx)));
            const y = cy + @as(i32, @intFromFloat(@round(dy)));
            const ch: u8 = switch (age) {
                1 => if (i % 3 == 0) @as(u8, 'o') else @as(u8, '*'),
                2 => if (i % 2 == 0) @as(u8, '+') else @as(u8, '.'),
                3 => if (i % 4 == 0) @as(u8, '.') else @as(u8, ' '),
                else => @as(u8, ' '),
            };
            if (ch == ' ') continue;
            plot(grid, width, x, y, ch, if (age == 3) .dim else colors[bi]);
            if (age == 2 and i % 3 == 0) {
                const tx = cx + @as(i32, @intFromFloat(@round(dx * 0.5)));
                const ty = cy + @as(i32, @intFromFloat(@round(dy * 0.5)));
                plot(grid, width, tx, ty, ':', .dim);
            }
        }
        plot(grid, width, cx, cy, if (age < 3) @as(u8, '+') else @as(u8, '.'), colors[bi]);
    }

    var y: usize = 0;
    while (y < height) : (y += 1) {
        const x = (y * 13 + frame * 7 + @as(usize, @intCast(seed % 17))) % width;
        plot(grid, width, @intCast(x), @intCast(y), if ((y + frame) % 2 == 0) @as(u8, '.') else @as(u8, ','), .dim);
    }
}

fn emitGrid(out: *Output, grid: *const Grid, width: usize) !void {
    var row: usize = 0;
    while (row < height) : (row += 1) {
        if (out.tty) try out.clearLine();
        var current: Palette = .none;
        var col: usize = 0;
        while (col < width) : (col += 1) {
            const cell = grid[row][col];
            if (cell.ch == ' ') {
                if (current != .none) {
                    try out.setColor(.reset);
                    current = .none;
                }
                try out.write(" ");
                continue;
            }
            if (cell.color != current) {
                if (current != .none) try out.setColor(.reset);
                try out.setColor(mapColor(cell.color));
                current = cell.color;
            }
            const ch = [_]u8{cell.ch};
            try out.write(&ch);
        }
        if (current != .none) try out.setColor(.reset);
        try out.write("\n");
    }
}

pub fn animate(out: *Output, io: Io, seed: u64) !void {
    const raw_width = out.width(io);
    var width: usize = raw_width;
    if (width > max_width) width = max_width;
    if (width < 24) width = 24;

    var grid: Grid = undefined;
    if (!out.tty) {
        buildFrame(&grid, width, seed, 2);
        try emitGrid(out, &grid, width);
        try out.flush();
        return;
    }

    const frames: usize = 5;
    var frame: usize = 0;
    while (frame < frames) : (frame += 1) {
        if (frame > 0) try out.print("\x1b[{d}A", .{height});
        buildFrame(&grid, width, seed, frame);
        try emitGrid(out, &grid, width);
        try out.flush();
        if (frame + 1 < frames) {
            io.sleep(Io.Duration.fromMilliseconds(110), .awake) catch {};
        }
    }
}
