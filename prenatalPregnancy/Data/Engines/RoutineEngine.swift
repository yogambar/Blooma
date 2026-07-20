//
//  RoutineEngine.swift
//  prenatalPregnancy
//

import Foundation

final class RoutineEngine {
    private weak var context: RoutineEngineContext?
    private let filterEngine: RoutineFilterEngine
    private let scoringEngine: RoutineScoringEngine

    init(context: RoutineEngineContext?) {
        self.context = context
        let filter = RoutineFilterEngine(context: context)
        self.filterEngine = filter
        self.scoringEngine = RoutineScoringEngine(context: context, filterEngine: filter)
    }

    func attach(context: RoutineEngineContext) {
        self.context = context
        filterEngine.attach(context: context)
        scoringEngine.attach(context: context)
    }

    func pregnancyCalculation(for date: Date) -> PregnancyDateCalculation {
        guard let context else {
            return PregnancyDateCalculation.fromLMP(Date(), calendar: Calendar.current, today: date)
        }
        let calendar = context.dateService.istCalendar
        if let lmp = context.userProfile.lmpDate {
            return PregnancyDateCalculation.fromLMP(lmp, calendar: calendar, today: date)
        }
        if let edd = context.userProfile.eddDate {
            return PregnancyDateCalculation.fromEDD(edd, calendar: calendar, today: date)
        }
        let lmp = PregnancyDateCalculation.estimatedLMP(
            fromWeek: context.userProfile.gestationalWeek,
            day: context.userProfile.gestationalDay,
            calendar: calendar,
            today: Date()
        )
        return PregnancyDateCalculation.fromLMP(lmp, calendar: calendar, today: date)
    }

