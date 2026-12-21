# Checking launch and daily rollover

## Reproduced defect

When the last interval expired, the status item refreshed synchronously in response to a published date change. The observer could still see the previous end date and trigger another rollover while the first was in progress. A bounded observer probe on Apple M4 with Swift 6.4 emitted two start changes, reaching its safety limit of two nested callbacks. The same probe after the fix emitted one start change with nesting depth one. This counts calls and does not measure how long the UI hangs.

The store now guards the paired update and the controller reads committed state on the main run loop. The test suite checks synchronous re-entry, stored dates after relaunch, disabled repeat, future end dates, recovery after sleep and both daylight-saving changes.

```sh
swift test --disable-xctest --scratch-path "$(mktemp -d)"
bash scripts/profile.sh
```

## Instruments

Use full Xcode on a Mac with a GUI session. The [profiling app](../scripts/profile/main.swift) uses isolated preferences and the production controller. The [script](../scripts/profile.sh) launches it under Time Profiler. It times controller initialization, a process-local wake notification for an expired range and a menu refresh with the end set to the preceding midnight. It verifies that each update moves the end into the future. No clock changes, sleeping the host or user settings are needed. The controller interval excludes process startup. These simulated events are diagnostic checks.

For a before/after comparison, run both app versions on the same Mac and macOS build using Instruments with Hangs and Time Profiler. Compare cold launches, physical wake after an interval expires and a real midnight transition. Use the same hang detection threshold, repeat each condition and report observed durations separately from crash counts. Keep raw traces private.

## Voluntary feedback

[Share an observation](https://github.com/GeethanKE/Progress/issues/new?template=feedback.yml) only if comfortable posting publicly. Include the build and event type. Please omit personal labels, schedules, raw traces and screenshots. Summaries should count only reports with explicit consent and distinguish each version and event. The app collects no telemetry.
