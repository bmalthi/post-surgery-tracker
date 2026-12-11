import Foundation
import HealthKit

enum HealthKitSyncError: LocalizedError {
    case unavailable
    case authorizationFailed(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Apple Health is unavailable on this device. You can load sample data from Summary or Setup to explore the charts."
        case .authorizationFailed(let msg):
            return "HealthKit authorization failed: \(msg)"
        }
    }
}

@MainActor
final class HealthKitRecoveryService: ObservableObject {
    @Published var isSyncing = false
    @Published var progress: Double = 0
    @Published var statusMessage = "Ready to sync from Apple Health."
    @Published var lastError: String?
    @Published var lastWarning: String?

    private let store = HKHealthStore()
    private let motionService = CoreMotionCalibrationAndInsightsService()

    var isHealthDataAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    private var readTypes: Set<HKObjectType> {
        [
            HKObjectType.workoutType(),
            HKCategoryType(.sleepAnalysis),
            HKQuantityType(.height),
            HKQuantityType(.walkingAsymmetryPercentage),
            HKQuantityType(.walkingDoubleSupportPercentage),
            HKQuantityType(.walkingSpeed),
            HKQuantityType(.walkingStepLength),
            HKQuantityType(.appleWalkingSteadiness),
            HKQuantityType(.stairAscentSpeed),
            HKQuantityType(.stairDescentSpeed),
            HKQuantityType(.sixMinuteWalkTestDistance),
            HKQuantityType(.distanceWalkingRunning),
            HKQuantityType(.stepCount),
            HKQuantityType(.appleExerciseTime),
            HKQuantityType(.restingHeartRate),
            HKQuantityType(.walkingHeartRateAverage),
            HKQuantityType(.heartRateVariabilitySDNN),
            HKQuantityType(.appleSleepingWristTemperature),
            HKQuantityType(.vo2Max),
            HKQuantityType(.timeInDaylight),
        ]
    }

    func requestAuthorization() async throws {
        guard isHealthDataAvailable else {
            throw HealthKitSyncError.unavailable
        }
        try await store.requestAuthorization(toShare: [], read: readTypes)
    }

    func syncIncremental(into bufferStore: LocalBufferStore, fullResync: Bool = false) async {
        guard !isSyncing else { return }
        isSyncing = true
        lastError = nil
        lastWarning = nil
        progress = 0.05
        statusMessage = "Requesting HealthKit access..."

        do {
            try await requestAuthorization()

            let now = Date()
            let preOpStart = RecoveryAnalytics.addDays(
                bufferStore.buffer.settings.surgeryDate,
                -bufferStore.buffer.settings.preOpWindowDays
            )
            let minRunwayStart = min(RecoveryAnalytics.addDays(now, -185), preOpStart)
            let multiYearStart = min(
                RecoveryAnalytics.addDays(bufferStore.buffer.settings.surgeryDate, -730),
                min(RecoveryAnalytics.addDays(now, -730), minRunwayStart)
            )
            let needsBackfill = fullResync
                || bufferStore.buffer.lastSyncedAt == nil
                || bufferStore.buffer.schemaVersion < RecoveryBuffer.currentSchemaVersion

            let startDate: Date
            let breakdownStart: Date
            if needsBackfill {
                startDate = multiYearStart
                breakdownStart = max(multiYearStart, RecoveryAnalytics.addDays(now, -200))
            } else if let last = bufferStore.buffer.lastSyncedAt {
                let overlap = RecoveryAnalytics.addDays(last, -14)
                startDate = max(multiYearStart, overlap)
                breakdownStart = max(RecoveryAnalytics.addDays(now, -200), overlap)
            } else {
                startDate = multiYearStart
                breakdownStart = max(multiYearStart, RecoveryAnalytics.addDays(now, -200))
            }

            var existingStepLengthByDay: [String: Double] = [:]
            for agg in bufferStore.buffer.dailyAggregates where agg.metric == .stepLengthCm {
                existingStepLengthByDay[agg.date] = agg.value
            }

            let report = try await pullMetrics(
                from: startDate,
                breakdownFrom: breakdownStart,
                to: now,
                settings: bufferStore.buffer.settings,
                existingStepLengthByDay: existingStepLengthByDay
            ) { frac, msg in
                self.progress = frac
                self.statusMessage = msg
            }

            var updatedSettings = bufferStore.buffer.settings
            updatedSettings.calibration = report.calibration
            bufferStore.updateSettings(updatedSettings)

            bufferStore.merge(
                aggregates: report.aggregates,
                syncedAt: now,
                schemaVersion: RecoveryBuffer.currentSchemaVersion
            )
            progress = 1.0
            statusMessage = "Synced \(report.succeededMetrics)/\(report.totalMetrics) metrics · \(report.aggregates.count) daily aggregates."
            if !report.failedMetrics.isEmpty {
                lastWarning = "Skipped unavailable metrics: \(report.failedMetrics.joined(separator: ", "))"
            } else if let note = report.calibrationNote {
                lastWarning = note
            }
        } catch {
            lastError = error.localizedDescription
            statusMessage = "Sync did not complete."
        }

        isSyncing = false
    }