    func generateRoutineItems(for type: RoutineType, date: Date) -> [RoutineItem] {
        guard let context else { return [] }
        var activities = context.allActivities
        let calculation = pregnancyCalculation(for: date)
        debug("Initial", activities.count)
        activities = activities.filter { filterEngine.mapCategory($0) == type }
        debug("Type", activities.count)
        activities = activities.filter { filterEngine.trimesterAllowed($0, trimester: calculation.trimester) }
        debug("Trimester", activities.count)
        activities = activities.filter { filterEngine.ageAllowed($0) }
        debug("Age", activities.count)
        activities = activities.filter { filterEngine.medicalSafe($0) }
        debug("Medical", activities.count)
        activities = activities.filter { filterEngine.activityLevelAllowed($0) }
        debug("ActivityLevel", activities.count)
        debug("Rotation", activities.count)
        let recoveryActive = scoringEngine.isRecoveryModeActive()
        let scored = activities.map {
            ($0, scoringEngine.score($0, type: type, on: date, calculation: calculation, isRecoveryModeActive: recoveryActive))
        }
        let sorted = scored.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return $0.0.activityId < $1.0.activityId
        }.map { $0.0 }
        debug("Scored", sorted.count)
        let count = dynamicCount(for: type)
        var selected = evolvedSelection(from: sorted, type: type, date: date, count: count)
        // SAFETY NET
        if selected.isEmpty {
            selected = context.allActivities
                .filter { filterEngine.mapCategory($0) == type }
                .filter { filterEngine.trimesterAllowed($0, trimester: calculation.trimester) }
                .filter { filterEngine.medicalSafe($0) }
                .filter { filterEngine.activityLevelAllowed($0) || $0.intensity.intensityLevel.lowercased().contains("low") }
                .sorted {
                    scoringEngine.deterministicRoutineOrderValue(for: $0, type: type, on: date) >
                        scoringEngine.deterministicRoutineOrderValue(for: $1, type: type, on: date)
                }
                .prefix(count)
                .map { $0 }
        }
        debug("Final", selected.count)
        return buildRoutineItems(from: selected, type: type, date: date)
    }

    func dynamicCount(for type: RoutineType) -> Int {
        guard let context else { return 0 }
        switch (type, context.userProfile.activityLevel) {
        case (.walking, .low): return 1
        case (.walking, .moderate): return 2
        case (.walking, .high): return 3
        case (.exercise, .low): return 5
        case (.exercise, .moderate): return 7
        case (.exercise, .high): return 9
        case (.yoga, .low): return 4
        case (.yoga, .moderate): return 6
        case (.yoga, .high): return 8
        }
    }

    func evolvedSelection(
        from sorted: [ActivityDefinition],
        type: RoutineType,
        date: Date,
        count: Int
    ) -> [ActivityDefinition] {
        guard count > 0 else { return [] }
        let previousItems = previousRoutineItems(for: type, before: date)
        let safePreviousIds = previousItems
            .map(\.activityId)
            .filter { id in sorted.contains { $0.activityId == id } }
        let familiarTarget = min(count, max(0, Int((Double(count) * 0.65).rounded())))
        let familiar = safePreviousIds
            .prefix(familiarTarget)
            .compactMap { id in sorted.first { $0.activityId == id } }
        var selected = familiar
        let selectedIds = Set(selected.map(\.activityId))
        let variationTarget = max(0, count - selected.count)
        let variation = sorted
            .filter { !selectedIds.contains($0.activityId) }
            .prefix(variationTarget)
        selected.append(contentsOf: variation)
        if selected.count < count {
            let ids = Set(selected.map(\.activityId))
            selected.append(contentsOf: sorted.filter { !ids.contains($0.activityId) }.prefix(count - selected.count))
        }
        return Array(selected.prefix(count))
    }

    func previousRoutineItems(for type: RoutineType, before date: Date) -> [RoutineItemSnapshot] {
        guard let context else { return [] }
        let calendar = context.dateService.istCalendar
        for offset in 1...7 {
            guard let previousDate = calendar.date(byAdding: .day, value: -offset, to: date) else { continue }
            let key = context.dateService.dayKey(previousDate)
            if let items = context.snapshot(forDayKey: key)?.routines[type], !items.isEmpty {
                return items
            }
        }
        return []
    }

    func buildRoutineItems(from activities: [ActivityDefinition], type: RoutineType, date: Date) -> [RoutineItem] {
        activities.map { activity in
            let adapted = adaptedPrescription(for: activity, type: type, date: date)
            return RoutineItem(
                activityId: activity.activityId,
                routineType: type,
                title: activity.metadata.title,
                video: activity.media.video,
                image: activity.media.image,
                durationSeconds: adapted.durationSeconds,
                distanceMeters: adapted.distanceMeters,
                sets: activity.prescription.sets,
                reps: adapted.reps,
                difficulty: activity.intensity.intensityLevel,
                description: activity.metadata.description,
                benefits: activity.content.benefits,
                instructions: activity.content.instructions,
                safetyTips: activity.content.safetyTips,
                status: .pending
            )
        }
    }

    func adaptedPrescription(
        for activity: ActivityDefinition,
        type: RoutineType,
        date: Date
    ) -> (durationSeconds: Int, distanceMeters: Int?, reps: Int?) {
        guard let context else {
            return (max(60, activity.prescription.durationMinutes * 60), activity.prescription.recommendedDistanceMeters, activity.prescription.reps)
        }
        let baseDuration = max(60, activity.prescription.durationMinutes * 60)
        let baseDistance = activity.prescription.recommendedDistanceMeters
        let baseReps = activity.prescription.reps
        let records = context.progressStore.values
            .filter { $0.activityId == activity.activityId && $0.date < date }
            .sorted { ($0.endTime ?? $0.date) > ($1.endTime ?? $1.date) }
            .prefix(5)
        guard !records.isEmpty else {
            return (baseDuration, baseDistance, baseReps)
        }
        let fatigueMultiplier = scoringEngine.isRecoveryModeActive() ? 0.9 : 1.0
        let completionRatio = records.reduce(0.0) { partial, record in
            let target = Double(max(baseDuration, 1))
            let achieved = Double(record.durationSeconds ?? 0)
            let ratio: Double
            switch record.status {
            case .completed:
                ratio = 1.0
            case .skipped:
                ratio = 0.0
            case .partiallyCompleted, .pending, .inProgress, .paused:
                ratio = min(max(achieved / target, 0), 1)
            }
            return partial + ratio
        } / Double(records.count)
        let canProgress = completionRatio >= 0.85 && !scoringEngine.isRecoveryModeActive()
        let shouldEase = completionRatio < 0.55 || scoringEngine.isRecoveryModeActive()
        let durationStep = 60
        let adaptedDuration: Int
        if canProgress {
            adaptedDuration = min(baseDuration + durationStep, Int(Double(baseDuration) * 1.15))
        } else if shouldEase {
            adaptedDuration = max(60, (Int(Double(baseDuration) * fatigueMultiplier) / 60) * 60)
        } else {
            adaptedDuration = baseDuration
        }
        let adaptedReps: Int? = baseReps.map { target in
            let lastAchieved = records.compactMap(\.reps).max() ?? target
            if canProgress {
                return min(target, min(lastAchieved + 1, Int(Double(target) * 1.1)))
            }
            if shouldEase {
                return max(1, min(target, lastAchieved))
            }
            return min(target, max(lastAchieved, target - 1))
        }
        let adaptedDistance: Int? = baseDistance.map { target in
            let lastDistance = Int(records.compactMap(\.distanceMeters).max() ?? Double(target))
            if canProgress {
                return min(target, lastDistance + 100)
            }
            if shouldEase {
                return max(100, min(target, lastDistance))
            }
            return target
        }
        return (adaptedDuration, adaptedDistance, adaptedReps)
    }

    private func debug(_ stage: String, _ count: Int) {
#if DEBUG
        print("[\(stage)]: \(count) activities")
#endif
    }

    // MARK: - Async Generation

    /// ⚡ ASYNC: Generates and scores routine activities without blocking the main thread.
    ///
    /// How it works:
    ///   1. Snapshot all required inputs as `Sendable` value types on the MainActor (fast, no I/O).
    ///   2. Run filter → score → sort entirely in `Task.detached` — **no class references
    ///      cross the thread boundary**, so Swift Concurrency is satisfied with zero hops.
    ///   3. Return `[RoutineItem]` directly; callers overlay progress state on the main actor.
    ///
    /// Example:
    /// ```swift
    /// Task { @MainActor in
    ///     let items = await dataController.routineEngine.generateRoutineItemsAsync(for: .yoga, date: date)
    ///     routineItems = overlayProgress(items)
    ///     collectionView.reloadData()
    /// }
    /// ```
    func generateRoutineItemsAsync(for type: RoutineType, date: Date) async -> [RoutineItem] {
        guard let context else { return [] }

        // All inputs snapshotted on MainActor — no I/O, pure value-type copy
        let snapshot = RoutineGenerationSnapshot(
            activities:      context.allActivities,
            userProfile:     context.userProfile,
            progressStore:   context.progressStore,
            userFeedback:    context.userFeedback,
            rotationHistory: context.rotationHistory,
            calculation:     pregnancyCalculation(for: date),
            istCalendar:     context.dateService.istCalendar
        )

        // Pure computation entirely on a background thread — no class refs captured
        return await Task.detached(priority: .userInitiated) {
            await RoutineGenerationSnapshot.pipeline(snapshot: snapshot, type: type, date: date)
        }.value
    }
}

