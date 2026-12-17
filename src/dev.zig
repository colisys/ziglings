const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const manifest = @import("manifest.zig");
const project_mod = @import("project.zig");
const Project = project_mod.Project;
const term = @import("term.zig");
const Output = term.Output;
const ExerciseInfo = manifest.ExerciseInfo;

fn isBlank(s: []const u8) bool {
    return std.mem.trim(u8, s, " \t\r\n").len == 0;
}

const CheckContext = struct {
    io: Io,
    project: *const Project,
    arena: Allocator,
    out: *Output,
    errors: usize = 0,
    warnings: usize = 0,
    orphans: usize = 0,
};

fn addError(out: *Output, errors: *usize, comptime fmt: []const u8, args: anytype) !void {
    errors.* += 1;
    try out.setColor(.red);
    try out.write("error: ");
    try out.print(fmt, args);
    try out.write("\n");
    try out.setColor(.reset);
}

fn addWarning(out: *Output, warnings: *usize, comptime fmt: []const u8, args: anytype) !void {
    warnings.* += 1;
    try out.setColor(.yellow);
    try out.write("warning: ");
    try out.print(fmt, args);
    try out.write("\n");
    try out.setColor(.reset);
}

fn statKind(project: *const Project, io: Io, rel: []const u8) ?Io.File.Kind {
    const stat = project.root_dir.statFile(io, rel, .{}) catch return null;
    return stat.kind;
}

fn pathWithin(rel: []const u8, dir: []const u8) bool {
    if (rel.len <= dir.len) return false;
    if (!std.mem.startsWith(u8, rel, dir)) return false;
    return rel[dir.len] == '/';
}

fn isCovered(arena: Allocator, exercises: []const ExerciseInfo, rel: []const u8) bool {
    for (exercises) |*ex| {
        const p = manifest.trimTrailingSlashes(ex.path);
        if (manifest.isDirectoryPath(p)) {
            if (pathWithin(rel, p)) return true;
        } else if (std.mem.eql(u8, rel, p)) {
            return true;
        } else if (ex.mode == .@"build-test") {
            const build_rel = manifest.buildDirRel(arena, ex) catch continue;
            if (pathWithin(rel, build_rel)) return true;
        }
    }
    return false;
}

fn isSkippedBuildDir(name: []const u8) bool {
    return std.mem.eql(u8, name, ".zig-cache") or
        std.mem.eql(u8, name, "zig-out") or
        std.mem.eql(u8, name, ".ziglings-cache") or
        std.mem.eql(u8, name, ".git");
}

const WalkEntry = struct { name: []const u8, kind: Io.File.Kind };

fn scanExercises(ctx: *CheckContext, rel: []const u8) !void {
    var dir = ctx.project.root_dir.openDir(ctx.io, rel, .{ .iterate = true }) catch |err| {
        try addError(ctx.out, &ctx.errors, "unable to read directory {s}: {s}", .{ rel, @errorName(err) });
        return;
    };
    defer dir.close(ctx.io);

    var entries: std.ArrayList(WalkEntry) = .empty;
    var iterator = dir.iterate();
    while (true) {
        const maybe_entry = iterator.next(ctx.io) catch |err| {
            try addError(ctx.out, &ctx.errors, "unable to iterate {s}: {s}", .{ rel, @errorName(err) });
            return;
        };
        const entry = maybe_entry orelse break;
        const name = ctx.arena.dupe(u8, entry.name) catch |err| {
            try addError(ctx.out, &ctx.errors, "out of memory while scanning {s}: {s}", .{ rel, @errorName(err) });
            return;
        };
        entries.append(ctx.arena, .{ .name = name, .kind = entry.kind }) catch {
            try addError(ctx.out, &ctx.errors, "out of memory while scanning {s}", .{rel});
            return;
        };
    }

    for (entries.items) |entry| {
        const child = std.fs.path.join(ctx.arena, &.{ rel, entry.name }) catch {
            try addError(ctx.out, &ctx.errors, "out of memory while scanning {s}", .{rel});
            continue;
        };
        switch (entry.kind) {
            .directory => {
                if (!isSkippedBuildDir(entry.name)) try scanExercises(ctx, child);
            },
            .file => {
                if (std.mem.endsWith(u8, entry.name, ".zig")) {
                    if (!isCovered(ctx.arena, ctx.project.manifest.exercises, child)) {
                        ctx.orphans += 1;
                        try addError(ctx.out, &ctx.errors, "orphan .zig file not referenced by info.json: {s}", .{child});
                    }
                }
            },
            else => {},
        }
    }
}