    struct PullReport {
        let aggregates: [DailyMetricAggregate]
        let succeededMetrics: Int
        let totalMetrics: Int
        let failedMetrics: [String]
        let calibration: CalibrationProfile
        let calibrationNote: String?
    }

    func pullMetrics(
        from startDate: Date,
        breakdownFrom: Date? = nil,
        to endDate: Date,
        settings: RecoverySettings = .default,
        existingStepLengthByDay: [String: Double] = [:],
        onProgress: @escaping @MainActor (Double, String) -> Void
    ) async throws -> PullReport {
        guard isHealthDataAvailable else {
            throw HealthKitSyncError.unavailable
        }

        var results: [DailyMetricAggregate] = []
        var succeeded = 0
        var failed: [String] = []
        let bdStart = breakdownFrom ?? max(startDate, RecoveryAnalytics.addDays(endDate, -200))

        let vo2Unit = HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        let speedUnit = HKUnit.meter().unitDivided(by: .second())
        let hrUnit = HKUnit.count().unitDivided(by: .minute())

        // 1. Sample-based discrete metrics (gait + stairs + HR + HRV + wrist temp + VO2Max)
        let sampleSpecs: [(RecoveryMetricKey, HKQuantityTypeIdentifier, HKUnit, Double)] = [
            (.asymmetryPct, .walkingAsymmetryPercentage, .percent(), 100.0),
            (.doubleSupportPct, .walkingDoubleSupportPercentage, .percent(), 100.0),
            (.walkSpeedKmh, .walkingSpeed, speedUnit, 3.6),
            (.stepLengthCm, .walkingStepLength, HKUnit.meterUnit(with: .centi), 1.0),
            (.steadinessPct, .appleWalkingSteadiness, .percent(), 100.0),
            (.stairAscentMs, .stairAscentSpeed, speedUnit, 1.0),
            (.stairDescentMs, .stairDescentSpeed, speedUnit, 1.0),
            (.sixMinWalkM, .sixMinuteWalkTestDistance, .meter(), 1.0),
            (.restingHrBpm, .restingHeartRate, hrUnit, 1.0),
            (.walkingHrBpm, .walkingHeartRateAverage, hrUnit, 1.0),
            (.hrvSdnnMs, .heartRateVariabilitySDNN, HKUnit.secondUnit(with: .milli), 1.0),
            (.wristTempC, .appleSleepingWristTemperature, .degreeCelsius(), 1.0),
            (.vo2Max, .vo2Max, vo2Unit, 1.0),
        ]

        // 2. Cumulative daily metrics (distance, steps, exercise, daylight)
        let cumulativeSpecs: [(RecoveryMetricKey, HKQuantityTypeIdentifier, HKUnit)] = [
            (.distanceKm, .distanceWalkingRunning, HKUnit.meterUnit(with: .kilo)),
            (.steps, .stepCount, .count()),
            (.exerciseMin, .appleExerciseTime, .minute()),
            (.daylightMin, .timeInDaylight, .minute()),
        ]

        let totalSteps = sampleSpecs.count + cumulativeSpecs.count + 4
        var stepIdx = 0

        for (key, identifier, unit, scale) in sampleSpecs {
            stepIdx += 1
            onProgress(0.1 + 0.72 * (Double(stepIdx) / Double(totalSteps)), "Reading \(key.shortName)...")
            do {
                let aggs = try await queryDailyQuantityAggregates(
                    metric: key,
                    identifier: identifier,
                    unit: unit,
                    scale: scale,
                    start: startDate,
                    end: endDate
                )
                results.append(contentsOf: aggs)
                succeeded += 1
            } catch {
                failed.append(key.shortName)
            }
        }

        for (key, identifier, unit) in cumulativeSpecs {
            stepIdx += 1
            onProgress(0.1 + 0.72 * (Double(stepIdx) / Double(totalSteps)), "Reading \(key.shortName)...")
            do {
                let aggs = try await queryCumulativeDailyTotals(
                    metric: key,
                    identifier: identifier,
                    unit: unit,
                    start: startDate,
                    end: endDate
                )
                results.append(contentsOf: aggs)
                succeeded += 1
            } catch {
                failed.append(key.shortName)
            }
        }

        stepIdx += 1
        onProgress(0.82, "Reading Running Workouts...")
        var runIntervals: [DateInterval] = []
        var runAggs: [DailyMetricAggregate] = []
        do {
            let runRes = try await queryDailyRunningWorkouts(start: startDate, end: endDate)
            runAggs = runRes.aggregates
            runIntervals = runRes.intervals
            results.append(contentsOf: runAggs)
            succeeded += 1
        } catch {
            failed.append(RecoveryMetricKey.runningKm.shortName)
        }

        // Merge pre-existing & freshly pulled HealthKit step length for calibration + gait-scaled breakdown
        var stepLengthByDay = existingStepLengthByDay
        for agg in results where agg.metric == .stepLengthCm {
            stepLengthByDay[agg.date] = agg.value
        }

        let surgDate = RecoveryAnalytics.startOfDay(settings.surgeryDate)
        let surgStr = RecoveryAnalytics.yyyyMMdd(surgDate)
        let preWindowStartStr = RecoveryAnalytics.yyyyMMdd(
            RecoveryAnalytics.addDays(surgDate, -settings.preOpWindowDays)
        )
        let windowedPreSteps = stepLengthByDay
            .filter { $0.key >= preWindowStartStr && $0.key < surgStr }
            .map(\.value)
        let allPreSteps = stepLengthByDay
            .filter { $0.key < surgStr }
            .map(\.value)
        let preStepVals = windowedPreSteps.isEmpty ? allPreSteps : windowedPreSteps
        let preOpStepCm: Double? = preStepVals.isEmpty
            ? nil
            : (preStepVals.reduce(0, +) / Double(preStepVals.count))

        // 7-day CoreMotion auto-calibration + (2.2) Walk Fatigue & (2.3) Sitting Streaks
        stepIdx += 1
        var motionOutput: CoreMotionCalibrationAndInsightsService.MotionPullOutput?
        var calibrationNote: String?
        if settings.enableCoreMotionInsights {
            onProgress(0.86, "Calibrating 7-day CoreMotion stride & fatigue...")
            motionOutput = await motionService.pullSevenDayCalibrationAndInsights { msg in
                onProgress(0.88, msg)
            }
            if let motionOutput {
                if motionOutput.permissionDenied {
                    calibrationNote = "Motion & Fitness permission denied — using HealthKit step-length/height fallback for calibration."
                } else if !motionOutput.dailyAggregates.isEmpty {
                    results.append(contentsOf: motionOutput.dailyAggregates)
                }
            }
            succeeded += 1
        } else {
            succeeded += 1
        }

        let heightMeters = await queryLatestHeightMeters()
        var calibration = resolveCalibrationProfile(
            existing: settings.calibration,
            motion: motionOutput,
            preOpStepCm: preOpStepCm,
            heightMeters: heightMeters,
            surgeryDate: surgDate,
            now: endDate
        )

        stepIdx += 1
        onProgress(0.92, "Analyzing 10-Min Walking Breakdown...")
        do {
            let distAggs = results.filter { $0.metric == .distanceKm }
            let bdRes = try await queryWalkingBreakdown(
                start: bdStart,
                end: endDate,
                runningIntervals: runIntervals,
                dedupDistanceAggs: distAggs,
                runningAggs: runAggs,
                calibration: calibration,
                stepLengthByDay: stepLengthByDay,
                preOpStepCm: preOpStepCm,
                surgeryDateStr: surgStr
            )
            results.append(contentsOf: bdRes.aggregates)
            calibration.watchIndoorDiscount = bdRes.empiricalWatchDiscount
            succeeded += 1
        } catch {
            failed.append("Walking Breakdown")
        }

        stepIdx += 1
        onProgress(0.96, "Reading Sleep...")
        do {
            let sleepAggs = try await queryDailySleepHours(start: startDate, end: endDate)
            results.append(contentsOf: sleepAggs)
            succeeded += 1
        } catch {
            failed.append(RecoveryMetricKey.sleepHours.shortName)
        }

        return PullReport(
            aggregates: results,
            succeededMetrics: succeeded,
            totalMetrics: totalSteps,
            failedMetrics: failed,
            calibration: calibration,
            calibrationNote: calibrationNote
        )
    }

