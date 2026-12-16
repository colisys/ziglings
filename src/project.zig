const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const manifest = @import("manifest.zig");

pub const PathError = error{InvalidExercisePath} || Allocator.Error;

pub const LoadError = error{
    RootNotFound,
    NotAZiglingsRoot,
    ManifestMissing,
    ManifestInvalid,
    NoExercises,
    UnsupportedFormatVersion,
    OutOfMemory,
};

pub const Project = struct {
    io: Io,
    root_dir: Io.Dir,
    root_path: []const u8,
    manifest: manifest.Manifest,
    parsed: ?manifest.Parsed = null,

    pub fn close(self: *Project, io: Io) void {
        if (self.parsed) |parsed| {
            var copy = parsed;
            copy.deinit();
            self.parsed = null;
        }
        self.root_dir.close(io);
    }

    pub fn findExercise(self: *const Project, name: []const u8) ?usize {
        for (self.manifest.exercises, 0..) |ex, i| {
            if (std.mem.eql(u8, ex.name, name)) return i;
        }
        return null;
    }

    pub fn absPath(self: *const Project, arena: Allocator, rel: []const u8) Allocator.Error![]const u8 {
        return try std.fs.path.join(arena, &.{ self.root_path, rel });
    }

    pub fn templatePath(self: *const Project, arena: Allocator, ex: *const manifest.ExerciseInfo) PathError![]const u8 {
        _ = self;
        return derivePath(arena, "templates/", ex.path);
    }

    pub fn solutionPath(self: *const Project, arena: Allocator, ex: *const manifest.ExerciseInfo) PathError![]const u8 {
        _ = self;
        return derivePath(arena, "solutions/", ex.path);
    }

    /// Path of the single source file target (relative to the project root) used
    /// for `zig test` / `zig run`. Directory test exercises resolve `path/entry`.
    pub fn entryPath(self: *const Project, arena: Allocator, ex: *const manifest.ExerciseInfo) Allocator.Error![]const u8 {
        _ = self;
        const path = manifest.trimTrailingSlashes(ex.path);
        if (manifest.isDirectoryPath(path)) {
            if (ex.entry) |entry| {
                return try std.fs.path.join(arena, &.{ path, entry });
            }
        }
        return path;
    }

    pub fn entryPathAbs(self: *const Project, arena: Allocator, ex: *const manifest.ExerciseInfo) Allocator.Error![]const u8 {
        const rel = try self.entryPath(arena, ex);
        return try self.absPath(arena, rel);
    }

    /// Absolute path of the directory used as cwd for `zig build test`.
    pub fn buildDirAbs(self: *const Project, arena: Allocator, ex: *const manifest.ExerciseInfo) Allocator.Error![]const u8 {
        const rel = try manifest.buildDirRel(arena, ex);
        return try self.absPath(arena, rel);
    }
};

fn derivePath(arena: Allocator, prefix: []const u8, path: []const u8) PathError![]const u8 {
    const trimmed = manifest.trimTrailingSlashes(path);
    if (!std.mem.startsWith(u8, trimmed, manifest.EXERCISES_PREFIX)) return error.InvalidExercisePath;
    return try std.fmt.allocPrint(arena, "{s}{s}", .{ prefix, trimmed[manifest.EXERCISES_PREFIX.len..] });
}

fn isZiglingsRoot(io: Io, arena: Allocator, dir_path: []const u8) Allocator.Error!bool {
    const cwd = Io.Dir.cwd();
    const info_rel = try std.fs.path.join(arena, &.{ dir_path, manifest.INFO_FILE });
    const info_stat = cwd.statFile(io, info_rel, .{}) catch return false;
    if (info_stat.kind != .file) return false;

    const exercises_rel = try std.fs.path.join(arena, &.{ dir_path, manifest.EXERCISES_PREFIX[0 .. manifest.EXERCISES_PREFIX.len - 1] });
    if (cwd.statFile(io, exercises_rel, .{})) |exercises_stat| {
        if (exercises_stat.kind == .directory) return true;
    } else |_| {}

    // Allow `reset --all` to recover a workspace whose exercises/ was removed.
    const templates_rel = try std.fs.path.join(arena, &.{ dir_path, "templates" });
    const templates_stat = cwd.statFile(io, templates_rel, .{}) catch return false;
    return templates_stat.kind == .directory;
}

