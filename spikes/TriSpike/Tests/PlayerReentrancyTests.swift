import XCTest
@testable import TriSpike

/// The phone player's waits on the system: the notification prompt, each notification request and the save to Health.
/// Each test lets another tap land in the middle of one of those waits and checks what is left afterwards.
/// No audio, no Live Activity, no Health and no real notifications are used. Failures are assertions only.
@MainActor
final class PlayerReentrancyTests: XCTestCase {
    /// Stands in for the notification center. `onAdd` runs after a request is handed over and before it lands,
    /// which is exactly where a pause, skip or stop can slip in.
    private final class FakeScheduler: BoundaryScheduling {
        var allowed = true
        var pending: [String] = []
        var titles: [String: String] = [:]
        var added: [String] = []
        var onAuthorize: (() async -> Void)?
        var onAdd: ((String) async -> Void)?

        func requestAuthorization() async -> Bool {
            let hook = onAuthorize
            onAuthorize = nil
            await hook?()
            return allowed
        }

        func add(id: String, title: String, body: String, after seconds: TimeInterval) async {
            added.append(id)
            let hook = onAdd
            onAdd = nil
            await hook?(id)
            pending.append(id)
            titles[id] = title
        }

        func remove(ids: [String]) { pending.removeAll { ids.contains($0) } }
        func pendingIDs() async -> [String] { pending }
    }

    private var time = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var scheduler = FakeScheduler()
    private var saved: [PhonePlayer.FinishedSession] = []
    private var saverAnswer = true
    private var duringSave: (() async -> Void)?
    private var player: PhonePlayer!

    override func setUp() async throws {
        time = Date(timeIntervalSinceReferenceDate: 800_000_000)
        scheduler = FakeScheduler()
        saved = []
        saverAnswer = true
        duringSave = nil
        player = PhonePlayer(
            scheduler: scheduler,
            saver: { [unowned self] finished in
                self.saved.append(finished)
                let hook = self.duringSave
                self.duringSave = nil
                await hook?()
                return self.saverAnswer
            },
            systemEffects: false,
            clock: { [unowned self] in self.time })
    }

    override func tearDown() async throws {
        if player.isRunning { await player.stop(save: false) }
        player = nil
    }

    private func steps(_ count: Int, sport: Sport = .run, prefix: String = "Step") -> [PhonePlayer.Step] {
        (0..<count).map { PhonePlayer.Step(name: "\(prefix) \($0 + 1)", seconds: 600, sport: sport) }
    }

    private func start(_ name: String = "First", _ list: [PhonePlayer.Step]? = nil) async {
        await player.start(name: name, sport: .run, steps: list ?? steps(3), engineID: "id-\(name)")
    }

    /// The scheduling run a notification id belongs to: "trispike.boundary.<run>.<step>".
    private func run(of id: String) -> String { id.split(separator: ".").dropLast().joined(separator: ".") }

    // MARK: Scheduling

