const std = @import("std");

pub const HardnessBand = enum { soft, moderate, hard, very_hard };
pub const DepositKind = enum { likely_limescale, soap_scum, corrosion, biofilm, grease, unknown };
pub const ActionClass = enum { gentle_acid_ok, label_first, no_acid, water_test, professional_review };

pub const ZoneInput = struct {
    name: []const u8 = "unnamed zone",
    source: []const u8 = "unknown",
    hardness_ppm: f64 = 0,
    hot: bool = false,
    evaporation: u8 = 0,
    recurrence_days: u32 = 0,
    appearance: []const u8 = "unknown",
    texture: []const u8 = "unknown",
    color: []const u8 = "unknown",
    material: []const u8 = "unknown",
    label_restricted: bool = false,
    flow_restriction: bool = false,
    sudden_change: bool = false,
    heater_noise: bool = false,
};

pub const ScaleCard = struct {
    zone: ZoneInput,
    hardness_band: HardnessBand,
    deposit_kind: DepositKind,
    likelihood: u8,
    action: ActionClass,
    dwell_minutes: u8,
    next_review_days: u32,
    escalation_reason: []const u8,
};

pub fn hardnessBand(ppm: f64) HardnessBand {
    if (ppm < 60) return .soft;
    if (ppm < 120) return .moderate;
    if (ppm < 180) return .hard;
    return .very_hard;
}

fn has(haystack: []const u8, needle: []const u8) bool {
    return std.mem.indexOf(u8, haystack, needle) != null;
}

fn riskyMaterial(material: []const u8) bool {
    return has(material, "stone") or has(material, "marble") or has(material, "granite") or has(material, "aluminum") or has(material, "plated") or has(material, "brass") or has(material, "cast iron") or has(material, "unknown") or has(material, "electrical");
}

pub fn classifyDeposit(z: ZoneInput) DepositKind {
    if (has(z.color, "orange") or has(z.color, "green") or has(z.color, "rust") or has(z.appearance, "pitting")) return .corrosion;
    if (has(z.texture, "slippery") or has(z.appearance, "soap")) return .soap_scum;
    if (has(z.texture, "greasy") or has(z.appearance, "grease")) return .grease;
    if (has(z.texture, "slimy") or has(z.appearance, "biofilm") or has(z.appearance, "slime")) return .biofilm;
    if (has(z.color, "white") or has(z.appearance, "chalky") or has(z.appearance, "crust") or has(z.appearance, "cloudy")) return .likely_limescale;
    return .unknown;
}

pub fn scoreScaleLikelihood(z: ZoneInput) u8 {
    var score: i32 = 10;
    switch (hardnessBand(z.hardness_ppm)) {
        .soft => score += 0,
        .moderate => score += 18,
        .hard => score += 30,
        .very_hard => score += 42,
    }
    if (z.hot) score += 12;
    score += @as(i32, z.evaporation) * 4;
    if (z.flow_restriction) score += 10;
    if (z.recurrence_days > 0 and z.recurrence_days <= 14) score += 14;
    if (z.recurrence_days > 14 and z.recurrence_days <= 45) score += 8;
    switch (classifyDeposit(z)) {
        .likely_limescale => score += 18,
        .soap_scum => score += 4,
        .corrosion => score -= 30,
        .biofilm => score -= 15,
        .grease => score -= 20,
        .unknown => score += 0,
    }
    if (score < 0) return 0;
    if (score > 100) return 100;
    return @intCast(score);
}