/// Resolves the project root and loads its manifest.
/// With `explicit_root`, the path is resolved relative to cwd and must be a
/// ziglings root. Without it, parent directories are searched starting at cwd.
pub fn discover(io: Io, arena: Allocator, explicit_root: ?[]const u8) LoadError!Project {
    const cwd_abs = std.process.currentPathAlloc(io, arena) catch |err| switch (err) {
        error.OutOfMemory => return error.OutOfMemory,
        else => return error.RootNotFound,
    };

    var root_path: []const u8 = undefined;
    if (explicit_root) |root| {
        root_path = try std.fs.path.resolveAlloc(arena, &.{ cwd_abs, root });
        if (!try isZiglingsRoot(io, arena, root_path)) return error.NotAZiglingsRoot;
    } else {
        var current: []const u8 = cwd_abs;
        while (true) {
            if (try isZiglingsRoot(io, arena, current)) {
                root_path = current;
                break;
            }
            const parent = std.fs.path.dirname(current) orelse return error.RootNotFound;
            if (std.mem.eql(u8, parent, current)) return error.RootNotFound;
            current = parent;
        }
    }

    const root_dir = Io.Dir.openDirAbsolute(io, root_path, .{}) catch return error.NotAZiglingsRoot;
    errdefer root_dir.close(io);

    var parsed = manifest.load(io, arena, root_dir) catch |err| switch (err) {
        error.FileNotFound => return error.ManifestMissing,
        error.OutOfMemory => return error.OutOfMemory,
        error.UnsupportedFormatVersion => return error.UnsupportedFormatVersion,
        else => return error.ManifestInvalid,
    };
    errdefer parsed.deinit();

    if (parsed.value.exercises.len == 0) return error.NoExercises;
    manifest.validateHard(&parsed.value) catch |err| switch (err) {
        error.UnsupportedFormatVersion => return error.UnsupportedFormatVersion,
        error.InvalidManifest => return error.ManifestInvalid,
    };

    return .{
        .io = io,
        .root_dir = root_dir,
        .root_path = root_path,
        .manifest = parsed.value,
        .parsed = parsed,
    };
}

const testing = std.testing;

test "project: path helpers" {
    var arena_state = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/multifile", .entry = "main.zig", .hint = "h" },
        .{ .name = "c", .topic = "t", .path = "exercises/t/build_test/", .mode = .@"build-test", .hint = "h" },
        .{ .name = "d", .topic = "t", .path = "exercises/t/proj/main.zig", .mode = .@"build-test", .hint = "h" },
    };
    var project: Project = .{
        .io = testing.io,
        .root_dir = Io.Dir.cwd(),
        .root_path = "/root/ziglings",
        .manifest = .{ .format_version = 1, .exercises = &exercises },
        .parsed = null,
    };

    try testing.expectEqual(@as(?usize, 0), project.findExercise("a"));
    try testing.expectEqual(@as(?usize, 2), project.findExercise("c"));
    try testing.expectEqual(@as(?usize, null), project.findExercise("nope"));
    try testing.expectEqual(@as(?usize, null), project.findExercise("A"));

    try testing.expectEqualStrings("/root/ziglings/exercises/t/a.zig", try project.absPath(arena, "exercises/t/a.zig"));
    try testing.expectEqualStrings("templates/t/a.zig", try project.templatePath(arena, &exercises[0]));
    try testing.expectEqualStrings("solutions/t/a.zig", try project.solutionPath(arena, &exercises[0]));
    try testing.expectEqualStrings("templates/t/multifile", try project.templatePath(arena, &exercises[1]));
    try testing.expectEqualStrings("solutions/t/multifile", try project.solutionPath(arena, &exercises[1]));
    try testing.expectEqualStrings("templates/t/build_test", try project.templatePath(arena, &exercises[2]));

    try testing.expectEqualStrings("exercises/t/a.zig", try project.entryPath(arena, &exercises[0]));
    try testing.expectEqualStrings("exercises/t/multifile/main.zig", try project.entryPath(arena, &exercises[1]));
    try testing.expectEqualStrings("/root/ziglings/exercises/t/multifile/main.zig", try project.entryPathAbs(arena, &exercises[1]));
    try testing.expectEqualStrings("/root/ziglings/exercises/t/build_test", try project.buildDirAbs(arena, &exercises[2]));
    try testing.expectEqualStrings("/root/ziglings/exercises/t/proj", try project.buildDirAbs(arena, &exercises[3]));

    const bad: manifest.ExerciseInfo = .{ .name = "bad", .topic = "t", .path = "t/a.zig", .hint = "h" };
    try testing.expectError(error.InvalidExercisePath, project.templatePath(arena, &bad));
    try testing.expectError(error.InvalidExercisePath, project.solutionPath(arena, &bad));
}

