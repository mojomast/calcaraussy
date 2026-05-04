# Calcara

Calcara is a Zig terminal/TUI-style household descaling planner. It translates carbonate hardness, calcium/magnesium scale clues, deposit appearance, material limits, appliance-label restrictions, and recurrence timing into safe household scale cards.

The tournament slot was **Zig + TUI**, so the original mobile PWA concept is adapted into a local terminal workflow: enter key-value observations, then read a scale map with likelihood, differential diagnosis, acid/no-acid boundaries, and review cadence.

## Install / build

```bash
zig build
./zig-out/bin/calcara --help
```

## Test

```bash
zig build test --summary all
```

## Usage

Create a text file with one water-touching item per block:

```text
name=kettle
source=municipal
hardness_ppm=210
hot=true
evaporation=3
recurrence_days=12
appearance=chalky white crust
texture=powdery
color=white
material=stainless steel
flow_restriction=false

name=marble vanity faucet
source=municipal
hardness_ppm=180
hot=false
evaporation=1
recurrence_days=20
appearance=cloudy white ring
texture=powdery
color=white
material=natural stone plated finish
```

Run:

```bash
./zig-out/bin/calcara analyze household.txt
./zig-out/bin/calcara tui household.txt
./zig-out/bin/calcara sample > sample.txt
```

## What Calcara reports

- hardness band in ppm as CaCO3
- likely limescale vs soap scum, grease, biofilm, corrosion, or unknown deposit
- scale likelihood score
- action class: gentle acid allowed, label first, no acid, water test first, or professional review
- dwell/rinse reminder for safe removable parts
- next review interval based on recurrence
- conservative safety note

## Safety boundaries

Calcara does not certify drinking-water safety, prescribe water-softener purchases, open water heaters, modify plumbing, mix chemicals, or override product labels. It blocks acid recommendations for stone, uncertain plated finishes, aluminum-sensitive assemblies, cast iron, electrical risk, and label-restricted appliances.

## Architecture

- `src/lib.zig` — domain model, parser, hardness bands, deposit classifier, safety rules, report rendering, unit tests.
- `src/main.zig` — terminal command surface and TUI-style frame.
- `tests/test_integration.zig` — realistic sample analysis and output tests.