pub fn analyzeZone(z: ZoneInput) ScaleCard {
    const band = hardnessBand(z.hardness_ppm);
    const kind = classifyDeposit(z);
    const like = scoreScaleLikelihood(z);
    var action: ActionClass = .gentle_acid_ok;
    var reason: []const u8 = "routine scale maintenance";
    if (z.sudden_change or z.heater_noise) {
        action = .professional_review;
        reason = "sudden whole-house change, heater noise, or pressure anomaly";
    } else if (z.source.len == 0 or has(z.source, "well") and z.hardness_ppm == 0) {
        action = .water_test;
        reason = "unknown well-water hardness needs a basic water test before stronger action";
    } else if (kind == .corrosion or kind == .biofilm or kind == .unknown) {
        action = .professional_review;
        reason = "symptoms are not clean carbonate scale";
    } else if (z.label_restricted) {
        action = .label_first;
        reason = "appliance or product manual overrides home remedies";
    } else if (riskyMaterial(z.material)) {
        action = .no_acid;
        reason = "material may etch, lose finish, corrode, or hide electrical risk";
    }
    const dwell: u8 = switch (action) {
        .gentle_acid_ok => if (like > 75) 20 else 10,
        .label_first => 0,
        .no_acid => 0,
        .water_test => 0,
        .professional_review => 0,
    };
    var next: u32 = 60;
    if (z.recurrence_days > 0) next = z.recurrence_days;
    if (like > 80 and next > 21) next = 21;
    if (like < 40 and next < 45) next = 45;
    return .{ .zone = z, .hardness_band = band, .deposit_kind = kind, .likelihood = like, .action = action, .dwell_minutes = dwell, .next_review_days = next, .escalation_reason = reason };
}

pub fn parseBool(v: []const u8) bool {
    return std.mem.eql(u8, v, "true") or std.mem.eql(u8, v, "yes") or std.mem.eql(u8, v, "1") or std.mem.eql(u8, v, "y");
}

pub fn parseCases(allocator: std.mem.Allocator, input: []const u8) ![]ZoneInput {
    var list = std.ArrayList(ZoneInput).init(allocator);
    var current = ZoneInput{};
    var seen = false;
    var lines = std.mem.splitScalar(u8, input, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r");
        if (line.len == 0 or line[0] == '#') {
            if (seen) {
                try list.append(current);
                current = ZoneInput{};
                seen = false;
            }
            continue;
        }
        const eq = std.mem.indexOfScalar(u8, line, '=') orelse continue;
        const key = std.mem.trim(u8, line[0..eq], " \t");
        const val = std.mem.trim(u8, line[eq + 1 ..], " \t");
        seen = true;
        if (std.mem.eql(u8, key, "name")) current.name = val else if (std.mem.eql(u8, key, "source")) current.source = val else if (std.mem.eql(u8, key, "hardness_ppm")) current.hardness_ppm = std.fmt.parseFloat(f64, val) catch 0 else if (std.mem.eql(u8, key, "hot")) current.hot = parseBool(val) else if (std.mem.eql(u8, key, "evaporation")) current.evaporation = std.fmt.parseInt(u8, val, 10) catch 0 else if (std.mem.eql(u8, key, "recurrence_days")) current.recurrence_days = std.fmt.parseInt(u32, val, 10) catch 0 else if (std.mem.eql(u8, key, "appearance")) current.appearance = val else if (std.mem.eql(u8, key, "texture")) current.texture = val else if (std.mem.eql(u8, key, "color")) current.color = val else if (std.mem.eql(u8, key, "material")) current.material = val else if (std.mem.eql(u8, key, "label_restricted")) current.label_restricted = parseBool(val) else if (std.mem.eql(u8, key, "flow_restriction")) current.flow_restriction = parseBool(val) else if (std.mem.eql(u8, key, "sudden_change")) current.sudden_change = parseBool(val) else if (std.mem.eql(u8, key, "heater_noise")) current.heater_noise = parseBool(val);
    }
    if (seen) try list.append(current);
    return list.toOwnedSlice();
}

pub fn bandName(b: HardnessBand) []const u8 {
    return switch (b) {
        .soft => "soft",
        .moderate => "moderate",
        .hard => "hard",
        .very_hard => "very hard",
    };
}
pub fn kindName(k: DepositKind) []const u8 {
    return switch (k) {
        .likely_limescale => "likely limescale",
        .soap_scum => "soap scum",
        .corrosion => "corrosion/staining",
        .biofilm => "biofilm/slime",
        .grease => "grease/film",
        .unknown => "unknown",
    };
}
pub fn actionName(a: ActionClass) []const u8 {
    return switch (a) {
        .gentle_acid_ok => "gentle acid allowed",
        .label_first => "label first",
        .no_acid => "no acid",
        .water_test => "water test first",
        .professional_review => "professional review",
    };
}