const sample_manifest =
    \\{
    \\  "format_version": 1,
    \\  "welcome_message": "hi",
    \\  "final_message": "bye",
    \\  "exercises": [
    \\    {"name":"a","topic":"t1","path":"exercises/t1/a.zig","hint":"h1"},
    \\    {"name":"b","topic":"t1","path":"exercises/t1/b.zig","mode":"run","expected_output":"x","hint":"h2"},
    \\    {"name":"c","topic":"t2","path":"exercises/t2/build_test","mode":"build-test","hint":"h3"}
    \\  ]
    \\}
;

fn createSampleProject(dir: Io.Dir, io: Io, info_json: []const u8, with_exercises: bool) !void {
    try dir.writeFile(io, .{ .sub_path = "info.json", .data = info_json });
    if (with_exercises) try dir.createDirPath(io, "exercises");
}

test "project: discover with explicit root and helpers" {
    const io = testing.io;
    var arena_state = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();
    try createSampleProject(tmp.dir, io, sample_manifest, true);

    const cwd_abs = try std.process.currentPathAlloc(io, arena);
    const tmp_abs = try std.fs.path.resolveAlloc(arena, &.{ cwd_abs, ".zig-cache", "tmp", tmp.sub_path[0..] });

    var project = try discover(io, arena, tmp_abs);
    defer project.close(io);

    try testing.expectEqualStrings(tmp_abs, project.root_path);
    try testing.expectEqual(@as(usize, 3), project.manifest.exercises.len);
    try testing.expectEqual(@as(?usize, 1), project.findExercise("b"));
    try testing.expectEqualStrings("hi", project.manifest.welcome_message);
    try testing.expectEqualStrings("bye", project.manifest.final_message);
    try testing.expectEqualStrings("templates/t1/a.zig", try project.templatePath(arena, &project.manifest.exercises[0]));
    try testing.expectEqualStrings("solutions/t2/build_test", try project.solutionPath(arena, &project.manifest.exercises[2]));
    try testing.expectEqualStrings("exercises/t1/b.zig", try project.entryPath(arena, &project.manifest.exercises[1]));
    const build_abs = try project.buildDirAbs(arena, &project.manifest.exercises[2]);
    const expected_build = try project.absPath(arena, "exercises/t2/build_test");
    try testing.expectEqualStrings(expected_build, build_abs);
}

test "project: discover error cases" {
    const io = testing.io;
    var arena_state = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var tmp = std.testing.tmpDir(.{});
    defer tmp.cleanup();

    const cwd_abs = try std.process.currentPathAlloc(io, arena);
    const tmp_abs = try std.fs.path.resolveAlloc(arena, &.{ cwd_abs, ".zig-cache", "tmp", tmp.sub_path[0..] });

    try testing.expectError(error.NotAZiglingsRoot, discover(io, arena, tmp_abs));

    try createSampleProject(tmp.dir, io, sample_manifest, false);
    try testing.expectError(error.NotAZiglingsRoot, discover(io, arena, tmp_abs));

    try tmp.dir.createDirPath(io, "exercises");
    try tmp.dir.writeFile(io, .{ .sub_path = "info.json", .data = "{not valid json" });
    try testing.expectError(error.ManifestInvalid, discover(io, arena, tmp_abs));

    try tmp.dir.writeFile(io, .{ .sub_path = "info.json", .data = "{\"format_version\":2,\"exercises\":[]}" });
    try testing.expectError(error.UnsupportedFormatVersion, discover(io, arena, tmp_abs));

    try tmp.dir.writeFile(io, .{ .sub_path = "info.json", .data = "{\"format_version\":1,\"exercises\":[]}" });
    try testing.expectError(error.NoExercises, discover(io, arena, tmp_abs));

    try tmp.dir.writeFile(io, .{ .sub_path = "info.json", .data = "{\"format_version\":1}" });
    try testing.expectError(error.ManifestInvalid, discover(io, arena, tmp_abs));

    try tmp.dir.writeFile(io, .{ .sub_path = "info.json", .data = "{\"format_version\":1,\"exercises\":[{\"name\":\"a\",\"topic\":\"t\",\"path\":\"t/a.zig\",\"hint\":\"h\"}]}" });
    try testing.expectError(error.ManifestInvalid, discover(io, arena, tmp_abs));
}
