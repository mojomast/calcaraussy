const std = @import("std");
const calcara = @import("lib.zig");

fn printHelp(writer: anytype) !void {
    try writer.print(
        \\Calcara — carbonate hardness and limescale planning TUI
        \\
        \\Usage:
        \\  calcara --help
        \\  calcara sample
        \\  calcara analyze <file>
        \\  calcara tui <file>
        \\
        \\Input format: key=value blocks separated by blank lines.
        \\Important keys: name, source, hardness_ppm, hot, evaporation,
        \\recurrence_days, appearance, texture, color, material,
        \\label_restricted, flow_restriction, sudden_change, heater_noise.
        \\
    , .{});
}

fn analyzeText(allocator: std.mem.Allocator, input: []const u8, writer: anytype) !void {
    const cases = try calcara.parseCases(allocator, input);
    defer allocator.free(cases);
    var cards = try allocator.alloc(calcara.ScaleCard, cases.len);
    defer allocator.free(cards);
    for (cases, 0..) |case, i| cards[i] = calcara.analyzeZone(case);
    try calcara.renderReport(writer, cards);
}

fn renderTuiFrame(allocator: std.mem.Allocator, input: []const u8, writer: anytype) !void {
    try writer.print("╔══════════════════════════════════════════════════════════════╗\n", .{});
    try writer.print("║ CALCARA TUI  carbonate hardness → safe descaling decisions  ║\n", .{});
    try writer.print("╚══════════════════════════════════════════════════════════════╝\n", .{});
    try analyzeText(allocator, input, writer);
    try writer.print("\n[Keys in a real terminal build: q quit | n next zone | s sample]\n", .{});
}

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    var args = try std.process.argsWithAllocator(allocator);
    defer args.deinit();
    _ = args.next();
    const stdout = std.io.getStdOut().writer();
    const stderr = std.io.getStdErr().writer();
    const command = args.next() orelse {
        try renderTuiFrame(allocator, calcara.sample_input, stdout);
        return;
    };
    if (std.mem.eql(u8, command, "--help") or std.mem.eql(u8, command, "-h")) {
        try printHelp(stdout);
    } else if (std.mem.eql(u8, command, "sample")) {
        try stdout.print("{s}", .{calcara.sample_input});
    } else if (std.mem.eql(u8, command, "analyze") or std.mem.eql(u8, command, "tui")) {
        const path = args.next() orelse {
            try stderr.print("error: missing input file\n", .{});
            std.process.exit(2);
        };
        const input = try std.fs.cwd().readFileAlloc(allocator, path, 1024 * 1024);
        defer allocator.free(input);
        if (std.mem.eql(u8, command, "tui")) try renderTuiFrame(allocator, input, stdout) else try analyzeText(allocator, input, stdout);
    } else {
        try stderr.print("error: unknown command '{s}'\n", .{command});
        try printHelp(stderr);
        std.process.exit(2);
    }
}

test "sample can be analyzed" {
    var buf = std.ArrayList(u8).init(std.testing.allocator);
    defer buf.deinit();
    try analyzeText(std.testing.allocator, calcara.sample_input, buf.writer());
    try std.testing.expect(std.mem.indexOf(u8, buf.items, "kettle") != null);
    try std.testing.expect(std.mem.indexOf(u8, buf.items, "no acid") != null);
}
