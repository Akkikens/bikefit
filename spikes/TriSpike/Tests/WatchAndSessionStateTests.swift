import WorkoutKit
import XCTest
import BricklinePlanKit
@testable import TriSpike

/// A scheduler that stands in for the watch, so the send rules can be checked without one.
private final class FakeScheduler: WatchScheduling {
    var isSupported = true
    var authorization: WatchAuthorization = .authorized
    /// False models a watch that never takes the workout.
    var accepts = true
    var scheduled: [UUID: DateComponents] = [:]
    var requests = 0
    var scheduleCalls = 0

    func currentAuthorization() async -> WatchAuthorization { authorization }
    func requestAuthorization() async -> WatchAuthorization { requests += 1; return authorization }
    func scheduledPlanIDs() async -> Set<UUID> { Set(scheduled.keys) }
    func schedule(_ plan: WorkoutPlan, at date: DateComponents) async {
        scheduleCalls += 1
        if accepts { scheduled[plan.id] = date }
    }
    func removeScheduled(ids: Set<UUID>) async { for id in ids { scheduled[id] = nil } }
}

/// Send to watch only says "on your watch" when the schedule really holds the workout, and the session menu's
/// Mark done and Skip change the plan. No test traps: failures are assertions only.
@MainActor
final class WatchAndSessionStateTests: XCTestCase {
    private let cal = EngineBuilder.calendar()
    /// Monday 9 November 2026, 09:30.
    private var now: Date { cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 9, minute: 30)) ?? Date() }
    private func day(_ offset: Int) -> Date { cal.startOfDay(for: cal.addDays(offset, to: now)) }

    private func plan(_ seed: String = "a") -> WorkoutPlan {
        WorkoutPlan(.custom(SampleSessions.thresholdRun()), id: EngineBuilder.stableUUID(seed))
    }

    private func sender(_ scheduler: FakeScheduler) -> WatchSender {
        WatchSender(scheduler: scheduler, calendar: cal, clock: { [now] in now })
    }

    // MARK: Send to watch

    func testASendIsConfirmedOnlyWhenTheScheduleHoldsTheWorkout() async {
        let fake = FakeScheduler()
        let s = sender(fake)
        XCTAssertEqual(s.state(for: "k"), .idle)
        await s.send(key: "k", plans: [plan()], scheduledFor: day(2))
        XCTAssertEqual(s.state(for: "k"), .sent(day(2)))
        XCTAssertEqual(fake.scheduled[plan().id]?.day, 11)
        XCTAssertEqual(fake.scheduled[plan().id]?.hour, 6)
    }

    func testAWatchThatDoesNotTakeTheWorkoutIsReportedAsAFailure() async {
        let fake = FakeScheduler()
        fake.accepts = false
        let s = sender(fake)
        await s.send(key: "k", plans: [plan()], scheduledFor: day(0))
        XCTAssertEqual(s.state(for: "k"), .failed(WatchSendRules.notTaken))
    }

    func testNoPairedWatchOrNoPermissionNeverShowsSuccess() async {
        for (auth, message) in [(WatchAuthorization.notDetermined, WatchSendRules.notReachable),
                                (.denied, WatchSendRules.notAllowed), (.restricted, WatchSendRules.notAllowed)] {
            let fake = FakeScheduler()
            fake.authorization = auth
            let s = sender(fake)
            await s.send(key: "k", plans: [plan()], scheduledFor: day(0))
            XCTAssertEqual(s.state(for: "k"), .failed(message))
            XCTAssertEqual(fake.scheduleCalls, 0, "nothing is scheduled without permission")
        }
        let unsupported = FakeScheduler()
        unsupported.isSupported = false
        let s = sender(unsupported)
        await s.send(key: "k", plans: [plan()], scheduledFor: day(0))
        XCTAssertEqual(s.state(for: "k"), .failed(WatchSendRules.unsupported))
        XCTAssertEqual(unsupported.requests, 0)
        await s.send(key: "empty", plans: [], scheduledFor: day(0))
        XCTAssertEqual(s.state(for: "empty"), .failed(WatchSendRules.noPlan))
    }

    func testSendingTwiceLeavesOneCopyAndABrickNeedsBothParts() async {
        let fake = FakeScheduler()
        let s = sender(fake)
        await s.send(key: "k", plans: [plan("ride"), plan("run")], scheduledFor: day(1))
        await s.send(key: "k", plans: [plan("ride"), plan("run")], scheduledFor: day(1))
        XCTAssertEqual(fake.scheduled.count, 2)
        XCTAssertEqual(s.state(for: "k"), .sent(day(1)))
    }

    func testAfterARelaunchTheLabelComesBackFromTheScheduleWithoutAPrompt() async {
        let fake = FakeScheduler()
        fake.scheduled[plan().id] = DateComponents(day: 9)
        let s = sender(fake)
        await s.refresh(key: "k", planIDs: [plan().id], scheduledFor: day(0))
        XCTAssertEqual(s.state(for: "k"), .sent(day(0)))
        XCTAssertEqual(fake.requests, 0)
        // A session that is not on the schedule stays idle, and so does everything while access was never given.
        await s.refresh(key: "other", planIDs: [plan("x").id], scheduledFor: day(0))
        XCTAssertEqual(s.state(for: "other"), .idle)
        fake.authorization = .notDetermined
        let fresh = sender(fake)
        await fresh.refresh(key: "k", planIDs: [plan().id], scheduledFor: day(0))
        XCTAssertEqual(fresh.state(for: "k"), .idle)
    }

    func testDeleteEverythingTakesTheWorkoutsOffTheWatch() async {
        let fake = FakeScheduler()
        let s = sender(fake)
        await s.send(key: "k", plans: [plan()], scheduledFor: day(1))
        await s.removeEverythingFromWatch()
        XCTAssertTrue(fake.scheduled.isEmpty)
        XCTAssertEqual(s.state(for: "k"), .idle)
    }

    func testAWorkoutIsNeverScheduledInThePast() {
        // A later day: the morning of that day.
        let later = WatchSendRules.components(for: day(3), now: now, calendar: cal)
        XCTAssertEqual([later.day, later.hour, later.minute], [12, 6, 0])
        // Today after the morning time: the next minute.
        let today = WatchSendRules.components(for: day(0), now: now, calendar: cal)
        XCTAssertEqual([today.day, today.hour, today.minute], [9, 9, 31])
        // A day that has passed moves to today.
        let missed = WatchSendRules.components(for: day(-2), now: now, calendar: cal)
        XCTAssertEqual([missed.day, missed.hour, missed.minute], [9, 9, 31])
        XCTAssertEqual(WatchSendRules.day(for: day(-2), now: now, calendar: cal), day(0))
        // Race morning: the start time while it is still ahead.
        let race = WatchSendRules.components(for: day(0), preferredMinutes: 10 * 60 + 5, now: now, calendar: cal)
        XCTAssertEqual([race.hour, race.minute], [10, 5])
    }

    func testDayPhrases() {
        XCTAssertEqual(WatchSendRules.dayPhrase(day(0), now: now, calendar: cal), "today")
        XCTAssertEqual(WatchSendRules.dayPhrase(day(1), now: now, calendar: cal), "tomorrow")
        XCTAssertEqual(WatchSendRules.dayPhrase(day(3), now: now, calendar: cal), day(3).formatted(.dateTime.weekday(.wide)))
    }

    func testWatchCopyHasNoDashes() {
        for text in [WatchSendRules.unsupported, WatchSendRules.noPlan, WatchSendRules.notReachable, WatchSendRules.notAllowed, WatchSendRules.notTaken] {
            XCTAssertFalse(text.contains("\u{2013}") || text.contains("\u{2014}"), text)
        }
    }

    // MARK: Skip and done in the plan

    private func setup() -> SetupData {
        var d = SetupData()
        d.raceChoice = .olympic
        d.raceDate = day(83)
        d.hoursPerWeek = 7
        return d
    }

    func testASkippedSessionShowsSkippedAndADoneOneWins() throws {
        let d = setup()
        let base = EngineBuilder.build(setup: d, planStart: day(0), today: day(0), completions: [:], calendar: cal)
        let first = try XCTUnwrap(base.week.flatMap(\.sessions).first)
        let id = try XCTUnwrap(first.engineID)
        XCTAssertEqual(first.state, .planned)

        let skipped = EngineBuilder.build(setup: d, planStart: day(0), today: day(0), completions: [:], skipped: [id], calendar: cal)
        XCTAssertEqual(skipped.week.flatMap(\.sessions).first { $0.engineID == id }?.state, .skipped)
        XCTAssertEqual(skipped.week.flatMap(\.sessions).filter { $0.state == .skipped }.count, 1)

        let record = CompletionRecord(sessionID: id, minutes: 20, date: day(0), sport: first.sport.rawValue, level: 2, endedEarly: true, markedByHand: false)
        let both = EngineBuilder.build(setup: d, planStart: day(0), today: day(0), completions: [id: record], skipped: [id], calendar: cal)
        let done = try XCTUnwrap(both.week.flatMap(\.sessions).first { $0.engineID == id })
        XCTAssertEqual(done.state, .done)
        XCTAssertEqual(done.doneMinutes, 20)
        XCTAssertTrue(done.endedEarly)
        XCTAssertFalse(done.markedByHand)
    }

    func testASkippedSessionIsNotEasedWithTheRestOfTheWeek() throws {
        let d = setup()
        let base = EngineBuilder.build(setup: d, planStart: day(0), today: day(0), completions: [:], calendar: cal)
        let weekPlan = try XCTUnwrap(base.weekPlan)
        let c = weekPlan.resolvedCalendar(cal)
        let index = try XCTUnwrap(weekPlan.weekIndex(containing: day(0), calendar: c))
        let key = EaseStore.weekKey(weekPlan.weeks[index].startDate, calendar: c)
        let id = try XCTUnwrap(base.week.flatMap(\.sessions).first?.engineID)
        let eased = EngineBuilder.build(setup: d, planStart: day(0), today: day(0), completions: [:], easedWeeks: [key], skipped: [id], calendar: cal)
        let session = try XCTUnwrap(eased.week.flatMap(\.sessions).first { $0.engineID == id })
        XCTAssertEqual(session.state, .skipped)
        XCTAssertNil(session.reason, "a skipped session carries no eased note")
    }

    func testOlderCompletionRecordsStillDecode() throws {
        let old = #"[{"sessionID":"a","minutes":30,"date":0,"sport":"run","level":2}]"#
        let list = try JSONDecoder().decode([CompletionRecord].self, from: Data(old.utf8))
        XCTAssertEqual(list.first?.minutes, 30)
        XCTAssertNil(list.first?.endedEarly)
        XCTAssertNil(list.first?.markedByHand)
    }

    func testTheAdapterMarksSkipsUndoesAndCreditsAnyWeek() throws {
        let adapter = EngineAdapter.shared
        let savedSetup = UserSetup.shared.data
        defer {
            adapter.clearCompletions()
            UserSetup.shared.data = savedSetup
        }
        var d = setup()
        d.raceDate = cal.addDays(83, to: Demo.today)
        d.hasOnboarded = true
        UserSetup.shared.data = d
        adapter.clearCompletions()

        let first = try XCTUnwrap(adapter.model.week.flatMap(\.sessions).first { $0.state == .planned })
        adapter.skip(first)
        XCTAssertEqual(adapter.current(first).state, .skipped)
        adapter.unskip(first)
        XCTAssertEqual(adapter.current(first).state, .planned)

        adapter.recordCompletion(of: first, minutes: first.minutes, markedByHand: true)
        XCTAssertEqual(adapter.current(first).state, .done)
        XCTAssertTrue(adapter.current(first).markedByHand)
        adapter.skip(first)
        XCTAssertEqual(adapter.current(first).state, .done, "a finished session cannot be skipped")
        adapter.removeCompletion(of: first)
        XCTAssertEqual(adapter.current(first).state, .planned)

        // Marking a skipped session done takes the skip away.
        adapter.skip(first)
        adapter.recordCompletion(of: first, minutes: 10)
        XCTAssertFalse(adapter.skipped.contains(first.engineID ?? ""))

        // A session outside the week on screen is still credited (the week can roll over while the player runs).
        let weekIDs = Set(adapter.model.week.flatMap(\.sessions).compactMap(\.engineID))
        let later = try XCTUnwrap(adapter.model.engineSessions.values.first { !weekIDs.contains($0.id) })
        XCTAssertTrue(adapter.recordCompletion(engineID: later.id, minutes: 33, endedEarly: true))
        XCTAssertEqual(adapter.completions[later.id]?.minutes, 33)
        XCTAssertEqual(adapter.completions[later.id]?.endedEarly, true)
        XCTAssertEqual(adapter.completions[later.id]?.date, later.scheduledDate)
        XCTAssertFalse(adapter.recordCompletion(engineID: "no such session", minutes: 5))
    }
}
