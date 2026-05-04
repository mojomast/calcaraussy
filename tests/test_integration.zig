const std = @import("std");
const calcara = @import("calcara");

test "sample analysis produces three cards and escalation" {
    const cases = try calcara.parseCases(std.testing.allocator, calcara.sample_input);
    defer std.testing.allocator.free(cases);
    try std.testing.expectEqual(@as(usize, 3), cases.len);
    const kettle = calcara.analyzeZone(cases[0]);
    const vanity = calcara.analyzeZone(cases[1]);
    const shower = calcara.analyzeZone(cases[2]);
    try std.testing.expectEqual(calcara.ActionClass.gentle_acid_ok, kettle.action);
    try std.testing.expectEqual(calcara.ActionClass.no_acid, vanity.action);
    try std.testing.expectEqual(calcara.ActionClass.professional_review, shower.action);
}

test "report contains descaling plan and review cadence" {
    var buf = std.ArrayList(u8).init(std.testing.allocator);
    defer buf.deinit();
    const z = calcara.ZoneInput{ .name = "coffee maker", .source = "municipal", .hardness_ppm = 205, .hot = true, .evaporation = 3, .recurrence_days = 14, .appearance = "chalky white crust", .color = "white", .material = "stainless steel" };
    const card = calcara.analyzeZone(z);
    try calcara.renderReport(buf.writer(), &[_]calcara.ScaleCard{card});
    try std.testing.expect(std.mem.indexOf(u8, buf.items, "coffee maker") != null);
    try std.testing.expect(std.mem.indexOf(u8, buf.items, "soak removable part") != null);
    try std.testing.expect(std.mem.indexOf(u8, buf.items, "next review") != null);
}
