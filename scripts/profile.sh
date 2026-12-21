#!/bin/bash
# Run from the repository root in an interactive macOS session with Xcode.
set -eu
out=$(mktemp -d "${TMPDIR:-/tmp}/progress-profile.XXXXXX")
echo "Local output directory $out"
swiftc -O -g Sources/Progress/{Formatters,IconRenderer,ProgressStore,SettingsView,SettingsWindowController,StatusItemController}.swift \
  scripts/profile/main.swift -o "$out/ProgressProbe"
xcrun xctrace record --template 'Time Profiler' --time-limit 12s \
  --output "$out/Progress.trace" --target-stdout "$out/measurements.txt" \
  --launch -- "$out/ProgressProbe"
xcrun xctrace export --input "$out/Progress.trace" --toc --output "$out/toc.xml"
grep -q 'time-profile' "$out/toc.xml"
for event in LaunchController SimulatedWake ExpiredMidnightRefresh; do
  grep "^PROBE $event " "$out/measurements.txt"
done
