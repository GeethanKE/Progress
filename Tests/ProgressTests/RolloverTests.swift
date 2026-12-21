import Combine
import Foundation
import Testing
@testable import Progress

struct RolloverTests {
    private func isolated(_ body: (ProgressStore, UserDefaults, Calendar) -> Void) {
        let suite = "ProgressTests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Chicago")!
        let store = ProgressStore(defaults: defaults)
        store.startDate = cal.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 9))!
        store.endDate = cal.date(byAdding: .hour, value: 8, to: store.startDate)!
        body(store, defaults, cal)
    }

    @Test func synchronousObserversCannotNestRollover() {
        isolated { store, defaults, cal in
            let initial = store.endDate
            var starts = 0
            var ends = 0
            let start = store.$startDate.dropFirst().sink { _ in
                starts += 1
                // Bound the probe so a regression fails without overflowing the stack.
                if starts == 1 { store.rollForwardIfNeeded(now: initial, calendar: cal) }
            }
            let end = store.$endDate.dropFirst().sink { _ in
                ends += 1
                if ends == 1 { store.rollForwardIfNeeded(now: initial, calendar: cal) }
            }
            withExtendedLifetime((start, end)) {
                store.rollForwardIfNeeded(now: initial, calendar: cal)
                store.rollForwardIfNeeded(now: initial, calendar: cal)
            }
            #expect(starts == 1)
            #expect(ends == 1)
            #expect(store.endDate == cal.date(byAdding: .day, value: 1, to: initial))
            let restored = ProgressStore(defaults: defaults)
            #expect(restored.startDate == store.startDate)
            #expect(restored.endDate == store.endDate)
        }
    }

    @Test func inactiveRangesStayFixed() {
        isolated { store, _, cal in
            let end = store.endDate
            store.rollForwardIfNeeded(now: end.addingTimeInterval(-1), calendar: cal)
            #expect(store.endDate == end)
            store.repeatDaily = false
            store.rollForwardIfNeeded(now: end.addingTimeInterval(86_400), calendar: cal)
            #expect(store.endDate == end)
        }
    }

    @Test func wakeKeepsLocalTimeAcrossSpringForward() {
        isolated { store, _, cal in
            let wake = cal.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 12))!
            store.rollForwardIfNeeded(now: wake, calendar: cal)
            #expect(cal.isDate(store.startDate, inSameDayAs: wake))
            #expect(cal.component(.hour, from: store.startDate) == 9)
            #expect(cal.component(.hour, from: store.endDate) == 17)
        }
    }

    @Test func nextMidnightCoversTheLongAutumnDay() {
        isolated { store, _, cal in
            let now = cal.date(from: DateComponents(year: 2026, month: 11, day: 1))!
            store.startDate = cal.date(byAdding: .day, value: -1, to: now)!
            store.endDate = now
            store.rollForwardIfNeeded(now: now, calendar: cal)
            #expect(store.startDate == now)
            #expect(store.endDate.timeIntervalSince(now) == 25 * 3600)
        }
    }

    @Test func nextDayCanRollAfterAnEarlierRefresh() {
        isolated { store, _, cal in
            let first = store.endDate
            store.rollForwardIfNeeded(now: first, calendar: cal)
            store.rollForwardIfNeeded(now: store.endDate, calendar: cal)
            #expect(store.endDate == cal.date(byAdding: .day, value: 2, to: first))
        }
    }
}