// MARK: - Sendable snapshot + pipeline (no actor isolation required)

/// Bundles all routine generation inputs into a single `Sendable` value type
/// so the filter/score/sort pipeline can run on a background thread with
/// zero main-actor hops and zero class references crossing the boundary.
struct RoutineGenerationSnapshot: Sendable {
    let activities:      [ActivityDefinition]
    let userProfile:     UserProfile
    let progressStore:   [String: ActivityExecutionRecord]
    let userFeedback:    [UserFeedback]
    let rotationHistory: [ActivityRotationRecord]
    let calculation:     PregnancyDateCalculation
    let istCalendar:     Calendar

    // MARK: - Pipeline (runs entirely on background thread)

    static func pipeline(
        snapshot: RoutineGenerationSnapshot,
        type: RoutineType,
        date: Date
    ) -> [RoutineItem] {
        let recoveryActive = snapshot.isRecoveryModeActive()
        let today = snapshot.istCalendar.startOfDay(for: date)

        let filtered = snapshot.activities.filter { activity in
            snapshot.mapCategory(activity) == type
            && snapshot.trimesterAllowed(activity)
            && snapshot.ageAllowed(activity)
            && snapshot.medicalSafe(activity)
            && snapshot.activityLevelAllowed(activity)
        }

        let scored: [(ActivityDefinition, Int)] = filtered.map { activity in
            (activity, snapshot.score(activity, type: type, date: date, today: today, recoveryActive: recoveryActive))
        }

        let sorted = scored.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return $0.0.activityId < $1.0.activityId
        }

