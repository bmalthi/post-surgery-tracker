import CoreMotion
import Foundation

@MainActor
final class CoreMotionCalibrationAndInsightsService {
    struct MotionPullOutput {
        let measuredCadenceSpm: Double?
        let measuredSustainedStrideM: Double?
        let shortStrideRatio: Double
        let indoorStrideRatio: Double
        let dailyAggregates: [DailyMetricAggregate]
        let permissionDenied: Bool
    }

    private let pedometer = CMPedometer()
    private let activityManager = CMMotionActivityManager()

    func pullSevenDayCalibrationAndInsights(
        onProgress: @escaping @MainActor (String) -> Void
    ) async -> MotionPullOutput? {
        guard CMPedometer.isStepCountingAvailable() else {
            return nil
        }

        let now = Date()
        let endTs = floor(now.timeIntervalSince1970 / 60.0) * 60.0
        let endDate = Date(timeIntervalSince1970: endTs)
        let startDate = Date(timeIntervalSince1970: endTs - (7.0 * 86_400.0 - 300.0))

        onProgress("Calibrating 7-day cadence & stride from CoreMotion...")

        // Pass A: Query CMMotionActivity transitions and extract walking bouts (<=30s gap merge)
        let rawActivities: [CMMotionActivity]
        if CMMotionActivityManager.isActivityAvailable() {
            do {
                rawActivities = try await queryActivities(from: startDate, to: endDate)
            } catch {
                if Self.isMotionAuthError(error) {
                    return MotionPullOutput(
                        measuredCadenceSpm: nil,
                        measuredSustainedStrideM: nil,
                        shortStrideRatio: 0.92,
                        indoorStrideRatio: 0.81,
                        dailyAggregates: [],
                        permissionDenied: true
                    )
                }
                rawActivities = []
            }
        } else {
            rawActivities = []
        }

        var mergedBouts: [(start: Date, end: Date)] = []
        for i in 0..<rawActivities.count {
            let cur = rawActivities[i]
            guard cur.walking && !cur.running && !cur.automotive && !cur.cycling else { continue }
            let nextStart = (i + 1 < rawActivities.count) ? rawActivities[i + 1].startDate : endDate
            guard nextStart > cur.startDate else { continue }
            if let last = mergedBouts.last, cur.startDate.timeIntervalSince(last.end) <= 30.0 {
                mergedBouts[mergedBouts.count - 1].end = max(last.end, nextStart)
            } else {
                mergedBouts.append((cur.startDate, nextStart))
            }
        }

        let longAndMedBouts = mergedBouts.filter { $0.end.timeIntervalSince($0.start) >= 60.0 }
        let shortBouts = Array(
            mergedBouts
                .filter {
                    let dur = $0.end.timeIntervalSince($0.start)
                    return dur >= 15.0 && dur < 60.0
                }
                .suffix(40)
        )

        // Build 1-minute spans for bouts >= 60s, capped to most recent 650 minutes
        struct IndexedMinuteSpan {
            let boutIndex: Int
            let boutDurationS: Double
            let start: Date
            let end: Date
        }

        var minuteSpansReversed: [IndexedMinuteSpan] = []
        for (bIdx, bout) in longAndMedBouts.enumerated().reversed() {
            let boutDur = bout.end.timeIntervalSince(bout.start)
            var t = bout.start
            var localSpans: [IndexedMinuteSpan] = []
            while t < bout.end {
                let mEnd = min(bout.end, t.addingTimeInterval(60.0))
                if mEnd.timeIntervalSince(t) >= 20.0 {
                    localSpans.append(IndexedMinuteSpan(boutIndex: bIdx, boutDurationS: boutDur, start: t, end: mEnd))
                }
                t = t.addingTimeInterval(60.0)
            }
            for s in localSpans.reversed() {
                if minuteSpansReversed.count >= 650 { break }
                minuteSpansReversed.append(s)
            }
            if minuteSpansReversed.count >= 650 { break }
        }
        let minuteSpans = Array(minuteSpansReversed.reversed())

        struct QueriedMinute {
            let boutIndex: Int
            let boutDurationS: Double
            let start: Date
            let steps: Int
            let distanceM: Double?
        }

        var minuteResults: [QueriedMinute] = []
        minuteResults.reserveCapacity(minuteSpans.count)

        let batchSize = 8
        var mIdx = 0
        do {
            while mIdx < minuteSpans.count {
                let mEnd = min(minuteSpans.count, mIdx + batchSize)
                let slice = Array(minuteSpans[mIdx..<mEnd])
                let raw = try await queryPedometerBatch(slice.map { ($0.start, $0.end) })
                for (item, span) in zip(raw, slice) {
                    guard let data = item.1 else { continue }
                    minuteResults.append(QueriedMinute(
                        boutIndex: span.boutIndex,
                        boutDurationS: span.boutDurationS,
                        start: span.start,
                        steps: data.numberOfSteps.intValue,
                        distanceM: data.distance?.doubleValue
                    ))
                }
                mIdx = mEnd
            }
        } catch {
            if Self.isMotionAuthError(error) {
                return MotionPullOutput(
                    measuredCadenceSpm: nil,
                    measuredSustainedStrideM: nil,
                    shortStrideRatio: 0.92,
                    indoorStrideRatio: 0.81,
                    dailyAggregates: [],
                    permissionDenied: true
                )
            }
        }

        var shortBoutStrides: [Double] = []
        if !shortBouts.isEmpty {
            var sIdx = 0
            while sIdx < shortBouts.count {
                let sEnd = min(shortBouts.count, sIdx + batchSize)
                let batch = Array(shortBouts[sIdx..<sEnd])
                if let raw = try? await queryPedometerBatch(batch) {
                    for (_, data) in raw {
                        guard let data else { continue }
                        let st = data.numberOfSteps.intValue
                        if st >= 12, let dist = data.distance?.doubleValue, dist > 0 {
                            let ratio = dist / Double(st)
                            if ratio >= 0.25 && ratio <= 1.15 {
                                shortBoutStrides.append(ratio)
                            }
                        }
                    }
                }
                sIdx = sEnd
            }
        }

        // Calibration statistics from 1-min slices
        let steadyCadenceVals = minuteResults.filter { $0.steps >= 65 }.map { Double($0.steps) }
        let measuredCadenceSpm: Double? = steadyCadenceVals.count >= 8
            ? RecoveryAnalytics.clamp(Self.percentile(steadyCadenceVals, p: 0.75), 72.0, 130.0)
            : nil

        let sustainedStrides = minuteResults.compactMap { m -> Double? in
            guard m.steps >= 75, let d = m.distanceM, d > 0 else { return nil }
            let r = d / Double(m.steps)
            return (r >= 0.35 && r <= 1.30) ? r : nil
        }
        let measuredSustainedStrideM: Double? = sustainedStrides.count >= 8
            ? RecoveryAnalytics.clamp(Self.percentile(sustainedStrides, p: 0.75), 0.45, 1.05)
            : nil

        let shortSlices = minuteResults.compactMap { m -> Double? in
            guard m.steps >= 40, m.steps < 75, let d = m.distanceM, d > 0 else { return nil }
            let r = d / Double(m.steps)
            return (r >= 0.30 && r <= 1.20) ? r : nil
        }
        let shortStrideRatio: Double = {
            guard let sust = measuredSustainedStrideM, sust > 0, shortSlices.count >= 5 else { return 0.92 }
            let med = Self.percentile(shortSlices, p: 0.50)
            return RecoveryAnalytics.clamp(med / sust, 0.86, 0.98)
        }()

        let microSlices = minuteResults.compactMap { m -> Double? in
            guard m.steps >= 12, m.steps < 40, let d = m.distanceM, d > 0 else { return nil }
            let r = d / Double(m.steps)
            return (r >= 0.25 && r <= 1.15) ? r : nil
        } + shortBoutStrides
        let indoorStrideRatio: Double = {
            guard let sust = measuredSustainedStrideM, sust > 0, microSlices.count >= 5 else { return 0.81 }
            let med = Self.percentile(microSlices, p: 0.50)
            return RecoveryAnalytics.clamp(med / sust, 0.74, 0.90)
        }()

        var outAggregates: [DailyMetricAggregate] = []

        // 2.2A: Steady Walk Cadence (spm) per day
        var steadyByDay: [String: [Double]] = [:]
        for m in minuteResults where m.steps >= 65 {
            let dayStr = RecoveryAnalytics.yyyyMMdd(m.start)
            steadyByDay[dayStr, default: []].append(Double(m.steps))
        }
        for dayStr in steadyByDay.keys.sorted() {
            guard let vals = steadyByDay[dayStr], !vals.isEmpty else { continue }
            let meanVal = vals.reduce(0, +) / Double(vals.count)
            let medVal = Self.percentile(vals, p: 0.50)
            outAggregates.append(DailyMetricAggregate(
                date: dayStr,
                metric: .steadyCadenceSpm,
                mean: meanVal,
                median: medVal,
                minVal: vals.min(),
                maxVal: vals.max(),
                sumVal: nil,
                count: vals.count
            ))
        }

        // 2.2B: Late-Walk Pace Retention (%) on bouts >= 8 min with >= 6 active minutes (>=45 spm)
        let groupedByBout = Dictionary(grouping: minuteResults.filter { $0.boutDurationS >= 480.0 }, by: \.boutIndex)
        var retentionByDay: [String: [Double]] = [:]
        for (_, mins) in groupedByBout {
            let active = mins.filter { $0.steps >= 45 }.sorted { $0.start < $1.start }
            guard active.count >= 6 else { continue }
            let earlyCount = active.count / 2
            let lateStart = max(1, (active.count * 2) / 3)
            guard earlyCount > 0, lateStart < active.count else { continue }
            let earlyMean = active[0..<earlyCount].map { Double($0.steps) }.reduce(0, +) / Double(earlyCount)
            let lateSlice = active[lateStart..<active.count]
            let lateMean = lateSlice.map { Double($0.steps) }.reduce(0, +) / Double(lateSlice.count)
            guard earlyMean > 0 else { continue }
            let retentionPct = RecoveryAnalytics.clamp((lateMean / earlyMean) * 100.0, 50.0, 115.0)
            let dayStr = RecoveryAnalytics.yyyyMMdd(active[0].start)
            retentionByDay[dayStr, default: []].append(retentionPct)
        }
        for dayStr in retentionByDay.keys.sorted() {
            guard let vals = retentionByDay[dayStr], !vals.isEmpty else { continue }
            let meanVal = vals.reduce(0, +) / Double(vals.count)
            let medVal = Self.percentile(vals, p: 0.50)
            outAggregates.append(DailyMetricAggregate(
                date: dayStr,
                metric: .walkPaceRetentionPct,
                mean: meanVal,
                median: medVal,
                minVal: vals.min(),
                maxVal: vals.max(),
                sumVal: nil,
                count: vals.count
            ))
        }

        // Pass B (2.3): Daytime 15-minute blocks (08:00..<21:00 local) -> Mobilized Waking Hours & Max Sitting Streak
        onProgress("Measuring 7-day daytime sitting & mobilization streaks...")
        let cal = RecoveryAnalytics.calendar
        var dayCursor = RecoveryAnalytics.startOfDay(startDate)
        let lastDay = RecoveryAnalytics.startOfDay(endDate)

        var daytimeSpans: [(dayStr: String, hour: Int, start: Date, end: Date)] = []
        while dayCursor <= lastDay {
            let day08 = cal.date(bySettingHour: 8, minute: 0, second: 0, of: dayCursor) ?? dayCursor
            let day21 = cal.date(bySettingHour: 21, minute: 0, second: 0, of: dayCursor) ?? dayCursor
            let wStart = max(startDate, day08)
            let wEnd = min(endDate, day21)
            if wEnd.timeIntervalSince(wStart) >= 4.0 * 3600.0 {
                let dStr = RecoveryAnalytics.yyyyMMdd(dayCursor)
                var t = wStart
                while t < wEnd {
                    let bEnd = min(wEnd, t.addingTimeInterval(900.0))
                    if bEnd.timeIntervalSince(t) >= 300.0 {
                        let hr = cal.component(.hour, from: t)
                        daytimeSpans.append((dayStr: dStr, hour: hr, start: t, end: bEnd))
                    }
                    t = t.addingTimeInterval(900.0)
                }
            }
            dayCursor = RecoveryAnalytics.addDays(dayCursor, 1)
        }

        var blocksByDay: [String: [(hour: Int, steps: Int)]] = [:]
        var dIdx = 0
        while dIdx < daytimeSpans.count {
            let dEnd = min(daytimeSpans.count, dIdx + batchSize)
            let slice = Array(daytimeSpans[dIdx..<dEnd])
            if let raw = try? await queryPedometerBatch(slice.map { ($0.start, $0.end) }) {
                for (item, span) in zip(raw, slice) {
                    let steps = item.1?.numberOfSteps.intValue ?? 0
                    blocksByDay[span.dayStr, default: []].append((hour: span.hour, steps: steps))
                }
            }
            dIdx = dEnd
        }

        for dayStr in blocksByDay.keys.sorted() {
            guard let blocks = blocksByDay[dayStr], blocks.count >= 16 else { continue }

            // Hours with >= 60 total steps
            var stepsByHour: [Int: Int] = [:]
            var currentStreak = 0
            var maxStreak = 0
            for b in blocks {
                stepsByHour[b.hour, default: 0] += b.steps
                if b.steps < 25 {
                    currentStreak += 1
                    if currentStreak > maxStreak { maxStreak = currentStreak }
                } else {
                    currentStreak = 0
                }
            }

            let activeHours = Double(stepsByHour.values.filter { $0 >= 60 }.count)
            let maxSitMin = Double(maxStreak * 15)

            outAggregates.append(DailyMetricAggregate(
                date: dayStr,
                metric: .activeWakingHours,
                mean: activeHours,
                median: activeHours,
                minVal: activeHours,
                maxVal: activeHours,
                sumVal: activeHours,
                count: blocks.count
            ))
            outAggregates.append(DailyMetricAggregate(
                date: dayStr,
                metric: .maxSedentaryStreakMin,
                mean: maxSitMin,
                median: maxSitMin,
                minVal: maxSitMin,
                maxVal: maxSitMin,
                sumVal: nil,
                count: blocks.count
            ))
        }

        return MotionPullOutput(
            measuredCadenceSpm: measuredCadenceSpm,
            measuredSustainedStrideM: measuredSustainedStrideM,
            shortStrideRatio: shortStrideRatio,
            indoorStrideRatio: indoorStrideRatio,
            dailyAggregates: outAggregates,
            permissionDenied: false
        )
    }