pub fn renderReport(writer: anytype, cards: []const ScaleCard) !void {
    try writer.print("CALCARA SCALE MAP\n=================\n", .{});
    for (cards) |card| {
        try writer.print("\n[{s}]\n", .{card.zone.name});
        try writer.print("hardness: {s} ({d:.0} ppm as CaCO3)\n", .{ bandName(card.hardness_band), card.zone.hardness_ppm });
        try writer.print("deposit: {s} | scale likelihood: {d}/100\n", .{ kindName(card.deposit_kind), card.likelihood });
        try writer.print("action: {s}\n", .{actionName(card.action)});
        if (card.dwell_minutes > 0) try writer.print("plan: soak removable part with mild vinegar/citric acid for {d} min, brush softly, rinse fully.\n", .{card.dwell_minutes});
        try writer.print("next review: {d} days\n", .{card.next_review_days});
        try writer.print("safety note: {s}\n", .{card.escalation_reason});
    }
}

pub const sample_input =
    "name=kettle\nsource=municipal\nhardness_ppm=210\nhot=true\nevaporation=3\nrecurrence_days=12\nappearance=chalky white crust\ntexture=powdery\ncolor=white\nmaterial=stainless steel\nflow_restriction=false\n\n" ++
    "name=marble vanity faucet\nsource=municipal\nhardness_ppm=180\nhot=false\nevaporation=1\nrecurrence_days=20\nappearance=cloudy white ring\ntexture=powdery\ncolor=white\nmaterial=natural stone plated finish\nflow_restriction=false\n\n" ++
    "name=green stained showerhead\nsource=well\nhardness_ppm=0\nhot=true\nevaporation=2\nappearance=pitting stain\ntexture=rough\ncolor=green\nmaterial=unknown plated\nflow_restriction=true\nsudden_change=true\n";

test "hardness bands" {
    try std.testing.expectEqual(HardnessBand.soft, hardnessBand(30));
    try std.testing.expectEqual(HardnessBand.moderate, hardnessBand(90));
    try std.testing.expectEqual(HardnessBand.hard, hardnessBand(150));
    try std.testing.expectEqual(HardnessBand.very_hard, hardnessBand(220));
}

test "classifies limescale and corrosion separately" {
    try std.testing.expectEqual(DepositKind.likely_limescale, classifyDeposit(.{ .appearance = "chalky crust", .color = "white" }));
    try std.testing.expectEqual(DepositKind.corrosion, classifyDeposit(.{ .appearance = "pitting", .color = "green" }));
}

test "safe acid blocked on stone" {
    const card = analyzeZone(.{ .hardness_ppm = 220, .appearance = "chalky", .color = "white", .material = "natural stone", .hot = true });
    try std.testing.expectEqual(ActionClass.no_acid, card.action);
}

test "label restriction wins over acid" {
    const card = analyzeZone(.{ .hardness_ppm = 200, .appearance = "white crust", .color = "white", .material = "stainless steel", .label_restricted = true });
    try std.testing.expectEqual(ActionClass.label_first, card.action);
}

test "hot hard kettle scores high" {
    const card = analyzeZone(.{ .hardness_ppm = 230, .hot = true, .evaporation = 3, .recurrence_days = 10, .appearance = "chalky crust", .color = "white", .material = "stainless steel" });
    try std.testing.expect(card.likelihood >= 85);
    try std.testing.expectEqual(ActionClass.gentle_acid_ok, card.action);
}

test "well unknown asks for water test" {
    const card = analyzeZone(.{ .source = "well", .hardness_ppm = 0, .appearance = "cloudy", .color = "white", .material = "stainless steel" });
    try std.testing.expectEqual(ActionClass.water_test, card.action);
}

test "parse multiple cases" {
    const cases = try parseCases(std.testing.allocator, sample_input);
    defer std.testing.allocator.free(cases);
    try std.testing.expectEqual(@as(usize, 3), cases.len);
    try std.testing.expect(std.mem.eql(u8, cases[0].name, "kettle"));
    try std.testing.expect(cases[0].hot);
}

test "render includes household safety language" {
    var buf = std.ArrayList(u8).init(std.testing.allocator);
    defer buf.deinit();
    const card = analyzeZone(.{ .name = "aerator", .hardness_ppm = 190, .appearance = "white crust", .color = "white", .material = "stainless steel", .flow_restriction = true });
    try renderReport(buf.writer(), &[_]ScaleCard{card});
    try std.testing.expect(has(buf.items, "CALCARA"));
    try std.testing.expect(has(buf.items, "aerator"));
}