        return sorted.map { (activity, _) in
            let p = activity.prescription
            return RoutineItem(
                activityId:      activity.activityId,
                routineType:     type,
                title:           activity.metadata.title,
                video:           activity.media.video,
                image:           activity.media.image,
                durationSeconds: p.durationMinutes * 60,
                distanceMeters:  p.recommendedDistanceMeters,
                sets:            p.sets,
                reps:            p.reps,
                difficulty:      activity.intensity.intensityLevel,
                description:     activity.metadata.description,
                benefits:        activity.content.benefits,
                instructions:    activity.content.instructions,
                safetyTips:      activity.content.safetyTips,
                status:          .pending
            )
        }
    }

    // MARK: - Filter helpers (pure, value-type only)

    private func mapCategory(_ activity: ActivityDefinition) -> RoutineType {
        // Exactly mirrors InsightsViewModel.routineType(for:) — the authoritative mapping.
        let normalized = activity.activityId.lowercased()
        if normalized.hasPrefix("walk_") || normalized.contains("walk") { return .walking }
        if normalized.hasPrefix("yoga_") || normalized.contains("yoga") { return .yoga }
        if normalized.hasPrefix("ex_")   || normalized.contains("exercise") { return .exercise }
        return .exercise
    }

    private func trimesterAllowed(_ activity: ActivityDefinition) -> Bool {
        activity.prescription.trimester.contains("\(calculation.trimester.rawValue)")
    }

    private func ageAllowed(_ activity: ActivityDefinition) -> Bool {
        let intensity = activity.intensity.intensityLevel.lowercased()
        if userProfile.age < 20  { return intensity == "low" }
        if userProfile.age <= 30 { return intensity.contains("low") || intensity.contains("moderate") }
        return !intensity.contains("high")
    }

    private func medicalSafe(_ activity: ActivityDefinition) -> Bool {
        let conditions = Set(userProfile.medicalConditions.map { $0.rawValue }.filter { $0 != "none" })
        let allowed    = Set(activity.medicalSafety.medicalConditions.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        let contra     = Set(activity.medicalSafety.contraindications.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }.filter { !$0.isEmpty })
        if !conditions.isDisjoint(with: contra) { return false }
        if conditions.isEmpty { return true }
        if !conditions.isDisjoint(with: allowed) { return true }
        return allowed.contains("none") && activity.intensity.intensityLevel.lowercased().contains("low")
    }

    private func activityLevelAllowed(_ activity: ActivityDefinition) -> Bool {
        let level   = userProfile.activityLevel.rawValue
        let allowed = activity.userCapabilityRequirement.allowedActivityLevels
        if allowed.contains(level) { return true }
        if level == "high"     { return allowed.contains("moderate") || allowed.contains("low") }
        if level == "moderate" { return allowed.contains("low") }
        return false
    }

    // MARK: - Scoring helpers (pure, value-type only)

    private func score(
        _ activity: ActivityDefinition,
        type: RoutineType,
        date: Date,
        today: Date,
        recoveryActive: Bool
    ) -> Int {
        var s = 0

        // Trimester boost
        if trimesterAllowed(activity) { s += 20 }

        // Recently-used penalty: was this done yesterday or today?
        let recentWindowStart = istCalendar.date(byAdding: .day, value: -1, to: today) ?? today
        let recentlyDone = progressStore.values.contains {
            $0.activityId == activity.activityId
            && $0.status == .completed
            && istCalendar.startOfDay(for: $0.date) >= recentWindowStart
            && istCalendar.startOfDay(for: $0.date) <= today
        }
        if !recentlyDone { s += 18 }

        // Rotation history: not used in last 2 days
        if let last = rotationHistory.first(where: { $0.activityId == activity.activityId }) {
            let days = istCalendar.dateComponents([.day], from: istCalendar.startOfDay(for: last.lastPerformedDate), to: today).day ?? 0
            if days < 2 { s -= 10 }
        }

        // Activity level match
        let level   = userProfile.activityLevel.rawValue
        let allowed = activity.userCapabilityRequirement.allowedActivityLevels
        if allowed.contains(level)                                           { s += 10 }
        else if level == "high"     && allowed.contains("moderate")         { s += 6  }
        else if level == "high"     && allowed.contains("low")              { s += 4  }
        else if level == "moderate" && allowed.contains("low")              { s += 5  }

        // Medical condition boost
        let conditions = Set(userProfile.medicalConditions.map { $0.rawValue }.filter { $0 != "none" })
        if conditions.isEmpty {
            s += activity.medicalSafety.medicalConditions.contains("none") ? 4 : 2
        } else {
            let supported = Set(activity.medicalSafety.medicalConditions)
            if !conditions.isDisjoint(with: supported) { s += 12 }
            else if activity.intensity.intensityLevel.lowercased() == "low" { s += 6 }
            else { s -= 6 }
        }

        // Recent completion penalty (last 7 days)
        let sevenAgo = istCalendar.date(byAdding: .day, value: -6, to: today) ?? today
        let completions = progressStore.values.filter {
            $0.activityId == activity.activityId
            && $0.status == .completed
            && istCalendar.startOfDay(for: $0.date) >= sevenAgo
            && istCalendar.startOfDay(for: $0.date) <= today
        }.count
        s -= completions * 8

        // Feedback adjustment (last 3)
        let recentFeedback = userFeedback
            .filter { $0.activityId == activity.activityId }
            .sorted { $0.createdAt > $1.createdAt }.prefix(3)
        for fb in recentFeedback {
            switch fb.fatigue {
            case .high:     s -= 10
            case .moderate: s -= 4
            case .low:      s += 2
            case .none:     s += 4
            }
        }

        // Gestational week boost
        let week = max(1, calculation.gestationalWeek)
        let intensity = activity.intensity.intensityLevel.lowercased()
        if week <= 12      { s += intensity == "low" ? 8 : 3 }
        else if week >= 28 { s += activity.activityId.localizedCaseInsensitiveContains("yoga") ? 8 : (intensity == "low" ? 6 : 2) }
        else               { s += intensity == "moderate" ? 7 : 4 }

        // Recovery mode boost
        if recoveryActive {
            let text = [activity.metadata.title, activity.metadata.description,
                        activity.content.benefits.joined(), activity.content.instructions.joined()]
                .joined(separator: " ").lowercased()
            if intensity.contains("low")                                             { s += 12 }
            else if text.contains("breath") || text.contains("walk")
                 || text.contains("mobility") || text.contains("restorative")
                 || text.contains("relax")                                           { s += 10 }
            else                                                                     { s -= 8  }
        }

        // Deterministic tiebreak
        let weekday    = istCalendar.component(.weekday, from: date)
        let weekOfYear = istCalendar.component(.weekOfYear, from: date)
        let condKey    = userProfile.medicalConditions.map { $0.rawValue }.sorted().joined(separator: "|")
        let seed = [activity.activityId, type.rawValue,
                    "\(weekday)", "\(weekOfYear)",
                    "\(userProfile.gestationalWeek)", "\(userProfile.trimester.rawValue)",
                    userProfile.activityLevel.rawValue, condKey].joined(separator: "#")
        s += ValueHelpers.stableHash(seed) % 11

        return s
    }

    // MARK: - Recovery mode detection (value-type replica)

    func isRecoveryModeActive() -> Bool {
        let recent = progressStore.values
            .sorted { ($0.endTime ?? $0.date) > ($1.endTime ?? $1.date) }
            .prefix(12)
        let skipped  = recent.filter { $0.status == .skipped }.count
        let partial  = recent.filter {
            $0.status == .partiallyCompleted
            || ($0.status == .pending && ($0.durationSeconds ?? 0) > 0)
        }.count
        let elevated = recent.contains { ($0.peakHeartRate ?? $0.avgHeartRate ?? 0) >= 145 }
        let fatigue  = userFeedback.sorted { $0.createdAt > $1.createdAt }
            .prefix(6).filter { $0.fatigue == .high || $0.fatigue == .moderate }.count
        return skipped >= 3 || partial >= 3 || fatigue >= 3 || elevated
    }
}
