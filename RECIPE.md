# Zig Build Recipe

## Step 1: Scaffold
```bash
cp -r ~/builds/templates/zig/* ~/builds/<NAME>/
cd ~/builds/<NAME>
# Replace calcara in build.zig, build.zig.zon, src/main.zig, tests/test_main.zig
```

## Step 2: Core Module
- Implement logic in `src/root.zig` (library code) or `src/main.zig` (CLI)
- Use `std` only; avoid external packages unless spec requires

## Step 3: CLI
- `src/main.zig` parses `std.process.args`
- Print usage to stderr, return `error` union for failures

## Step 4: Tests
- `zig build test` runs all tests
- Inline tests in source files with `test "description" { ... }`
- Add integration tests in `tests/` using `std.testing`
- Aim for 10+ tests minimum

## Step 5: Build & Verify
```bash
zig build             # builds to zig-out/bin/<NAME>
zig build run         # run the binary
zig build test        # run tests
./zig-out/bin/<NAME> --help
```

## Step 6: README + .gitignore
- Write README.md with install, usage, test commands
- Ensure .gitignore ignores `zig-out/`, `.zig-cache/`, `build-*/`
