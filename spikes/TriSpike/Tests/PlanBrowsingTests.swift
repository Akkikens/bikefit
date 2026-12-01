import HealthKit
import XCTest
import BricklinePlanKit
@testable import TriSpike

/// Workouts in Health that settle a session, "Did you do this?" for yesterday, and browsing weeks.
/// Made up dates and workouts only. Failures are assertions only.
@MainActor
final class PlanBrowsingTests: XCTestCase {
    private let cal = EngineBuilder.calendar()

    /// Monday 9 November 2026, midday.
    private var monday: Date { cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 12)) ?? Date() }
    private func day(_ offset: Int) -> Date { cal.startOfDay(for: cal.addDays(offset, to: monday)) }

    private func setup() -> SetupData {
        var d = SetupData()
        d.raceChoice = .olympic
        d.raceDate = day(83)
        d.experience = .firstTimer
        d.hoursPerWeek = 7
        return d
    }

    private func model(today offset: Int = 0, completions: [String: CompletionRecord] = [:], skipped: Set<String> = []) -> EngineModel {
        EngineBuilder.build(setup: setup(), planStart: day(0), today: day(offset), completions: completions, skipped: skipped, calendar: cal)
    }

    private func record(_ s: TriSpike.Session) -> CompletionRecord {
        CompletionRecord(sessionID: s.engineID ?? "", minutes: s.minutes, date: s.scheduledDate ?? day(0), sport: s.sport.rawValue, level: 2)
    }

    // MARK: Matching workouts

    private func candidate(_ id: String, _ sport: TriSpike.Sport, day offset: Int, minutes: Int = 40) -> WorkoutMatch.Candidate {
        .init(id: id, sport: sport, date: day(offset), plannedMinutes: minutes)
    }

    private func workout(_ sport: TriSpike.Sport?, day offset: Int, minutes: Double, hour: Int = 7, id: String? = nil) -> HealthWorkout {
        HealthWorkout(sport: sport, start: day(offset).addingTimeInterval(Double(hour) * 3600), seconds: minutes * 60, sessionID: id)
    }

    func testAWorkoutOfTheRightSportAndDaySettlesTheSession() {
        let found = WorkoutMatch.matches(sessions: [candidate("a", .run, day: 1)], workouts: [workout(.run, day: 1, minutes: 38)], calendar: cal)
        XCTAssertEqual(found, [WorkoutMatch.Match(sessionID: "a", minutes: 38)])
    }

    func testTheWrongSportOrTheWrongDayDoesNotCount() {
        let sessions = [candidate("a", .run, day: 1)]
        XCTAssertTrue(WorkoutMatch.matches(sessions: sessions, workouts: [workout(.bike, day: 1, minutes: 60)], calendar: cal).isEmpty)
        XCTAssertTrue(WorkoutMatch.matches(sessions: sessions, workouts: [workout(.run, day: 2, minutes: 60)], calendar: cal).isEmpty)
        XCTAssertTrue(WorkoutMatch.matches(sessions: sessions, workouts: [workout(.run, day: 0, minutes: 60, hour: 23)], calendar: cal).isEmpty)
        XCTAssertTrue(WorkoutMatch.matches(sessions: sessions, workouts: [workout(nil, day: 1, minutes: 60)], calendar: cal).isEmpty, "a walk is not a run")
    }

    func testAShortWorkoutIsNotTheSession() {
        let long = [candidate("a", .run, day: 1, minutes: 90)]
        XCTAssertTrue(WorkoutMatch.matches(sessions: long, workouts: [workout(.run, day: 1, minutes: 44)], calendar: cal).isEmpty, "under half the plan")
        XCTAssertEqual(WorkoutMatch.matches(sessions: long, workouts: [workout(.run, day: 1, minutes: 45)], calendar: cal).count, 1)
        let short = [candidate("b", .run, day: 1, minutes: 12)]
        XCTAssertTrue(WorkoutMatch.matches(sessions: short, workouts: [workout(.run, day: 1, minutes: 9)], calendar: cal).isEmpty, "under ten minutes")
        XCTAssertEqual(WorkoutMatch.matches(sessions: short, workouts: [workout(.run, day: 1, minutes: 10)], calendar: cal).count, 1)
    }

    func testTheLongestFittingWorkoutIsUsedAndEachWorkoutOnlyOnce() {
        let two = [candidate("a", .run, day: 1, minutes: 30), candidate("b", .run, day: 1, minutes: 30)]
        let one = WorkoutMatch.matches(sessions: two, workouts: [workout(.run, day: 1, minutes: 30)], calendar: cal)
        XCTAssertEqual(one, [WorkoutMatch.Match(sessionID: "a", minutes: 30)], "one workout settles one session")
        let both = WorkoutMatch.matches(sessions: two, workouts: [workout(.run, day: 1, minutes: 20), workout(.run, day: 1, minutes: 33, hour: 18)], calendar: cal)
        XCTAssertEqual(both, [WorkoutMatch.Match(sessionID: "a", minutes: 33), WorkoutMatch.Match(sessionID: "b", minutes: 20)])
    }

    func testAWorkoutThePlayerLabelledSettlesItsOwnSessionOnly() {
        let sessions = [candidate("brick", .bike, day: 5, minutes: 60), candidate("other", .run, day: 6, minutes: 20)]
        // Both legs of a brick carry the session's id, and add up. Saved late on the wrong day, it is still that session.
        let legs = [workout(.bike, day: 6, minutes: 40, id: "brick"), workout(.run, day: 6, minutes: 15, hour: 8, id: "brick")]
        XCTAssertEqual(WorkoutMatch.matches(sessions: sessions, workouts: legs, calendar: cal), [WorkoutMatch.Match(sessionID: "brick", minutes: 55)],
                       "the run leg does not also settle the next day's run")
        // A label for a session that is not waiting never stands in for another one.
        XCTAssertTrue(WorkoutMatch.matches(sessions: [candidate("other", .run, day: 6, minutes: 20)],
                                           workouts: [workout(.run, day: 6, minutes: 30, id: "gone")], calendar: cal).isEmpty)
        // Under a minute is an accidental start, as in the player.
        XCTAssertTrue(WorkoutMatch.matches(sessions: sessions, workouts: [workout(.bike, day: 5, minutes: 0.5, id: "brick")], calendar: cal).isEmpty)
    }

    func testHealthActivityTypesMapToThePlansSports() {
        XCTAssertEqual(HealthWorkoutReader.sport(.swimming), .swim)
        XCTAssertEqual(HealthWorkoutReader.sport(.cycling), .bike)
        XCTAssertEqual(HealthWorkoutReader.sport(.running), .run)
        XCTAssertNil(HealthWorkoutReader.sport(.walking))
        XCTAssertNil(HealthWorkoutReader.sport(.traditionalStrengthTraining))
    }

    // MARK: Yesterday

    /// The first day offset in the first two weeks whose day before has a session.
    private func offsetAfterASession() -> Int? {
        (1...13).first { !model(today: $0).yesterday.isEmpty }
    }

    func testYesterdayIsEmptyOnTheDayThePlanStarts() {
        XCTAssertTrue(model(today: 0).yesterday.isEmpty, "the day before the plan started has nothing to ask about")
    }

    func testYesterdayHoldsTheSessionsOfTheDayBeforeEvenAcrossTheWeek() throws {
        let offset = try XCTUnwrap(offsetAfterASession())
        let m = model(today: offset)
        XCTAssertTrue(m.yesterday.allSatisfy { $0.scheduledDate.map { cal.isDate($0, inSameDayAs: day(offset - 1)) } ?? false })
        // Monday of week two: yesterday is the Sunday of week one, which is not in the week on screen.
        let second = model(today: 7)
        let sunday = EngineBuilder.weekPage(second, offset: -1)?.days.last
        XCTAssertEqual(second.yesterday.map(\.engineID), sunday?.sessions.map(\.engineID))
        XCTAssertFalse(second.week.flatMap(\.sessions).contains { s in second.yesterday.contains { $0.engineID == s.engineID } })
    }

    func testDidYouDoThisAsksOnlyAboutAnOpenSession() throws {
        let offset = try XCTUnwrap(offsetAfterASession())
        let open = model(today: offset)
        let asked = try XCTUnwrap(YesterdayPrompt.session(in: open.yesterday))
        XCTAssertEqual(asked.state, .planned)

        var done: [String: CompletionRecord] = [:]
        for s in open.yesterday { done[s.engineID ?? ""] = record(s) }
        XCTAssertNil(YesterdayPrompt.session(in: model(today: offset, completions: done).yesterday), "done needs no question")

        let skipped = Set(open.yesterday.compactMap(\.engineID))
        XCTAssertNil(YesterdayPrompt.session(in: model(today: offset, skipped: skipped).yesterday), "skipped needs no question")
        XCTAssertNil(YesterdayPrompt.session(in: []))
        for text in [YesterdayPrompt.question, YesterdayPrompt.yes, YesterdayPrompt.no] {
            XCTAssertFalse(text.contains("\u{2013}") || text.contains("\u{2014}"))
        }
    }

    // MARK: Browsing weeks

    func testThisWeekIsTheWeekTheModelAlreadyHas() throws {
        let m = model(today: 2)
        let page = try XCTUnwrap(EngineBuilder.weekPage(m, offset: 0))
        XCTAssertEqual(page.days.flatMap(\.sessions).map(\.engineID), m.week.flatMap(\.sessions).map(\.engineID))
        XCTAssertEqual(page.title, "Week 1 of 12")
        XCTAssertFalse(page.canGoBack, "nothing before the first week")
        XCTAssertTrue(page.canGoForward)
        XCTAssertNil(EngineBuilder.weekPage(m, offset: -1))
    }

    func testALaterWeekShowsItsOwnSevenDaysAndSessions() throws {
        let m = model(today: 2)
        let next = try XCTUnwrap(EngineBuilder.weekPage(m, offset: 1))
        XCTAssertEqual(next.title, "Week 2 of 12")
        XCTAssertEqual(next.days.count, 7)
        XCTAssertEqual(next.days.first?.date, day(7))
        XCTAssertEqual(next.days.last?.date, day(13))
        XCTAssertFalse(next.days.contains { $0.isToday })
        XCTAssertTrue(next.canGoBack)
        let planned = m.plan?.weeks[1].sessions.map(\.id).sorted()
        XCTAssertEqual(next.days.flatMap(\.sessions).compactMap(\.engineID).sorted(), planned, "the engine's sessions for that week")
        XCTAssertTrue(next.days.flatMap(\.sessions).allSatisfy { $0.state == .planned })
        XCTAssertFalse(next.range.isEmpty)
        XCTAssertFalse(next.range.contains("\u{2013}") || next.range.contains("\u{2014}"))
    }

    func testTheLastWeekIsTheEndAndEveryWeekInBetweenExists() throws {
        let m = model(today: 2)
        for offset in 0...11 { XCTAssertNotNil(EngineBuilder.weekPage(m, offset: offset), "week \(offset + 1)") }
        let last = try XCTUnwrap(EngineBuilder.weekPage(m, offset: 11))
        XCTAssertEqual(last.title, "Week 12 of 12")
        XCTAssertFalse(last.canGoForward)
        XCTAssertNil(EngineBuilder.weekPage(m, offset: 12))
    }

    func testAnEarlierWeekKeepsWhatWasDoneAndSkipped() throws {
        let first = model(today: 2).week.flatMap(\.sessions)
        let done = try XCTUnwrap(first.first)
        let skip = try XCTUnwrap(first.last?.engineID)
        let later = model(today: 9, completions: [done.engineID ?? "": record(done)], skipped: [skip])
        let back = try XCTUnwrap(EngineBuilder.weekPage(later, offset: -1))
        XCTAssertEqual(back.title, "Week 1 of 12")
        XCTAssertEqual(back.days.flatMap(\.sessions).first { $0.engineID == done.engineID }?.state, .done)
        if skip != done.engineID {
            XCTAssertEqual(back.days.flatMap(\.sessions).first { $0.engineID == skip }?.state, .skipped)
        }
    }

    func testWeekWordsAreRelativeToThisWeek() {
        XCTAssertEqual(WeekBrowse.relativeLabel(offset: 0), "This week")
        XCTAssertEqual(WeekBrowse.relativeLabel(offset: 1), "Next week")
        XCTAssertEqual(WeekBrowse.relativeLabel(offset: 4), "In 4 weeks")
        XCTAssertEqual(WeekBrowse.relativeLabel(offset: -1), "Last week")
        XCTAssertEqual(WeekBrowse.relativeLabel(offset: -3), "3 weeks ago")
        XCTAssertEqual(WeekBrowse.rangeLabel(nil, day(1)), "")
    }

    // MARK: The saved plan

    private struct FixedWorkouts: WorkoutReading {
        var list: [HealthWorkout]
        func workouts(from start: Date, to end: Date) async -> [HealthWorkout] { list.filter { $0.start >= start && $0.start <= end } }
    }

    /// Through the shared adapter, the way Today runs it: a workout marks the session done, and a session the
    /// athlete then takes back is not marked again by the same workout.
    func testAHealthWorkoutMarksTheSessionDoneOnceAndRespectsNotDoneAfterAll() async throws {
        defer { DataEraser.eraseAll() }
        DataEraser.eraseAll()
        let realCal = EngineBuilder.calendar()
        var d = SetupData()
        d.hasOnboarded = true
        d.raceChoice = .olympic
        d.raceDate = realCal.addDays(70, to: Demo.today)
        d.hoursPerWeek = 7
        UserSetup.shared.data = d
        UserDefaults.standard.set(realCal.addDays(-10, to: Demo.today), forKey: "brickline.demo.planStart")

        let adapter = EngineAdapter.shared
        let m = adapter.model
        let open = (m.week.flatMap(\.sessions) + m.yesterday).filter { s in
            s.state == .planned && (s.scheduledDate.map { realCal.startOfDay(for: $0) <= m.today } ?? false)
        }
        // A week that begins with rest days and has nothing yet has nothing to match. The rules are covered above.
        guard let target = open.first, let date = target.scheduledDate else {
            let none = await HealthMatchCoordinator.run(reader: FixedWorkouts(list: []), adapter: adapter)
            XCTAssertEqual(none, 0)
            return
        }
        let found = HealthWorkout(sport: target.sport, start: realCal.startOfDay(for: date).addingTimeInterval(60),
                                  seconds: Double(target.minutes) * 60)
        let reader = FixedWorkouts(list: [found])

        let marked = await HealthMatchCoordinator.run(reader: reader, adapter: adapter, now: Date().addingTimeInterval(86_400))
        XCTAssertEqual(marked, 1)
        let after = adapter.current(target)
        XCTAssertEqual(after.state, .done)
        XCTAssertTrue(after.matchedFromHealth)
        XCTAssertFalse(after.markedByHand)
        XCTAssertEqual(after.doneMinutes, target.minutes)

        adapter.removeCompletion(of: after)
        XCTAssertEqual(adapter.current(target).state, .planned)
        let again = await HealthMatchCoordinator.run(reader: reader, adapter: adapter, now: Date().addingTimeInterval(86_400))
        XCTAssertEqual(again, 0, "the same workout does not mark it done a second time")
        XCTAssertEqual(adapter.current(target).state, .planned)
    }

    /// The phone player's own workout stays in Health after "Not done after all". It must not undo the take back.
    func testASessionMarkedByHandAndTakenBackIsNotMarkedAgainByItsWorkout() async throws {
        defer { DataEraser.eraseAll() }
        DataEraser.eraseAll()
        let realCal = EngineBuilder.calendar()
        var d = SetupData()
        d.hasOnboarded = true
        d.raceChoice = .olympic
        d.raceDate = realCal.addDays(70, to: Demo.today)
        UserSetup.shared.data = d
        UserDefaults.standard.set(realCal.addDays(-10, to: Demo.today), forKey: "brickline.demo.planStart")
        let adapter = EngineAdapter.shared
        let m = adapter.model
        guard let target = (m.week.flatMap(\.sessions) + m.yesterday).first(where: { s in
            s.state == .planned && (s.scheduledDate.map { realCal.startOfDay(for: $0) <= m.today } ?? false)
        }), let id = target.engineID else { return }

        adapter.recordCompletion(of: target, minutes: 30)
        adapter.removeCompletion(of: adapter.current(target))
        let labelled = HealthWorkout(sport: target.sport, start: Date().addingTimeInterval(-3600), seconds: 1800, sessionID: id)
        let marked = await HealthMatchCoordinator.run(reader: FixedWorkouts(list: [labelled]), adapter: adapter)
        XCTAssertEqual(marked, 0)
        XCTAssertEqual(adapter.current(target).state, .planned)
    }
}