    func testAStartSchedulesOneNotificationPerBoundaryAndAStopTakesThemAllBack() async {
        await start()
        XCTAssertEqual(scheduler.pending.count, 3)
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Step 2", "Step 3", "Session complete"])
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    func testNothingIsScheduledWhenNotificationsAreRefused() async {
        scheduler.allowed = false
        await start()
        XCTAssertTrue(scheduler.added.isEmpty)
        XCTAssertTrue(player.isRunning, "the session runs either way")
    }

    func testAPauseWhileARequestIsOnItsWayLeavesNothingPending() async {
        scheduler.onAdd = { [unowned self] _ in self.player.pause() }
        await start()
        XCTAssertTrue(player.isPaused)
        XCTAssertEqual(scheduler.added.count, 1, "the run stood down after the request that was already on its way")
        XCTAssertTrue(scheduler.pending.isEmpty, "the late request was taken back")
    }

    func testAStopWhileARequestIsOnItsWayLeavesNothingPending() async {
        scheduler.onAdd = { [unowned self] _ in await self.player.stop(save: false) }
        await start()
        XCTAssertFalse(player.isRunning)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    func testAStopDuringThePermissionPromptSchedulesNothing() async {
        scheduler.onAuthorize = { [unowned self] in await self.player.stop(save: false) }
        await start()
        XCTAssertFalse(player.isRunning)
        XCTAssertTrue(scheduler.added.isEmpty)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    func testAPauseDuringThePermissionPromptSchedulesNothingUntilResume() async {
        scheduler.onAuthorize = { [unowned self] in self.player.pause() }
        await start()
        XCTAssertTrue(scheduler.pending.isEmpty)
        time = time.addingTimeInterval(30)
        await player.resume()
        XCTAssertEqual(scheduler.pending.count, 3)
    }

    func testASkipDuringThePermissionPromptStillGetsItsSchedule() async {
        scheduler.onAuthorize = { [unowned self] in await self.player.skip(by: 1) }
        await start()
        XCTAssertEqual(player.stepIndex, 1)
        XCTAssertEqual(scheduler.pending.count, 2, "the boundaries from step 2 on")
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Step 3", "Session complete"])
    }

    func testASkipWhileARequestIsOnItsWayKeepsOnlyTheNewSchedule() async {
        scheduler.onAdd = { [unowned self] _ in await self.player.skip(by: 1) }
        await start()
        XCTAssertEqual(player.stepIndex, 1)
        XCTAssertEqual(scheduler.pending.count, 2)
        XCTAssertEqual(Set(scheduler.pending.map(run(of:))).count, 1, "every pending request is from the same, newest run")
        XCTAssertFalse(scheduler.pending.contains(scheduler.added[0]), "the request from the older run is gone")
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Step 3", "Session complete"])
    }

    func testANewSessionStartedWhileARequestIsOnItsWayKeepsOnlyItsOwnNotifications() async {
        scheduler.onAdd = { [unowned self] _ in
            await self.player.stop(save: false)
            await self.start("Second", self.steps(2, prefix: "Other"))
        }
        await player.start(name: "First", sport: .run, steps: steps(5), engineID: "id-First")
        XCTAssertEqual(player.sessionName, "Second")
        XCTAssertEqual(scheduler.pending.count, 2, "two boundaries for the two step session, none left from the five step one")
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Other 2", "Session complete"])
    }

    func testNotificationsLeftByAKilledRunAreSweptAtTheNextStart() async {
        scheduler.pending = ["trispike.boundary.9.4", "someone.else"]
        await start()
        XCTAssertFalse(scheduler.pending.contains("trispike.boundary.9.4"))
        XCTAssertTrue(scheduler.pending.contains("someone.else"), "only the player's own are touched")
        XCTAssertEqual(scheduler.pending.count, 4)
    }

    // MARK: A later session, when permission was already given

    /// The prompt is only slow the first time. On a later session the player already holds permission, so a skip
    /// that lands during the start's waits does schedule. The start's sweep must not leave that schedule half gone.
    func testASkipDuringTheStartOfALaterSessionLeavesOneWholeSchedule() async {
        await start("Earlier")
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty)
        time = time.addingTimeInterval(120)
        scheduler.onAuthorize = { [unowned self] in await self.player.skip(by: 1) }
        await start("Later")
        XCTAssertEqual(player.stepIndex, 1)
        XCTAssertEqual(scheduler.pending.count, 2)
        XCTAssertEqual(Set(scheduler.pending).count, 2, "no request is pending twice")
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Step 3", "Session complete"])
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty, "the stop knows every request that is still out")
    }

    func testAPauseAndResumeDuringTheStartOfALaterSessionLeavesOneWholeSchedule() async {
        await start("Earlier")
        await player.stop(save: false)
        time = time.addingTimeInterval(120)
        scheduler.onAuthorize = { [unowned self] in
            self.player.pause()
            self.time = self.time.addingTimeInterval(20)
            await self.player.resume()
        }
        await start("Later")
        XCTAssertFalse(player.isPaused)
        XCTAssertEqual(scheduler.pending.count, 3)
        XCTAssertEqual(Set(scheduler.pending).count, 3)
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    /// A session stopped while its prompt was still up, and another started in its place. When the first start
    /// wakes it must leave the second session's notifications alone.
    func testAStartThatWakesAfterItsSessionWasReplacedTakesNothingFromTheNewSession() async {
        scheduler.onAuthorize = { [unowned self] in
            await self.player.stop(save: false)
            self.time = self.time.addingTimeInterval(5)
            await self.start("Second", self.steps(2, prefix: "Other"))
            XCTAssertEqual(self.scheduler.pending.count, 2)
        }
        await player.start(name: "First", sport: .run, steps: steps(5), engineID: "id-First")
        XCTAssertEqual(player.sessionName, "Second")
        XCTAssertTrue(player.isRunning)
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Other 2", "Session complete"],
                       "the second session still has both of its notifications")
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    /// Many taps in a row, each landing while a request from the one before is still on its way.
    func testAChainOfSkipsEachLandingMidRequestEndsWithOnlyTheLastSchedule() async {
        var left = 3
        func hook() -> ((String) async -> Void) {
            { [unowned self] _ in
                left -= 1
                if left > 0 { self.scheduler.onAdd = hook() }
                await self.player.skip(by: 1)
            }
        }
        scheduler.onAdd = hook()
        await player.start(name: "Long", sport: .run, steps: steps(6), engineID: "id-Long")
        XCTAssertEqual(player.stepIndex, 3)
        XCTAssertEqual(scheduler.pending.count, 3, "boundaries after steps 4, 5 and 6")
        XCTAssertEqual(Set(scheduler.pending.map(run(of:))).count, 1)
        XCTAssertEqual(scheduler.pending.compactMap { scheduler.titles[$0] }, ["Step 5", "Step 6", "Session complete"])
        await player.stop(save: false)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    /// The session runs out by itself (the last boundary passes) while nothing else is touched.
    func testASessionThatRunsOutIsSavedInFullAndLeavesNoNotifications() async {
        await start()
        time = time.addingTimeInterval(1801)
        await player.stop(save: true)
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(player.lastResult?.completed, true)
        XCTAssertEqual(player.lastResult?.seconds ?? 0, 1800, accuracy: 0.5, "never more than the plan")
        XCTAssertEqual(player.lastResult?.stepsReached, 3)
        XCTAssertEqual(player.lastResult?.saving, false)
        XCTAssertTrue(scheduler.pending.isEmpty)
    }

    /// A brick whose sport change passed while no tick ran: the stop still splits the ride from the run where the
    /// plan changed sport, so Health gets a ride and a run and not one long ride.
    func testAStopThatArrivesBeforeTheTickStillSplitsABrickAtTheSportChange() async {
        let brick = [PhonePlayer.Step(name: "Ride", seconds: 600, sport: .bike), PhonePlayer.Step(name: "Run", seconds: 600, sport: .run)]
        let began = time
        await player.start(name: "Brick", sport: .bike, steps: brick, engineID: "id-Brick")
        time = time.addingTimeInterval(900)
        await player.stop(save: true)
        let legs = saved.first?.legs ?? []
        XCTAssertEqual(legs.map(\.sport), [.bike, .run])
        XCTAssertEqual(legs.first?.end, began.addingTimeInterval(600))
        XCTAssertEqual(legs.last?.start, began.addingTimeInterval(600))
        XCTAssertEqual(legs.last?.end, began.addingTimeInterval(900))
        XCTAssertEqual(player.lastResult?.completed, false)
        XCTAssertEqual(player.lastResult?.stepsReached, 2)
    }

    // MARK: Closing the ready screen

    func testNothingStartsOnceTheReadyScreenWasClosed() {
        XCTAssertTrue(ReadyGate.mayStart(started: false, leaving: false))
        XCTAssertFalse(ReadyGate.mayStart(started: false, leaving: true), "Not now, then the count reaches zero under the closing screen")
        XCTAssertFalse(ReadyGate.mayStart(started: true, leaving: false), "Start now twice")
        XCTAssertFalse(ReadyGate.keepsCounting(started: false, leaving: true))
        XCTAssertFalse(ReadyGate.keepsCounting(started: true, leaving: false))
    }

    // MARK: Stop

    func testAStopInTheFirstMinuteSavesNothing() async {
        await start()
        time = time.addingTimeInterval(59)
        await player.stop(save: true)
        XCTAssertTrue(saved.isEmpty)
        XCTAssertEqual(player.lastResult?.recorded, false)
        XCTAssertEqual(player.lastResult?.saving, false)
    }

    func testTheSaveGetsTheSessionAsItWasAtTheStop() async {
        let started = time
        let brick = [PhonePlayer.Step(name: "Ride", seconds: 600, sport: .bike), PhonePlayer.Step(name: "Run", seconds: 600, sport: .run)]
        await start("Brick", brick)
        time = started.addingTimeInterval(100)
        await player.skip(by: 1)
        time = started.addingTimeInterval(200)
        var resultWhileSaving: PhonePlayer.Result?
        duringSave = { [unowned self] in resultWhileSaving = self.player.lastResult }
        await player.stop(save: true)

        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved[0].name, "Brick")
        XCTAssertEqual(saved[0].engineID, "id-Brick")
        XCTAssertEqual(saved[0].timeline.originalStart, started)
        XCTAssertEqual(saved[0].legs, [
            .init(sport: .bike, start: started, end: started.addingTimeInterval(100)),
            .init(sport: .run, start: started.addingTimeInterval(100), end: started.addingTimeInterval(200)),
        ])
        XCTAssertEqual(resultWhileSaving?.saving, true)
        XCTAssertEqual(resultWhileSaving?.saved, false, "not claimed before Health answered")
        let r = player.lastResult
        XCTAssertEqual(r?.saved, true)
        XCTAssertEqual(r?.saving, false)
        XCTAssertEqual(r?.seconds ?? 0, 200, accuracy: 0.001)
        XCTAssertEqual(r?.plannedSeconds, 1200)
        XCTAssertEqual(r?.stepCount, 2)
        XCTAssertEqual(r?.stepsReached, 2)
        XCTAssertEqual(r?.completed, false)
    }

    func testANewSessionStartedDuringTheSaveDoesNotChangeWhatIsSavedOrInheritTheOutcome() async {
        let started = time
        await start("First", steps(3))
        time = started.addingTimeInterval(90)
        duringSave = { [unowned self] in
            self.time = started.addingTimeInterval(95)
            await self.start("Second", self.steps(2, sport: .bike, prefix: "Other"))
        }
        await player.stop(save: true)

        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved[0].name, "First", "the save works from the copy taken at the stop")
        XCTAssertEqual(saved[0].engineID, "id-First")
        XCTAssertEqual(saved[0].legs, [.init(sport: .run, start: started, end: started.addingTimeInterval(90))])
        XCTAssertEqual(saved[0].timeline.durations.count, 3)
        XCTAssertTrue(player.isRunning)
        XCTAssertEqual(player.sessionName, "Second")
        XCTAssertNil(player.lastResult, "the first session's save does not mark the second one saved")
    }

    func testAFailedSaveIsReportedAsNotSaved() async {
        saverAnswer = false
        await start()
        time = time.addingTimeInterval(120)
        await player.stop(save: true)
        XCTAssertEqual(player.lastResult?.recorded, true)
        XCTAssertEqual(player.lastResult?.saved, false)
        XCTAssertEqual(player.lastResult?.saving, false)
    }

    func testEndWithoutSavingNeverReachesTheSave() async {
        await start()
        time = time.addingTimeInterval(300)
        await player.stop(save: false)
        XCTAssertTrue(saved.isEmpty)
        XCTAssertEqual(player.lastResult?.recorded, false)
    }

    // MARK: Ready count and finish panel

    func testTheReadyCountRunsFromFiveToZero() {
        let c = ReadyCountdown(began: time)
        XCTAssertEqual(c.remaining(at: time), 5)
        XCTAssertEqual(c.remaining(at: time.addingTimeInterval(0.1)), 5)
        XCTAssertEqual(c.remaining(at: time.addingTimeInterval(1.1)), 4)
        XCTAssertEqual(c.remaining(at: time.addingTimeInterval(4.5)), 1)
        XCTAssertFalse(c.isDue(at: time.addingTimeInterval(4.9)))
        XCTAssertTrue(c.isDue(at: time.addingTimeInterval(5)))
        XCTAssertEqual(c.remaining(at: time.addingTimeInterval(60)), 0)
        XCTAssertEqual(c.remaining(at: time.addingTimeInterval(-3)), 5, "a clock that jumped back never shows more than the full count")
    }

    private func result(seconds: TimeInterval, completed: Bool, recorded: Bool = true, saved: Bool = false, saving: Bool = false,
                        reached: Int = 3, id: String? = "s1") -> PhonePlayer.Result {
        PhonePlayer.Result(name: "Tempo run", engineID: id, seconds: seconds, completed: completed, saved: saved, startedAt: time,
                           recorded: recorded, plannedSeconds: 2400, stepCount: 8, stepsReached: reached, saving: saving)
    }

    func testTheFinishPanelForAFullSession() {
        let s = PlayerSummary(result(seconds: 2400, completed: true, saved: true, reached: 8))
        XCTAssertEqual(s.outcome, .finished)
        XCTAssertEqual(s.title, "Session complete")
        XCTAssertEqual(s.detail, "You did all 8 steps.")
        XCTAssertEqual(s.doneValue, "40")
        XCTAssertEqual(s.doneUnit, "min")
        XCTAssertEqual(s.plannedMinutes, 40)
        XCTAssertEqual(s.healthLine, "Saved to Health.")
        XCTAssertEqual(s.planLine, "Marked done on your plan.")
        XCTAssertTrue(s.spoken.contains("40 minutes done of 40 planned."))
    }

    func testTheFinishPanelOnlyClaimsWhatHappened() {
        let early = PlayerSummary(result(seconds: 900, completed: false, saving: true, reached: 3))
        XCTAssertEqual(early.outcome, .endedEarly)
        XCTAssertEqual(early.detail, "You stopped in step 3 of 8. The time you did still counts.")
        XCTAssertEqual(early.healthLine, "Saving to Health.")

        let failed = PlayerSummary(result(seconds: 900, completed: false))
        XCTAssertEqual(failed.healthLine, "Not saved to Health.")

        let short = PlayerSummary(result(seconds: 20, completed: false, recorded: false))
        XCTAssertEqual(short.outcome, .notRecorded)
        XCTAssertEqual(short.doneValue, "20")
        XCTAssertEqual(short.doneUnit, "sec")
        XCTAssertNil(short.healthLine)
        XCTAssertNil(short.planLine)
        XCTAssertTrue(short.detail.contains("first minute"))

        let discarded = PlayerSummary(result(seconds: 600, completed: false, recorded: false))
        XCTAssertEqual(discarded.outcome, .notRecorded)
        XCTAssertTrue(discarded.detail.hasPrefix("Ended without saving."))
        XCTAssertNil(discarded.planLine)

        let test = PlayerSummary(result(seconds: 600, completed: true, saved: true, id: nil))
        XCTAssertNil(test.planLine, "a test run is not on the plan")
    }

    func testFinishPanelCopyHasNoDashes() {
        let all = [result(seconds: 2400, completed: true, saved: true), result(seconds: 900, completed: false, saving: true),
                   result(seconds: 20, completed: false, recorded: false), result(seconds: 600, completed: false, recorded: false)]
            .map { PlayerSummary($0).spoken }.joined(separator: " ")
        XCTAssertFalse(all.contains("\u{2013}") || all.contains("\u{2014}"))
    }
}