    private func queryLatestHeightMeters() async -> Double? {
        let hType = HKQuantityType(.height)
        let samples: [HKQuantitySample] = (try? await withCheckedThrowingContinuation { cont in
            let q = HKSampleQuery(
                sampleType: hType,
                predicate: nil,
                limit: 1,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
            ) { _, raw, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: (raw as? [HKQuantitySample]) ?? [])
                }
            }
            store.execute(q)
        }) ?? []
        return samples.first?.quantity.doubleValue(for: .meter())
    }

    private func resolveCalibrationProfile(
        existing: CalibrationProfile?,
        motion: CoreMotionCalibrationAndInsightsService.MotionPullOutput?,
        preOpStepCm: Double?,
        heightMeters: Double?,
        surgeryDate: Date,
        now: Date
    ) -> CalibrationProfile {
        let base = existing ?? .standardDefault
        let daysPost = RecoveryAnalytics.daysBetween(surgeryDate, now)

        var source = base.source
        var sustainedStrideM = base.sustainedStrideM
        var shortStrideM = base.shortWalkStrideM
        var indoorStrideM = base.indoorStrideM
        var naturalCadenceSpm = base.naturalCadenceSpm

        if let motion, let cmStride = motion.measuredSustainedStrideM {
            let cadence = motion.measuredCadenceSpm ?? base.naturalCadenceSpm
            if daysPost >= 0 && daysPost <= 45, let preCm = preOpStepCm, cmStride < (preCm / 100.0) * 0.95 {
                // Guard against calibrating outdoor baseline to an acute post-op limp
                sustainedStrideM = RecoveryAnalytics.clamp((preCm / 100.0) * 1.06, 0.48, 1.05)
                source = .coreMotionAndHealthKit
            } else {
                sustainedStrideM = cmStride
                source = (preOpStepCm != nil) ? .coreMotionAndHealthKit : .coreMotionOnly
            }
            shortStrideM = sustainedStrideM * motion.shortStrideRatio
            indoorStrideM = sustainedStrideM * motion.indoorStrideRatio
            naturalCadenceSpm = cadence
        } else if let motion, let cadence = motion.measuredCadenceSpm, let preCm = preOpStepCm {
            sustainedStrideM = RecoveryAnalytics.clamp((preCm / 100.0) * 1.06, 0.48, 1.05)
            shortStrideM = sustainedStrideM * motion.shortStrideRatio
            indoorStrideM = sustainedStrideM * motion.indoorStrideRatio
            naturalCadenceSpm = cadence
            source = .coreMotionAndHealthKit
        } else if let preCm = preOpStepCm {
            sustainedStrideM = RecoveryAnalytics.clamp((preCm / 100.0) * 1.06, 0.48, 1.05)
            shortStrideM = sustainedStrideM * 0.92
            indoorStrideM = sustainedStrideM * 0.81
            naturalCadenceSpm = 100.0
            source = .healthKitStepLength
        } else if let h = heightMeters, h >= 1.2 && h <= 2.3 {
            sustainedStrideM = RecoveryAnalytics.clamp(h * 0.43, 0.50, 0.98)
            shortStrideM = sustainedStrideM * 0.92
            indoorStrideM = sustainedStrideM * 0.81
            naturalCadenceSpm = 100.0
            source = .healthKitHeight
        } else {
            return CalibrationProfile(
                source: .populationDefault,
                calibratedAt: base.calibratedAt ?? now,
                sustainedStrideM: base.sustainedStrideM,
                shortWalkStrideM: base.shortWalkStrideM,
                indoorStrideM: base.indoorStrideM,
                watchIndoorDiscount: base.watchIndoorDiscount,
                naturalCadenceSpm: base.naturalCadenceSpm,
                sustainedSteps10Min: base.sustainedSteps10Min,
                shortSteps10Min: base.shortSteps10Min
            )
        }

        let sustainedSteps10 = RecoveryAnalytics.clamp((naturalCadenceSpm * 4.95).rounded(), 360.0, 640.0)
        let shortSteps10 = RecoveryAnalytics.clamp((naturalCadenceSpm * 3.55).rounded(), 250.0, 460.0)

        return CalibrationProfile(
            source: source,
            calibratedAt: now,
            sustainedStrideM: sustainedStrideM,
            shortWalkStrideM: shortStrideM,
            indoorStrideM: indoorStrideM,
            watchIndoorDiscount: base.watchIndoorDiscount,
            naturalCadenceSpm: naturalCadenceSpm,
            sustainedSteps10Min: sustainedSteps10,
            shortSteps10Min: shortSteps10
        )
    }

    private func queryDailyRunningWorkouts(start: Date, end: Date) async throws -> (aggregates: [DailyMetricAggregate], intervals: [DateInterval]) {
        let wType = HKObjectType.workoutType()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)

        let workouts: [HKWorkout] = try await withCheckedThrowingContinuation { cont in
            let query = HKSampleQuery(
                sampleType: wType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, raw, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: (raw as? [HKWorkout]) ?? [])
                }
            }
            store.execute(query)
        }

        let kmUnit = HKUnit.meterUnit(with: .kilo)
        let distType = HKQuantityType(.distanceWalkingRunning)
        var byDay: [String: (km: Double, count: Int)] = [:]
        var intervals: [DateInterval] = []

        for w in workouts where w.workoutActivityType == .running {
            if w.endDate > w.startDate {
                intervals.append(DateInterval(start: w.startDate, end: w.endDate))
            }
            let km = w.statistics(for: distType)?.sumQuantity()?.doubleValue(for: kmUnit) ?? 0.0
            guard km > 0 else { continue }
            let dayStr = RecoveryAnalytics.yyyyMMdd(w.startDate)
            let cur = byDay[dayStr] ?? (0.0, 0)
            byDay[dayStr] = (cur.km + km, cur.count + 1)
        }

        let aggs = byDay.keys.sorted().compactMap { dayStr -> DailyMetricAggregate? in
            guard let item = byDay[dayStr] else { return nil }
            return DailyMetricAggregate(
                date: dayStr,
                metric: .runningKm,
                mean: item.km,
                median: item.km,
                minVal: item.km,
                maxVal: item.km,
                sumVal: item.km,
                count: item.count
            )
        }
        return (aggs, intervals)
    }

    private enum SourceDeviceRole {
        case watch
        case phone
        case other
    }

    private func classifySourceRoles() async -> [String: SourceDeviceRole] {
        var roleByBundle: [String: SourceDeviceRole] = [:]

        func inspectSamples(for id: HKQuantityTypeIdentifier) async {
            let qType = HKQuantityType(id)
            let samples: [HKQuantitySample] = (try? await withCheckedThrowingContinuation { cont in
                let query = HKSampleQuery(
                    sampleType: qType,
                    predicate: nil,
                    limit: 250,
                    sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]
                ) { _, raw, error in
                    if let error {
                        cont.resume(throwing: error)
                    } else {
                        cont.resume(returning: (raw as? [HKQuantitySample]) ?? [])
                    }
                }
                store.execute(query)
            }) ?? []

            for s in samples {
                let bundle = s.sourceRevision.source.bundleIdentifier
                if roleByBundle[bundle] != nil { continue }
                let prod = (s.sourceRevision.productType ?? "").lowercased()
                let model = (s.device?.model ?? "").lowercased()
                let name = s.sourceRevision.source.name.lowercased()

                if prod.hasPrefix("watch") || model.contains("watch") || name.contains("watch") || name.contains("ultra") {
                    roleByBundle[bundle] = .watch
                } else if prod.hasPrefix("iphone") || model.contains("iphone") || name.contains("iphone") || name.contains("phone") {
                    roleByBundle[bundle] = .phone
                } else if bundle.hasPrefix("com.apple.health") {
                    roleByBundle[bundle] = .watch
                } else {
                    roleByBundle[bundle] = .other
                }
            }
        }

        await inspectSamples(for: .stepCount)
        await inspectSamples(for: .distanceWalkingRunning)
        return roleByBundle
    }

    private func role(for source: HKSource, map: [String: SourceDeviceRole]) -> SourceDeviceRole {
        if let found = map[source.bundleIdentifier] {
            return found
        }
        let lower = source.name.lowercased()
        if lower.contains("watch") || lower.contains("ultra") {
            return .watch
        }
        if lower.contains("iphone") || lower.contains("phone") {
            return .phone
        }
        if source.bundleIdentifier.hasPrefix("com.apple.health") {
            return .watch
        }
        return .other
    }

    private func queryWalkingBreakdown(
        start: Date,
        end: Date,
        runningIntervals: [DateInterval],
        dedupDistanceAggs: [DailyMetricAggregate],
        runningAggs: [DailyMetricAggregate],
        calibration: CalibrationProfile,
        stepLengthByDay: [String: Double],
        preOpStepCm: Double?,
        surgeryDateStr: String
    ) async throws -> (aggregates: [DailyMetricAggregate], empiricalWatchDiscount: Double) {
        let roleMap = await classifySourceRoles()
        let anchor = RecoveryAnalytics.startOfDay(start)
        let predicate = HKQuery.predicateForSamples(withStart: anchor, end: end, options: .strictStartDate)
        let interval = DateComponents(minute: 10)

        let stepType = HKQuantityType(.stepCount)
        let distType = HKQuantityType(.distanceWalkingRunning)

        async let stepStatsReq: HKStatisticsCollection? = withCheckedThrowingContinuation { cont in
            let q = HKStatisticsCollectionQuery(
                quantityType: stepType,
                quantitySamplePredicate: predicate,
                options: [.cumulativeSum, .separateBySource],
                anchorDate: anchor,
                intervalComponents: interval
            )
            q.initialResultsHandler = { _, stats, error in
                if let error { cont.resume(throwing: error) } else { cont.resume(returning: stats) }
            }
            store.execute(q)
        }

        async let distStatsReq: HKStatisticsCollection? = withCheckedThrowingContinuation { cont in
            let q = HKStatisticsCollectionQuery(
                quantityType: distType,
                quantitySamplePredicate: predicate,
                options: [.cumulativeSum, .separateBySource],
                anchorDate: anchor,
                intervalComponents: interval
            )
            q.initialResultsHandler = { _, stats, error in
                if let error { cont.resume(throwing: error) } else { cont.resume(returning: stats) }
            }
            store.execute(q)
        }

        let (stepColl, distColl) = try await (stepStatsReq, distStatsReq)
        guard let stepColl else { return ([], calibration.watchIndoorDiscount) }

        struct BinData {
            var watchSteps: Double = 0
            var phoneSteps: Double = 0
            var watchKm: Double = 0
            var phoneKm: Double = 0
        }

        var binsByEpoch: [TimeInterval: BinData] = [:]
        let countUnit = HKUnit.count()
        let kmUnit = HKUnit.meterUnit(with: .kilo)

        stepColl.enumerateStatistics(from: anchor, to: end) { stats, _ in
            guard let sources = stats.sources, !sources.isEmpty else { return }
            let key = stats.startDate.timeIntervalSince1970
            var b = binsByEpoch[key] ?? BinData()
            for src in sources {
                guard let v = stats.sumQuantity(for: src)?.doubleValue(for: countUnit), v > 0 else { continue }
                switch self.role(for: src, map: roleMap) {
                case .watch: b.watchSteps += v
                case .phone: b.phoneSteps += v
                case .other: break
                }
            }
            if b.watchSteps > 0 || b.phoneSteps > 0 {
                binsByEpoch[key] = b
            }
        }

        distColl?.enumerateStatistics(from: anchor, to: end) { stats, _ in
            guard let sources = stats.sources, !sources.isEmpty else { return }
            let key = stats.startDate.timeIntervalSince1970
            var b = binsByEpoch[key] ?? BinData()
            for src in sources {
                guard let v = stats.sumQuantity(for: src)?.doubleValue(for: kmUnit), v > 0 else { continue }
                switch self.role(for: src, map: roleMap) {
                case .watch: b.watchKm += v
                case .phone: b.phoneKm += v
                case .other: break
                }
            }
            if b.watchSteps > 0 || b.phoneSteps > 0 || b.watchKm > 0 || b.phoneKm > 0 {
                binsByEpoch[key] = b
            }
        }

        struct DayAccum {
            var bins: [BinData] = []
            var hasWatch = false
            var hasPhone = false
            var totalWatchSteps: Double = 0
            var totalPhoneSteps: Double = 0
            var totalWatchKm: Double = 0
            var totalPhoneKm: Double = 0
        }

        func overlapsRun(_ binStart: Date) -> Bool {
            let binEnd = binStart.addingTimeInterval(600)
            for iv in runningIntervals {
                if iv.start < binEnd && iv.end > binStart {
                    return true
                }
            }
            return false
        }

        var byDay: [String: DayAccum] = [:]
        for (epoch, bin) in binsByEpoch {
            let binDate = Date(timeIntervalSince1970: epoch)
            if overlapsRun(binDate) { continue }
            let dayStr = RecoveryAnalytics.yyyyMMdd(binDate)
            var acc = byDay[dayStr] ?? DayAccum()
            acc.bins.append(bin)
            if bin.watchSteps > 0 { acc.hasWatch = true }
            if bin.phoneSteps > 0 { acc.hasPhone = true }
            acc.totalWatchSteps += bin.watchSteps
            acc.totalPhoneSteps += bin.phoneSteps
            acc.totalWatchKm += bin.watchKm
            acc.totalPhoneKm += bin.phoneKm
            byDay[dayStr] = acc
        }

        let dedupDistByDay = Dictionary(uniqueKeysWithValues: dedupDistanceAggs.map { ($0.date, $0.value) })
        let runByDay = Dictionary(uniqueKeysWithValues: runningAggs.map { ($0.date, $0.value) })

        // Empirically learn Watch-to-iPhone low-density overcount ratio from dual-present bins
        var lowDensityRatios: [Double] = []
        for acc in byDay.values where acc.hasWatch && acc.hasPhone {
            for bin in acc.bins {
                let primarySteps = bin.watchSteps > 0 ? bin.watchSteps : bin.phoneSteps
                if primarySteps < calibration.shortSteps10Min,
                   bin.phoneSteps >= 50,
                   bin.watchSteps >= bin.phoneSteps {
                    lowDensityRatios.append(bin.phoneSteps / bin.watchSteps)
                }
            }
        }
        let empiricalWatchDiscount: Double = {
            guard lowDensityRatios.count >= 15 else { return calibration.watchIndoorDiscount }
            let sorted = lowDensityRatios.sorted()
            let mid = sorted.count / 2
            let med = sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2.0 : sorted[mid]
            return RecoveryAnalytics.clamp(med, 0.72, 0.96)
        }()

        var out: [DailyMetricAggregate] = []
        for dayStr in byDay.keys.sorted() {
            guard let acc = byDay[dayStr] else { continue }
            var sustainedKm = 0.0
            var shortFocusedKm = 0.0
            var indoorConfirmedKm = 0.0
            var indoorWatchKm = 0.0

            let dayGaitFactor: Double = {
                guard dayStr >= surgeryDateStr,
                      let dayCm = stepLengthByDay[dayStr],
                      let preCm = preOpStepCm, preCm > 0 else {
                    return 1.0
                }
                return RecoveryAnalytics.clamp(dayCm / preCm, 0.62, 1.08)
            }()

            let sustStride = calibration.sustainedStrideM * dayGaitFactor
            let shortStride = calibration.shortWalkStrideM * dayGaitFactor
            let indStride = calibration.indoorStrideM * dayGaitFactor

            for bin in acc.bins {
                let primarySteps = bin.watchSteps > 0 ? bin.watchSteps : bin.phoneSteps
                guard primarySteps > 0 else { continue }

                if primarySteps >= calibration.sustainedSteps10Min {
                    sustainedKm += primarySteps * sustStride / 1000.0
                } else if primarySteps >= calibration.shortSteps10Min {
                    shortFocusedKm += primarySteps * shortStride / 1000.0
                } else {
                    if acc.hasWatch && acc.hasPhone {
                        let confirmed = min(bin.watchSteps, bin.phoneSteps)
                        let excess = max(0.0, bin.watchSteps - bin.phoneSteps)
                        indoorConfirmedKm += confirmed * indStride / 1000.0
                        indoorWatchKm += excess * empiricalWatchDiscount * indStride / 1000.0
                    } else if acc.hasWatch {
                        indoorWatchKm += bin.watchSteps * empiricalWatchDiscount * indStride / 1000.0
                    } else {
                        indoorConfirmedKm += bin.phoneSteps * (indStride * 1.05) / 1000.0
                    }
                }
            }

            func emitSum(_ metric: RecoveryMetricKey, _ v: Double) {
                out.append(DailyMetricAggregate(
                    date: dayStr, metric: metric, mean: v, median: v,
                    minVal: v, maxVal: v, sumVal: v, count: acc.bins.count
                ))
            }

            emitSum(.walkSustainedKm, sustainedKm)
            emitSum(.walkShortFocusedKm, shortFocusedKm)
            emitSum(.walkIndoorConfirmedKm, indoorConfirmedKm)
            emitSum(.walkIndoorWatchOnlyKm, indoorWatchKm)

            if let dedupTot = dedupDistByDay[dayStr] {
                let rawWalk = max(0.0, dedupTot - (runByDay[dayStr] ?? 0.0))
                emitSum(.rawHealthKitWalkKm, rawWalk)
            }

            if acc.totalWatchSteps >= 200 && acc.totalWatchKm > 0 {
                let wStride = (acc.totalWatchKm * 100_000.0) / acc.totalWatchSteps
                if wStride >= 25 && wStride <= 130 {
                    out.append(DailyMetricAggregate(
                        date: dayStr, metric: .watchImpliedStrideCm, mean: wStride, median: wStride,
                        minVal: wStride, maxVal: wStride, sumVal: nil, count: acc.bins.count
                    ))
                }
            }
            if acc.totalPhoneSteps >= 200 && acc.totalPhoneKm > 0 {
                let pStride = (acc.totalPhoneKm * 100_000.0) / acc.totalPhoneSteps
                if pStride >= 25 && pStride <= 130 {
                    out.append(DailyMetricAggregate(
                        date: dayStr, metric: .iphoneImpliedStrideCm, mean: pStride, median: pStride,
                        minVal: pStride, maxVal: pStride, sumVal: nil, count: acc.bins.count
                    ))
                }
            }
        }

        return (out, empiricalWatchDiscount)
    }

    private func queryDailyQuantityAggregates(
        metric: RecoveryMetricKey,
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        scale: Double,
        start: Date,
        end: Date
    ) async throws -> [DailyMetricAggregate] {
        let qType = HKQuantityType(identifier)
        let anchor = RecoveryAnalytics.startOfDay(start)
        let predicate = HKQuery.predicateForSamples(withStart: anchor, end: end, options: .strictStartDate)

        do {
            let collection: HKStatisticsCollection? = try await withCheckedThrowingContinuation { cont in
                let query = HKStatisticsCollectionQuery(
                    quantityType: qType,
                    quantitySamplePredicate: predicate,
                    options: [.discreteAverage, .discreteMin, .discreteMax],
                    anchorDate: anchor,
                    intervalComponents: DateComponents(day: 1)
                )
                query.initialResultsHandler = { _, stats, error in
                    if let error {
                        cont.resume(throwing: error)
                    } else {
                        cont.resume(returning: stats)
                    }
                }
                store.execute(query)
            }

            if let collection {
                var out: [DailyMetricAggregate] = []
                collection.enumerateStatistics(from: anchor, to: end) { stats, _ in
                    guard let avgQ = stats.averageQuantity() else { return }
                    let meanVal = avgQ.doubleValue(for: unit) * scale
                    let minVal = stats.minimumQuantity().map { $0.doubleValue(for: unit) * scale }
                    let maxVal = stats.maximumQuantity().map { $0.doubleValue(for: unit) * scale }
                    let dayStr = RecoveryAnalytics.yyyyMMdd(stats.startDate)
                    out.append(DailyMetricAggregate(
                        date: dayStr,
                        metric: metric,
                        mean: meanVal,
                        median: meanVal,
                        minVal: minVal,
                        maxVal: maxVal,
                        sumVal: nil,
                        count: 1
                    ))
                }
                return out
            }
        } catch {
            // Fall back to direct HKSampleQuery if statistics options aren't supported for this type
        }

        let samples: [HKQuantitySample] = try await withCheckedThrowingContinuation { cont in
            let query = HKSampleQuery(
                sampleType: qType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, raw, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: (raw as? [HKQuantitySample]) ?? [])
                }
            }
            store.execute(query)
        }

        var grouped: [String: [Double]] = [:]
        for s in samples {
            let dayStr = RecoveryAnalytics.yyyyMMdd(s.startDate)
            let v = s.quantity.doubleValue(for: unit) * scale
            grouped[dayStr, default: []].append(v)
        }

        return grouped.keys.sorted().compactMap { dayStr -> DailyMetricAggregate? in
            guard let vals = grouped[dayStr], !vals.isEmpty else { return nil }
            let sorted = vals.sorted()
            let meanVal = vals.reduce(0, +) / Double(vals.count)
            let mid = sorted.count / 2
            let medVal = sorted.count % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) / 2.0 : sorted[mid]
            return DailyMetricAggregate(
                date: dayStr,
                metric: metric,
                mean: meanVal,
                median: medVal,
                minVal: sorted.first,
                maxVal: sorted.last,
                sumVal: nil,
                count: vals.count
            )
        }
    }

    private func queryCumulativeDailyTotals(
        metric: RecoveryMetricKey,
        identifier: HKQuantityTypeIdentifier,
        unit: HKUnit,
        start: Date,
        end: Date
    ) async throws -> [DailyMetricAggregate] {
        let qType = HKQuantityType(identifier)
        let anchor = RecoveryAnalytics.startOfDay(start)
        let predicate = HKQuery.predicateForSamples(withStart: anchor, end: end, options: .strictStartDate)

        let collection: HKStatisticsCollection? = try await withCheckedThrowingContinuation { cont in
            let query = HKStatisticsCollectionQuery(
                quantityType: qType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum,
                anchorDate: anchor,
                intervalComponents: DateComponents(day: 1)
            )
            query.initialResultsHandler = { _, stats, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: stats)
                }
            }
            store.execute(query)
        }

        guard let collection else { return [] }
        var out: [DailyMetricAggregate] = []
        collection.enumerateStatistics(from: anchor, to: end) { stats, _ in
            guard let sumQ = stats.sumQuantity() else { return }
            let total = sumQ.doubleValue(for: unit)
            guard total > 0 else { return }
            let dayStr = RecoveryAnalytics.yyyyMMdd(stats.startDate)
            out.append(DailyMetricAggregate(
                date: dayStr,
                metric: metric,
                mean: total,
                median: total,
                minVal: total,
                maxVal: total,
                sumVal: total,
                count: 1
            ))
        }
        return out
    }

    private func queryDailySleepHours(start: Date, end: Date) async throws -> [DailyMetricAggregate] {
        let cType = HKCategoryType(.sleepAnalysis)
        // Expand start by 18h so overnight sleep ending on startDate is captured
        let queryStart = RecoveryAnalytics.addDays(start, -1)
        let predicate = HKQuery.predicateForSamples(withStart: queryStart, end: end, options: .strictStartDate)

        let samples: [HKCategorySample] = try await withCheckedThrowingContinuation { cont in
            let query = HKSampleQuery(
                sampleType: cType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)]
            ) { _, raw, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: (raw as? [HKCategorySample]) ?? [])
                }
            }
            store.execute(query)
        }

        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]

        // Merge all overlapping asleep intervals globally first (Watch + iPhone deduplication),
        // then cluster into continuous sleep episodes separated by > 3 hours, attributing each
        // episode to its wake-up local calendar day (timezone-proof across travel & midnight).
        let rawIntervals = samples
            .filter { asleepValues.contains($0.value) && $0.endDate > $0.startDate }
            .map { ($0.startDate, $0.endDate) }
            .sorted { $0.0 < $1.0 }

        var mergedIntervals: [(Date, Date)] = []
        for iv in rawIntervals {
            if let last = mergedIntervals.last, iv.0 <= last.1 {
                mergedIntervals[mergedIntervals.count - 1] = (last.0, max(last.1, iv.1))
            } else {
                mergedIntervals.append(iv)
            }
        }

        let maxGapSeconds: TimeInterval = 3.0 * 3600.0
        var episodes: [[(Date, Date)]] = []
        for iv in mergedIntervals {
            if var current = episodes.last, let prevEnd = current.last?.1,
               iv.0.timeIntervalSince(prevEnd) <= maxGapSeconds {
                current.append(iv)
                episodes[episodes.count - 1] = current
            } else {
                episodes.append([iv])
            }
        }

        var hoursByWakeDay: [String: (hours: Double, episodeCount: Int)] = [:]
        for ep in episodes {
            guard let epEnd = ep.last?.1 else { continue }
            let totalSec = ep.reduce(0.0) { $0 + $1.1.timeIntervalSince($1.0) }
            let hrs = totalSec / 3600.0
            guard hrs > 0.25 else { continue }
            let wakeDay = RecoveryAnalytics.yyyyMMdd(epEnd)
            let prev = hoursByWakeDay[wakeDay] ?? (0.0, 0)
            hoursByWakeDay[wakeDay] = (prev.hours + hrs, prev.episodeCount + 1)
        }

        var out: [DailyMetricAggregate] = []
        let startStr = RecoveryAnalytics.yyyyMMdd(start)

        for dayStr in hoursByWakeDay.keys.sorted() where dayStr >= startStr {
            guard let entry = hoursByWakeDay[dayStr] else { continue }
            out.append(DailyMetricAggregate(
                date: dayStr,
                metric: .sleepHours,
                mean: entry.hours,
                median: entry.hours,
                minVal: entry.hours,
                maxVal: entry.hours,
                sumVal: entry.hours,
                count: entry.episodeCount
            ))
        }

        return out
    }
}