    // MARK: - Helpers

    private static func percentile(_ values: [Double], p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let clampedP = max(0.0, min(1.0, p))
        let idx = clampedP * Double(sorted.count - 1)
        let lo = Int(floor(idx))
        let hi = Int(ceil(idx))
        if lo == hi { return sorted[lo] }
        let frac = idx - Double(lo)
        return sorted[lo] * (1.0 - frac) + sorted[hi] * frac
    }

    private nonisolated static func isMotionAuthError(_ error: Error) -> Bool {
        let nsErr = error as NSError
        return nsErr.domain == CMErrorDomain &&
            (nsErr.code == Int(CMErrorMotionActivityNotAuthorized.rawValue) ||
             nsErr.code == Int(CMErrorNotAuthorized.rawValue))
    }

    private func queryPedometerBatch(_ spans: [(Date, Date)]) async throws -> [((Date, Date), CMPedometerData?)] {
        try await withThrowingTaskGroup(of: (Int, CMPedometerData?).self) { group in
            for (i, span) in spans.enumerated() {
                group.addTask { [pedometer] in
                    let data = try await Self.queryPedometer(pedometer, from: span.0, to: span.1)
                    return (i, data)
                }
            }
            var ordered = Array<CMPedometerData?>(repeating: nil, count: spans.count)
            for try await (i, data) in group {
                ordered[i] = data
            }
            return zip(spans, ordered).map { ($0, $1) }
        }
    }

    private func queryActivities(from start: Date, to end: Date) async throws -> [CMMotionActivity] {
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        return try await withCheckedThrowingContinuation { cont in
            activityManager.queryActivityStarting(from: start, to: end, to: queue) { activities, error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume(returning: activities ?? [])
                }
            }
        }
    }

    private nonisolated static func queryPedometer(
        _ pedometer: CMPedometer,
        from start: Date,
        to end: Date
    ) async throws -> CMPedometerData? {
        try await withCheckedThrowingContinuation { cont in
            pedometer.queryPedometerData(from: start, to: end) { data, error in
                if let error {
                    if isMotionAuthError(error) {
                        cont.resume(throwing: error)
                    } else {
                        cont.resume(returning: nil)
                    }
                } else {
                    cont.resume(returning: data)
                }
            }
        }
    }
}