pub fn check(
    io: Io,
    arena: Allocator,
    project: *const Project,
    out: *Output,
    require_solutions: bool,
) !u8 {
    var ctx: CheckContext = .{ .io = io, .project = project, .arena = arena, .out = out };

    var diag: manifest.Diagnostic = .{};
    if (manifest.validateHardDiag(&project.manifest, &diag)) |_| {} else |err| {
        const message = diag.message();
        if (message.len > 0) {
            try addError(out, &ctx.errors, "manifest: {s}", .{message});
        } else {
            try addError(out, &ctx.errors, "manifest: {s}", .{@errorName(err)});
        }
    }

    const exercises = project.manifest.exercises;
    var template_count: usize = 0;
    var solution_count: usize = 0;

    for (exercises) |*ex| {
        const path_rel = manifest.trimTrailingSlashes(ex.path);
        const path_kind = statKind(project, io, path_rel);
        if (path_kind == null) {
            try addError(out, &ctx.errors, "missing exercise for {s}: {s}", .{ ex.name, path_rel });
        } else {
            switch (ex.mode) {
                .@"test" => {
                    if (manifest.isDirectoryPath(path_rel)) {
                        if (path_kind.? != .directory) {
                            try addError(out, &ctx.errors, "exercise path is not a directory: {s}", .{path_rel});
                        }
                        if (ex.entry) |entry| {
                            const entry_rel = try std.fs.path.join(arena, &.{ path_rel, entry });
                            if (statKind(project, io, entry_rel) == null) {
                                try addError(out, &ctx.errors, "missing entry file for {s}: {s}", .{ ex.name, entry_rel });
                            }
                        } else {
                            try addError(out, &ctx.errors, "directory test exercise {s} is missing entry", .{ex.name});
                        }
                    } else if (path_kind.? != .file) {
                        try addError(out, &ctx.errors, "exercise path is not a file: {s}", .{path_rel});
                    }
                },
                .run => {
                    if (manifest.isDirectoryPath(path_rel)) {
                        try addError(out, &ctx.errors, "run mode exercise {s} must reference a .zig file: {s}", .{ ex.name, path_rel });
                    } else if (path_kind.? != .file) {
                        try addError(out, &ctx.errors, "exercise path is not a file: {s}", .{path_rel});
                    }
                    if (ex.expected_output == null) {
                        try addError(out, &ctx.errors, "run mode exercise {s} requires expected_output", .{ex.name});
                    }
                },
                .@"build-test" => {
                    const build_rel = manifest.buildDirRel(arena, ex) catch {
                        try addError(out, &ctx.errors, "invalid build directory for {s}", .{ex.name});
                        continue;
                    };
                    const build_kind = statKind(project, io, build_rel);
                    if (build_kind == null) {
                        try addError(out, &ctx.errors, "missing build directory for {s}: {s}", .{ ex.name, build_rel });
                    } else if (build_kind.? != .directory) {
                        try addError(out, &ctx.errors, "build path is not a directory for {s}: {s}", .{ ex.name, build_rel });
                    } else {
                        const build_zig = try std.fs.path.join(arena, &.{ build_rel, "build.zig" });
                        if (statKind(project, io, build_zig) == null) {
                            try addError(out, &ctx.errors, "missing build.zig for {s}: {s}", .{ ex.name, build_zig });
                        }
                    }
                },
            }
        }

        if (ex.knowledge) |k| {
            if (isBlank(k.why)) {
                try addError(out, &ctx.errors, "exercise {s}: knowledge.why must not be empty", .{ex.name});
            }
            if (isBlank(k.example)) {
                try addError(out, &ctx.errors, "exercise {s}: knowledge.example must not be empty", .{ex.name});
            }
            if (k.points.len == 0) {
                try addError(out, &ctx.errors, "exercise {s}: knowledge.points must not be empty", .{ex.name});
            }
            for (k.points, 0..) |point, pi| {
                if (isBlank(point)) {
                    try addError(out, &ctx.errors, "exercise {s}: knowledge.points[{d}] must not be empty", .{ ex.name, pi });
                }
            }
        } else {
            try addError(out, &ctx.errors, "exercise {s}: missing knowledge", .{ex.name});
        }
        inline for (.{ "c_cpp", "rust", "beginner", "other" }) |bg| {
            if (isBlank(@field(ex.analogies, bg))) {
                try addError(out, &ctx.errors, "exercise {s}: analogies.{s} must not be empty", .{ ex.name, bg });
            }
        }

        if (project.templatePath(arena, ex)) |template_rel| {
            if (statKind(project, io, template_rel)) |kind| {
                template_count += 1;
                if (manifest.isDirectoryPath(path_rel) and kind != .directory) {
                    try addError(out, &ctx.errors, "template path is not a directory for {s}: {s}", .{ ex.name, template_rel });
                }
            } else {
                try addError(out, &ctx.errors, "missing template for {s}: {s}", .{ ex.name, template_rel });
            }
        } else |err| {
            try addError(out, &ctx.errors, "invalid template path for {s}: {s}", .{ ex.name, @errorName(err) });
        }

        if (project.solutionPath(arena, ex)) |solution_rel| {
            if (statKind(project, io, solution_rel)) |_| {
                solution_count += 1;
            } else {
                if (require_solutions) {
                    try addError(out, &ctx.errors, "missing solution for {s}: {s}", .{ ex.name, solution_rel });
                } else {
                    try addWarning(out, &ctx.warnings, "missing solution for {s}: {s}", .{ ex.name, solution_rel });
                }
            }
        } else |err| {
            try addError(out, &ctx.errors, "invalid solution path for {s}: {s}", .{ ex.name, @errorName(err) });
        }
    }

    if (statKind(project, io, "exercises")) |kind| {
        if (kind == .directory) {
            try scanExercises(&ctx, "exercises");
        }
    } else {}

    try out.print(
        "dev check: {d} exercises, {d} templates, {d} solutions, {d} orphan(s)\n",
        .{ exercises.len, template_count, solution_count, ctx.orphans },
    );
    try out.print("{d} error(s), {d} warning(s)\n", .{ ctx.errors, ctx.warnings });
    if (ctx.errors > 0) {
        try out.setColor(.red);
        try out.write("dev check failed\n");
        try out.setColor(.reset);
        return 1;
    }
    try out.setColor(.green);
    try out.write("dev check passed ✓\n");
    try out.setColor(.reset);
    return 0;
}

const testing = std.testing;

test "dev: coverage helpers" {
    var arena_state = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "multi", .topic = "t", .path = "exercises/t/multifile", .mode = .@"test", .entry = "main.zig", .hint = "h" },
        .{ .name = "proj", .topic = "t", .path = "exercises/t/project/main.zig", .mode = .@"build-test", .build_dir = "exercises/t/project", .hint = "h" },
    };
    try testing.expect(isCovered(arena, &exercises, "exercises/t/a.zig"));
    try testing.expect(!isCovered(arena, &exercises, "exercises/t/other.zig"));
    try testing.expect(isCovered(arena, &exercises, "exercises/t/multifile/helper.zig"));
    try testing.expect(!isCovered(arena, &exercises, "exercises/t/multifile2/helper.zig"));
    try testing.expect(isCovered(arena, &exercises, "exercises/t/project/src/main.zig"));
    try testing.expect(!isCovered(arena, &exercises, "exercises/t/project2/src/main.zig"));
}
