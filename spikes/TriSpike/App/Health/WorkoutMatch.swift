import Foundation
#if canImport(HealthKit)
import HealthKit
#endif

// Marks a planned session done when Health holds a workout that fits it. Only the workout's sport, start, length and
// the two labels TriSpike writes itself are looked at. Nothing is logged, stored or sent anywhere.

/// One workout from Health, reduced to what the matching needs.
struct HealthWorkout: Equatable {
    /// Nil for an activity TriSpike does not plan (a walk, a strength session).
    var sport: Sport?
    var start: Date
    var seconds: TimeInterval
    /// The plan session the phone player wrote on the workout when it saved it. Nil for any other workout.
    var sessionID: String? = nil
}

enum WorkoutMatch {
    /// Metadata the phone player writes on the workouts it saves.
    static let nameKey = "TriSpikeSession"
    static let sessionIDKey = "TriSpikeSessionID"

    /// A workout without the player's label must cover at least this share of the planned time, and this many
    /// minutes, before it counts. A short jog on a long run day is not the long run.
    static let minimumShare = 0.5
    static let minimumMinutes = 10.0

    /// A planned session still waiting to be marked.
    struct Candidate: Equatable {
        var id: String
        var sport: Sport
        var date: Date
        var plannedMinutes: Int
    }

    struct Match: Equatable {
        var sessionID: String
        var minutes: Int
    }

    /// Which sessions the workouts settle. A workout carrying a session's own id always settles that session (every
    /// leg of a brick carries it, so the legs add up). Any other workout settles a session of the same sport on the
    /// same day when it is long enough, and each workout is used for one session only.
    static func matches(sessions: [Candidate], workouts: [HealthWorkout], calendar: Calendar) -> [Match] {
        var out: [Match] = []
        var settled = Set<String>()

        for s in sessions {
            let own = workouts.filter { $0.sessionID == s.id && $0.seconds > 0 }
            let total = own.reduce(0) { $0 + $1.seconds }
            guard total >= PhonePlayer.minimumRecordedSeconds else { continue }
            out.append(Match(sessionID: s.id, minutes: Int((total / 60).rounded())))
            settled.insert(s.id)
        }

        // Workouts that name a session never stand in for a different one.
        var free = workouts.filter { ($0.sessionID ?? "").isEmpty }.sorted { $0.start < $1.start }
        for s in sessions.sorted(by: { $0.date != $1.date ? $0.date < $1.date : $0.id < $1.id }) where !settled.contains(s.id) {
            let needed = max(minimumMinutes, Double(s.plannedMinutes) * minimumShare) * 60
            // The longest fitting workout of the day, so a warm up jog does not take the place of the session.
            let fitting = free.indices.filter { i in
                free[i].sport == s.sport && free[i].seconds >= needed && calendar.isDate(free[i].start, inSameDayAs: s.date)
            }
            guard let best = fitting.max(by: { free[$0].seconds < free[$1].seconds }) else { continue }
            out.append(Match(sessionID: s.id, minutes: Int((free[best].seconds / 60).rounded())))
            settled.insert(s.id)
            free.remove(at: best)
        }
        return out
    }
}

/// Where workouts come from. The real one reads Apple Health; tests pass a list.
protocol WorkoutReading {
    func workouts(from start: Date, to end: Date) async -> [HealthWorkout]
}

#if canImport(HealthKit)
/// Reads workouts from Apple Health without asking for anything new. TriSpike asks Health for permission to save
/// workouts and never for permission to read them, so Health hands back only the workouts TriSpike saved itself:
/// the sessions run with the phone player. A workout recorded on a watch is not visible here.
struct HealthWorkoutReader: WorkoutReading {
    private let store = HKHealthStore()

    func workouts(from start: Date, to end: Date) async -> [HealthWorkout] {
        guard HKHealthStore.isHealthDataAvailable() else { return [] }
        // No prompt is ever shown from here. Without the save permission there is nothing to read.
        guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: [])
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, results, error in
                guard error == nil else { continuation.resume(returning: []); return }
                let list = (results as? [HKWorkout] ?? []).map { w in
                    HealthWorkout(sport: Self.sport(w.workoutActivityType), start: w.startDate, seconds: w.duration,
                                  sessionID: w.metadata?[WorkoutMatch.sessionIDKey] as? String)
                }
                continuation.resume(returning: list)
            }
            store.execute(query)
        }
    }

    static func sport(_ type: HKWorkoutActivityType) -> Sport? {
        switch type {
        case .swimming: return .swim
        case .cycling: return .bike
        case .running: return .run
        default: return nil
        }
    }
}
#endif

/// Looks in Health for workouts that settle open sessions. Run when Today appears.
@MainActor
enum HealthMatchCoordinator {
    /// Returns how many sessions were marked done.
    @discardableResult
    static func run(reader: WorkoutReading? = nil, adapter: EngineAdapter = .shared, now: Date = Date()) async -> Int {
        let m = adapter.model
        // Only when something is waiting: an open session today or earlier.
        let open = (m.week.flatMap(\.sessions) + m.yesterday).contains { s in
            guard s.state == .planned, let date = s.scheduledDate else { return false }
            return m.calendar.startOfDay(for: date) <= m.today
        }
        guard open else { return 0 }
        let source: WorkoutReading
        if let reader {
            source = reader
        } else {
            #if canImport(HealthKit)
            source = HealthWorkoutReader()
            #else
            return 0
            #endif
        }
        let from = m.calendar.addDays(-8, to: m.today)
        let found = await source.workouts(from: from, to: now)
        guard !found.isEmpty else { return 0 }
        return adapter.applyHealthMatches(found)
    }
}

/// "Did you do this?": the session from yesterday that still needs an answer.
enum YesterdayPrompt {
    static let question = "Did you do this?"
    static let yes = "Yes, I did it"
    static let no = "No, I skipped it"

    /// The first of yesterday's sessions that is neither done nor skipped. Nil when there is nothing to ask.
    static func session(in yesterday: [Session]) -> Session? {
        yesterday.first { $0.state == .planned && $0.engineID != nil }
    }
}
