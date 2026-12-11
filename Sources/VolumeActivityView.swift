import Charts
import SwiftUI

struct VolumeActivityView: View {
    @EnvironmentObject private var store: LocalBufferStore
    @Binding var timeWindow: ChartTimeWindow

    @State private var exportedPNGURL: URL?
    @State private var showExportSheet = false

    private var buckets26w: [WeeklyVolumeBucket] {
        RecoveryAnalytics.weeklyVolumeBuckets(in: store.buffer, maxWeeks: 26)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("Window", selection: $timeWindow) {
                        ForEach(ChartTimeWindow.allCases) { w in
                            Text(w.rawValue).tag(w)
                        }
                    }
                    .pickerStyle(.segmented)

                    if store.buffer.dailyAggregates.isEmpty {
                        Text("Sync Apple Health on Summary (or load sample data) to render Volume & Walking Breakdown charts.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding()
                    } else {
                        // 1. Lightweight 10-Min Walking Breakdown (Indoor vs Short Focused vs Sustained vs Running)
                        WalkingBreakdownCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        // 2. Stride-Normalized Real Physical Distance vs Raw Apple Health
                        RealVsRawDistanceBridgeCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        // 3. Hardware Stride Audit (Watch vs iPhone Implied Stride cm)
                        HardwareStrideAuditCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        // 3b. Daytime Mobilized Hours & Max Sitting Streak (08:00-21:00)
                        MobilizationAndStiffnessCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        // 4. 26-Week Runway Stacked Weekly Distance
                        WeeklyStackedVolumeCard(
                            buckets: buckets26w,
                            surgeryDate: store.buffer.settings.surgeryDate,
                            usesImperial: store.buffer.settings.usesImperial
                        )
                        .expandableChart()

                        // 5. Daily Distance
                        DailyStackedDistanceCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        // 6. Daily Step Count & Exercise Minutes
                        DailyBarTrendCard(
                            metric: .steps,
                            color: RecoveryPillar.gait.accentColor,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        DailyBarTrendCard(
                            metric: .exerciseMin,
                            color: .green,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        weeklyProgressionList
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Movement Volume")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.buffer.dailyAggregates.isEmpty {
                        Button {
                            exportVolumePNG()
                        } label: {
                            Label("Export PNG", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .sheet(isPresented: $showExportSheet) {
                if let url = exportedPNGURL {
                    PNGExportPreviewSheet(imageURL: url, title: "Movement Volume & Breakdown")
                }
            }
        }
    }

    private var weeklyProgressionList: some View {
        let postWeeks = buckets26w.filter { $0.isPostOp }
        return VStack(alignment: .leading, spacing: 8) {
            Text("Post-Op Weekly Progression")
                .font(.headline)
            if postWeeks.isEmpty {
                Text("No post-op weeks buffered yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(postWeeks.enumerated()).reversed(), id: \.element.id) { idx, wk in
                    let imp = store.buffer.settings.usesImperial
                    let scale = imp ? 0.621371 : 1.0
                    let unit = imp ? "mi" : "km"
                    HStack {
                        Text("Wk \(idx + 1) · \(RecoveryAnalytics.scrubLabel(wk.weekStart, windowStart: postWeeks.first?.weekStart ?? wk.weekStart))")
                            .font(.subheadline)
                        Spacer()
                        Text(String(format: "%.1f %@", wk.totalKm * scale, unit))
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(RecoveryPillar.volume.accentColor)
                        if wk.runKm * scale > 0.1 {
                            Text(String(format: "(%.1f run)", wk.runKm * scale))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(RecoveryPillar.physiology.accentColor)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func exportVolumePNG() {
        let card = ExportableVolumeCardView(buffer: store.buffer)
        if let url = store.renderPNG(
            view: card,
            filename: "movement_volume_\(RecoveryAnalytics.yyyyMMdd(Date())).png",
            size: CGSize(width: 700, height: 470)
        ) {
            exportedPNGURL = url
            showExportSheet = true
        }
    }
}

// MARK: - Walking Breakdown Stacked Bar (5 Tiers, Light 10-Min HealthKit Method)

struct BreakdownSlice: Identifiable {
    let date: Date
    let tier: String
    let km: Double
    var id: String { "\(date.timeIntervalSince1970)-\(tier)" }
}

struct WalkingBreakdownCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    private var buckets: [WalkingBreakdownBucket] {
        RecoveryAnalytics.walkingBreakdownSeries(in: buffer, window: timeWindow)
    }

    private var isWeekly: Bool {
        guard let first = buckets.first?.date, let last = buckets.last?.date else { return false }
        return timeWindow == .oneYear || timeWindow == .allTime || RecoveryAnalytics.daysBetween(first, last) > 100
    }

    private var summaryStats: (avgReal: Double, focusedPct: Double) {
        guard !buckets.isEmpty else { return (0, 0) }
        let totReal = buckets.reduce(0.0) { $0 + $1.realTotalKm }
        let totFocused = buckets.reduce(0.0) { $0 + $1.shortFocusedKm + $1.sustainedWalkKm + $1.runningKm }
        let avg = totReal / Double(buckets.count)
        let pct = totReal > 0 ? (totFocused / totReal * 100.0) : 0
        return (avg, pct)
    }

    private var scrubbedBucket: WalkingBreakdownBucket? {
        guard let sel = selectedDate else { return nil }
        return buckets.min(by: { abs($0.date.timeIntervalSince(sel)) < abs($1.date.timeIntervalSince(sel)) })
    }

    var body: some View {
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Walking Breakdown (10-Min Density)")
                        .font(.subheadline.bold())
                    Text("HealthKit Watch vs. iPhone step-density model · Zero GPS required")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !buckets.isEmpty {
                    Text(String(format: "%.0f%% focused", summaryStats.focusedPct))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.volume.accentColor)
                }
            }

            if buckets.isEmpty {
                Text("Tap Sync Apple Health Now on Summary to run the 10-minute Watch vs. iPhone decomposition.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                let imp = buffer.settings.usesImperial
                let dScale = imp ? 0.621371 : 1.0
                let dUnit = imp ? "mi" : "km"
                if let b = scrubbedBucket {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(format: "%@%@ · Real %.2f %@ (%.0f%% focused)", isWeekly ? "Wk of " : "", RecoveryAnalytics.scrubLabel(b.date, windowStart: start), b.realTotalKm * dScale, dUnit, b.focusedSharePct))
                            .font(.caption.bold().monospacedDigit())
                        Text(String(format: "Sustained %.2f · Short %.2f · Indoor %.2f · Watch Adj %.2f", b.sustainedWalkKm * dScale, b.shortFocusedKm * dScale, b.indoorConfirmedKm * dScale, b.indoorWatchKm * dScale))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                WalkingBreakdownChart(
                    buckets: buckets,
                    isWeekly: isWeekly,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    distanceScale: dScale,
                    selectedDate: $selectedDate,
                    interactive: true
                )
                .chartFrame(height: 195)

                let cal = buffer.settings.calibration ?? .standardDefault
                let sustSpm = Int((cal.sustainedSteps10Min / 10.0).rounded())
                let shortSpm = Int((cal.shortSteps10Min / 10.0).rounded())

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 4) {
                    legendDot("Sustained Walk (≥\(sustSpm) spm)", Color(red: 0.145, green: 0.388, blue: 0.922))
                    legendDot("Short Focused (\(shortSpm)–\(max(shortSpm, sustSpm - 1)) spm)", Color(red: 0.376, green: 0.647, blue: 0.980))
                    legendDot("Indoor Dual-Confirmed", Color(red: 0.392, green: 0.455, blue: 0.545))
                    legendDot("Indoor Watch-Only Adj.", Color(red: 0.580, green: 0.639, blue: 0.722))
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func legendDot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

struct WalkingBreakdownChart: View {
    let buckets: [WalkingBreakdownBucket]
    let isWeekly: Bool
    let surgeryDate: Date
    let displayStart: Date
    var distanceScale: Double = 1.0
    @Binding var selectedDate: Date?
    var interactive: Bool = true

    private var axisEnd: Date? {
        buckets.map(\.date).max()
    }

    private var slices: [BreakdownSlice] {
        var out: [BreakdownSlice] = []
        for b in buckets {
            if b.indoorConfirmedKm > 0 { out.append(BreakdownSlice(date: b.date, tier: "Indoor Confirmed", km: b.indoorConfirmedKm * distanceScale)) }
            if b.indoorWatchKm > 0 { out.append(BreakdownSlice(date: b.date, tier: "Indoor Watch", km: b.indoorWatchKm * distanceScale)) }
            if b.shortFocusedKm > 0 { out.append(BreakdownSlice(date: b.date, tier: "Short Focused", km: b.shortFocusedKm * distanceScale)) }
            if b.sustainedWalkKm > 0 { out.append(BreakdownSlice(date: b.date, tier: "Sustained Walk", km: b.sustainedWalkKm * distanceScale)) }
            if b.runningKm > 0 { out.append(BreakdownSlice(date: b.date, tier: "Running", km: b.runningKm * distanceScale)) }
        }
        return out
    }

    var body: some View {
        if interactive {
            baseChart.chartXSelection(value: $selectedDate)
        } else {
            baseChart
        }
    }

    private var baseChart: some View {
        Chart {
            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(slices) { item in
                BarMark(
                    x: .value("Date", item.date, unit: isWeekly ? .weekOfYear : .day),
                    y: .value("km", item.km)
                )
                .foregroundStyle(by: .value("Tier", item.tier))
            }
        }
        .chartForegroundStyleScale([
            "Indoor Confirmed": Color(red: 0.392, green: 0.455, blue: 0.545).opacity(0.65),
            "Indoor Watch": Color(red: 0.580, green: 0.639, blue: 0.722).opacity(0.45),
            "Short Focused": Color(red: 0.376, green: 0.647, blue: 0.980).opacity(0.88),
            "Sustained Walk": Color(red: 0.145, green: 0.388, blue: 0.922).opacity(0.92),
            "Running": Color(red: 0.918, green: 0.345, blue: 0.047).opacity(0.90),
        ])
        .chartLegend(.hidden)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - Real Stride-Normalized Distance vs Raw Apple Health Bridge

struct RealVsRawDistanceBridgeCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 0.621371 : 1.0
        let dUnit = imp ? "mi" : "km"
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let dailyBuckets = RecoveryAnalytics.walkingBreakdownSeries(in: buffer, window: timeWindow, forceWeekly: false)
        let realMap = Dictionary(uniqueKeysWithValues: dailyBuckets.map { ($0.date, $0.realTotalKm * dScale) })
        let rawMap = Dictionary(uniqueKeysWithValues: dailyBuckets.map { ($0.date, $0.rawTotalKm * dScale) })
        let dates = RecoveryAnalytics.dateRange(for: buffer)

        let realTrend = RecoveryAnalytics.splitRollingMean(series: realMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 7)
            .filter { $0.date >= start }
        let rawTrend = RecoveryAnalytics.splitRollingMean(series: rawMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 7)
            .filter { $0.date >= start }

        let avgDelta: Double? = {
            guard !dailyBuckets.isEmpty else { return nil }
            let d = dailyBuckets.reduce(0.0) { $0 + ($1.realTotalKm - $1.rawTotalKm) * dScale } / Double(dailyBuckets.count)
            return d
        }()

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Real Physical vs. Raw Apple Health (7d)")
                    .font(.subheadline.bold())
                Spacer()
                if let avgDelta {
                    Text(String(format: "Δ %+.2f %@/d", avgDelta, dUnit))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(avgDelta >= 0 ? RecoveryPillar.gait.accentColor : RecoveryPillar.physiology.accentColor)
                }
            }

            if realTrend.isEmpty {
                Text("Sync Apple Health to compare stride-normalized distance vs. raw Apple Health totals.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    if let r = realMap[day], let w = rawMap[day] {
                        Text(String(format: "%@ · Real %.2f %@ vs Raw %.2f %@", RecoveryAnalytics.scrubLabel(day, windowStart: start), r, dUnit, w, dUnit))
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(RecoveryPillar.volume.accentColor)
                    }
                }

                DualSeriesTrendChart(
                    primary: realTrend,
                    secondary: rawTrend,
                    primaryColor: RecoveryPillar.volume.accentColor,
                    secondaryColor: .secondary,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    yUnit: dUnit,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 150)

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.volume.accentColor).frame(width: 7, height: 7)
                        Text("Real Physical (Stride-Calibrated)").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Circle().fill(Color.secondary).frame(width: 7, height: 7)
                        Text("Raw Apple Health").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Watch vs iPhone Implied Stride Audit

struct HardwareStrideAuditCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let imp = buffer.settings.usesImperial
        let sScale = imp ? (1.0 / 2.54) : 1.0
        let sUnit = imp ? "in" : "cm"
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let wMap = RecoveryAnalytics.seriesMap(for: .watchImpliedStrideCm, in: buffer).mapValues { $0 * sScale }
        let pMap = RecoveryAnalytics.seriesMap(for: .iphoneImpliedStrideCm, in: buffer).mapValues { $0 * sScale }
        let dates = RecoveryAnalytics.dateRange(for: buffer)

        let wTrend = RecoveryAnalytics.splitRollingMean(series: wMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= start }
        let pTrend = RecoveryAnalytics.splitRollingMean(series: pMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= start }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Hardware Stride Audit (\(sUnit)/step)")
                    .font(.subheadline.bold())
                Spacer()
                if let wl = wTrend.last?.value, let pl = pTrend.last?.value {
                    Text(String(format: "W %.1f · iP %.1f %@", wl, pl, sUnit))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.gait.accentColor)
                }
            }

            if wTrend.isEmpty && pTrend.isEmpty {
                Text("Implied Watch vs. iPhone stride populates after syncing 10-minute step + distance buckets.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    let wv = wMap[day]
                    let pv = pMap[day]
                    if wv != nil || pv != nil {
                        HStack(spacing: 10) {
                            Text(RecoveryAnalytics.scrubLabel(day, windowStart: start)).font(.caption.bold())
                            if let wv { Text(String(format: "Watch %.1f %@", wv, sUnit)).font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.physiology.accentColor) }
                            if let pv { Text(String(format: "iPhone %.1f %@", pv, sUnit)).font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.gait.accentColor) }
                            Spacer()
                        }
                    }
                }

                DualSeriesTrendChart(
                    primary: pTrend,
                    secondary: wTrend,
                    primaryColor: RecoveryPillar.gait.accentColor,
                    secondaryColor: RecoveryPillar.physiology.accentColor,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    yUnit: sUnit,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 145)

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.gait.accentColor).frame(width: 7, height: 7)
                        Text("iPhone Stride (\(sUnit))").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.physiology.accentColor).frame(width: 7, height: 7)
                        Text("Watch Stride (\(sUnit))").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 2.3 Daytime Mobilization & Sitting Streaks (08:00-21:00)

struct MobilizationAndStiffnessCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let sitMap = RecoveryAnalytics.seriesMap(for: .maxSedentaryStreakMin, in: buffer)
        let activeMap = RecoveryAnalytics.seriesMap(for: .activeWakingHours, in: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let dates = RecoveryAnalytics.dateRange(for: buffer)

        let filteredDates = sitMap.keys.filter { $0 >= start }.sorted()
        let useWeeklyBars: Bool = {
            guard let first = filteredDates.first, let last = filteredDates.last else { return false }
            return timeWindow == .oneYear || timeWindow == .allTime || RecoveryAnalytics.daysBetween(first, last) > 180
        }()

        let rawBars: [DailyPoint] = {
            if !useWeeklyBars {
                return filteredDates.compactMap { dt in sitMap[dt].map { DailyPoint(date: dt, value: $0) } }
            }
            var byWeek: [Date: (sum: Double, count: Int)] = [:]
            for dt in filteredDates {
                guard let v = sitMap[dt] else { continue }
                let wd = RecoveryAnalytics.calendar.component(.weekday, from: dt)
                let diff = (wd - 2 + 7) % 7
                let wk = RecoveryAnalytics.addDays(dt, -diff)
                var cur = byWeek[wk] ?? (0, 0)
                cur.sum += v
                cur.count += 1
                byWeek[wk] = cur
            }
            return byWeek.keys.sorted().compactMap { wk in
                guard let cur = byWeek[wk], cur.count > 0 else { return nil }
                return DailyPoint(date: wk, value: cur.sum / Double(cur.count))
            }
        }()

        let trendAll = RecoveryAnalytics.splitRollingMean(
            series: sitMap,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 5
        ).filter { $0.date >= start }
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        let latestActive = RecoveryAnalytics.recentAverage(series: activeMap, days: 7)
        let latestSit = trendAll.last?.value ?? filteredDates.last.flatMap { sitMap[$0] }

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Daytime Sitting Streaks & Active Hours")
                        .font(.subheadline.bold())
                    Text("Longest daytime inactive stretch (8a–9p) vs. 90-min mobility target")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    if let latestActive {
                        Text(String(format: "%.0f/13 hrs active", latestActive))
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(RecoveryPillar.gait.accentColor)
                    }
                    if let latestSit {
                        Text("Max sit \(Int(latestSit.rounded()))m")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(latestSit <= 95 ? Color.secondary : Color.orange)
                    }
                }
            }

            if rawBars.isEmpty {
                Text("Populates from 7-day CoreMotion on physical iPhone (counts active waking hours ≥60 steps & longest sedentary stretch).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    let s = sitMap[day]
                    let a = activeMap[day]
                    if s != nil || a != nil {
                        HStack(spacing: 10) {
                            Text(RecoveryAnalytics.scrubLabel(day, windowStart: start)).font(.caption.bold())
                            if let s { Text("Max sit \(Int(s.rounded())) min").font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.rhythm.accentColor) }
                            if let a { Text("Active \(Int(a.rounded()))/13 hrs").font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.gait.accentColor) }
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                DailyBarTrendChart(
                    raw: rawBars,
                    trend: trend,
                    baseline: 90.0,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    color: RecoveryPillar.rhythm.accentColor,
                    isWeekly: useWeeklyBars,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 155)

                Text("Dashed line = 90-min movement guide · Shorter streaks mean more frequent movement breaks")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct DualSeriesTrendChart: View {
    let primary: [DailyPoint]
    let secondary: [DailyPoint]
    let primaryColor: Color
    let secondaryColor: Color
    let surgeryDate: Date
    let displayStart: Date
    let yUnit: String
    @Binding var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(primary, secondary)
    }

    private var points: [StairSeriesPoint] {
        primary.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "P-\($0.phase)") } +
        secondary.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "S-\($0.phase)") }
    }

    var body: some View {
        Chart {
            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(points) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value(yUnit, pt.value),
                    series: .value("Series", pt.seriesKey)
                )
                .foregroundStyle(pt.seriesKey.hasPrefix("P") ? primaryColor : secondaryColor)
                .lineStyle(StrokeStyle(lineWidth: 2.1, lineCap: .round))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - 26-Week Stacked Weekly Distance Card

struct WeeklyStackedVolumeCard: View {
    let buckets: [WeeklyVolumeBucket]
    let surgeryDate: Date
    var compact: Bool = false
    var usesImperial: Bool = false

    @Environment(\.isChartExpanded) private var isExpanded
    @State private var selectedDate: Date?

    private var isInteractive: Bool { !compact || isExpanded }

    private var distanceScale: Double { usesImperial ? 0.621371 : 1.0 }
    private var distanceUnit: String { usesImperial ? "mi" : "km" }

    private var preMedian: Double? {
        RecoveryAnalytics.preOpWeeklyMedianKm(buckets: buckets, surgeryDate: surgeryDate)
    }

    private var latestPostWeek: WeeklyVolumeBucket? {
        buckets.filter { $0.isPostOp }.last
    }

    private var scrubbedBucket: WeeklyVolumeBucket? {
        guard isInteractive, let sel = selectedDate else { return nil }
        return buckets.min(by: { abs($0.weekStart.timeIntervalSince(sel)) < abs($1.weekStart.timeIntervalSince(sel)) })
    }

    var body: some View {
        let firstDate = buckets.first?.weekStart ?? surgeryDate
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Weekly Distance (26 Weeks · \(distanceUnit)/wk)")
                    .font(.subheadline.bold())
                Spacer()
                if let preMedian {
                    Text(String(format: "Pre median: %.1f %@/wk", preMedian * distanceScale, distanceUnit))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let b = scrubbedBucket {
                HStack(spacing: 10) {
                    Text("Wk of \(RecoveryAnalytics.scrubLabel(b.weekStart, windowStart: firstDate))")
                        .font(.caption.bold())
                    Text(String(format: "Total %.1f %@", b.totalKm * distanceScale, distanceUnit))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.volume.accentColor)
                    if b.runKm * distanceScale > 0.05 {
                        Text(String(format: "Walk %.1f · Run %.1f", b.walkKm * distanceScale, b.runKm * distanceScale))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            WeeklyStackedVolumeChart(
                buckets: buckets,
                preMedian: preMedian.map { $0 * distanceScale },
                surgeryDate: surgeryDate,
                displayStart: firstDate,
                distanceScale: distanceScale,
                selectedDate: $selectedDate,
                interactive: isInteractive
            )
            .padding(.top, 12)
            .chartFrame(height: compact ? 150 : 185)

            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(RecoveryPillar.volume.accentColor).frame(width: 9, height: 9)
                    Text("Walking").font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(RecoveryPillar.physiology.accentColor).frame(width: 9, height: 9)
                    Text("Running").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer()
                if let latest = latestPostWeek {
                    if let preMedian, preMedian > 0 {
                        let pct = Int((latest.totalKm / preMedian * 100.0).rounded())
                        Text(String(format: "Latest wk: %.1f %@ (%d%%)", latest.totalKm * distanceScale, distanceUnit, pct))
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(RecoveryPillar.volume.accentColor)
                    } else {
                        Text(String(format: "Latest wk: %.1f %@", latest.totalKm * distanceScale, distanceUnit))
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(RecoveryPillar.volume.accentColor)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct WeeklyStackedBarSlice: Identifiable {
    let weekStart: Date
    let category: String
    let km: Double
    let isPostOp: Bool

    var id: String { "\(weekStart.timeIntervalSince1970)-\(category)" }
}

struct WeeklyStackedVolumeChart: View {
    let buckets: [WeeklyVolumeBucket]
    let preMedian: Double?
    let surgeryDate: Date
    let displayStart: Date
    var distanceScale: Double = 1.0
    @Binding var selectedDate: Date?
    var interactive: Bool = true

    private var slices: [WeeklyStackedBarSlice] {
        var out: [WeeklyStackedBarSlice] = []
        for b in buckets {
            if b.walkKm > 0 {
                out.append(WeeklyStackedBarSlice(weekStart: b.weekStart, category: "Walking", km: b.walkKm * distanceScale, isPostOp: b.isPostOp))
            }
            if b.runKm > 0 {
                out.append(WeeklyStackedBarSlice(weekStart: b.weekStart, category: "Running", km: b.runKm * distanceScale, isPostOp: b.isPostOp))
            }
        }
        return out
    }

    var body: some View {
        if interactive {
            baseChart.chartXSelection(value: $selectedDate)
        } else {
            baseChart
        }
    }

    private var baseChart: some View {
        Chart {
            if let preMedian {
                RuleMark(y: .value("Median", preMedian))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.8))
            }

            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Surgery")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
            }

            ForEach(slices) { item in
                BarMark(
                    x: .value("Week", item.weekStart, unit: .weekOfYear),
                    y: .value("km", item.km)
                )
                .foregroundStyle(by: .value("Type", item.category))
            }

            if interactive, let sel = selectedDate {
                RuleMark(x: .value("Selected", sel))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(.secondary.opacity(0.45))
            }
        }
        .chartForegroundStyleScale([
            "Walking": RecoveryPillar.volume.accentColor.opacity(0.86),
            "Running": RecoveryPillar.physiology.accentColor.opacity(0.90),
        ])
        .chartLegend(.hidden)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: buckets.last?.weekStart)
        }
    }
}

// MARK: - Daily Stacked Distance Card + Trend

struct DailyStackedDistanceCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    private var distMap: [Date: Double] {
        RecoveryAnalytics.seriesMap(for: .distanceKm, in: buffer)
    }

    private var runMap: [Date: Double] {
        RecoveryAnalytics.seriesMap(for: .runningKm, in: buffer)
    }

    private var windowStart: Date {
        RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
    }

    private func mondayOfWeek(containing dt: Date) -> Date {
        let wd = RecoveryAnalytics.calendar.component(.weekday, from: dt)
        let diff = (wd - 2 + 7) % 7
        return RecoveryAnalytics.addDays(dt, -diff)
    }

    private var useWeeklyBars: Bool {
        let filteredKeys = distMap.keys.filter { $0 >= windowStart }
        guard let first = filteredKeys.min(), let last = filteredKeys.max() else { return false }
        return timeWindow == .oneYear || timeWindow == .allTime || RecoveryAnalytics.daysBetween(first, last) > 180
    }

    private var slices: [WeeklyStackedBarSlice] {
        let filteredDates = distMap.keys.filter { $0 >= windowStart }.sorted()
        let surg = RecoveryAnalytics.startOfDay(buffer.settings.surgeryDate)

        if !useWeeklyBars {
            return filteredDates.flatMap { dt -> [WeeklyStackedBarSlice] in
                let tot = distMap[dt] ?? 0
                let run = min(tot, runMap[dt] ?? 0)
                let walk = max(0, tot - run)
                let isPost = dt >= surg
                var arr: [WeeklyStackedBarSlice] = []
                if walk > 0 {
                    arr.append(WeeklyStackedBarSlice(weekStart: dt, category: "Walking", km: walk, isPostOp: isPost))
                }
                if run > 0 {
                    arr.append(WeeklyStackedBarSlice(weekStart: dt, category: "Running", km: run, isPostOp: isPost))
                }
                return arr
            }
        }

        // Bucket into weekly daily-mean bars so Y-axis stays km/day aligned with pre-op baseline
        var byWeek: [Date: (walkSum: Double, runSum: Double, count: Int)] = [:]
        for dt in filteredDates {
            let wk = mondayOfWeek(containing: dt)
            let tot = distMap[dt] ?? 0
            let run = min(tot, runMap[dt] ?? 0)
            let walk = max(0, tot - run)
            var cur = byWeek[wk] ?? (0, 0, 0)
            cur.walkSum += walk
            cur.runSum += run
            cur.count += 1
            byWeek[wk] = cur
        }
        return byWeek.keys.sorted().flatMap { wk -> [WeeklyStackedBarSlice] in
            guard let cur = byWeek[wk], cur.count > 0 else { return [] }
            let meanWalk = cur.walkSum / Double(cur.count)
            let meanRun = cur.runSum / Double(cur.count)
            let isPost = wk >= mondayOfWeek(containing: surg)
            var arr: [WeeklyStackedBarSlice] = []
            if meanWalk > 0 {
                arr.append(WeeklyStackedBarSlice(weekStart: wk, category: "Walking", km: meanWalk, isPostOp: isPost))
            }
            if meanRun > 0 {
                arr.append(WeeklyStackedBarSlice(weekStart: wk, category: "Running", km: meanRun, isPostOp: isPost))
            }
            return arr
        }
    }

    private var trendPoints: [DailyPoint] {
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let pts = RecoveryAnalytics.splitRollingMean(
            series: distMap,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 7
        ).filter { $0.date >= windowStart }
        return RecoveryAnalytics.downsample(pts, maxCount: 260)
    }

    private var scrubbedText: String? {
        guard let sel = selectedDate else { return nil }
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 0.621371 : 1.0
        let dUnit = imp ? "mi" : "km"
        let day = RecoveryAnalytics.startOfDay(sel)
        if let v = distMap[day] {
            let r = runMap[day] ?? 0
            if r > 0.1 {
                return String(format: "%@ · %.2f %@ (%.2f run)", RecoveryAnalytics.scrubLabel(day, windowStart: windowStart), v * dScale, dUnit, r * dScale)
            }
            return String(format: "%@ · %.2f %@", RecoveryAnalytics.scrubLabel(day, windowStart: windowStart), v * dScale, dUnit)
        }
        return nil
    }

    var body: some View {
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 0.621371 : 1.0
        let dUnit = imp ? "mi" : "km"
        let baseline = RecoveryAnalytics.preOpBaseline(for: .distanceKm, in: buffer).map { $0 * dScale }
        let scaledSlices = slices.map {
            WeeklyStackedBarSlice(weekStart: $0.weekStart, category: $0.category, km: $0.km * dScale, isPostOp: $0.isPostOp)
        }
        let scaledTrend = trendPoints.map {
            DailyPoint(date: $0.date, value: $0.value * dScale, phase: $0.phase)
        }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Daily Distance (\(dUnit)/day)")
                    .font(.subheadline.bold())
                Spacer()
                if let baseline {
                    Text(String(format: "Pre-op: %.1f %@/d", baseline, dUnit))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let scrubbedText {
                Text(scrubbedText)
                    .font(.caption.bold().monospacedDigit())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(.tertiarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            DailyDistanceChart(
                slices: scaledSlices,
                trend: scaledTrend,
                baseline: baseline,
                surgeryDate: buffer.settings.surgeryDate,
                displayStart: windowStart,
                isWeekly: useWeeklyBars,
                selectedDate: $selectedDate,
                interactive: true
            )
            .chartFrame(height: 185)

            if let last7 = RecoveryAnalytics.recentAverage(series: distMap, days: 7) {
                Text(String(format: "Latest 7-day average: %.2f %@/day", last7 * dScale, dUnit))
                    .font(.caption.bold().monospacedDigit())
                    .foregroundStyle(RecoveryPillar.volume.accentColor)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct DailyDistanceChart: View {
    let slices: [WeeklyStackedBarSlice]
    let trend: [DailyPoint]
    let baseline: Double?
    let surgeryDate: Date
    let displayStart: Date
    var isWeekly: Bool = false
    @Binding var selectedDate: Date?
    var interactive: Bool = true

    private var axisEnd: Date? {
        [slices.map(\.weekStart).max(), trend.map(\.date).max()].compactMap { $0 }.max()
    }

    var body: some View {
        if interactive {
            baseChart.chartXSelection(value: $selectedDate)
        } else {
            baseChart
        }
    }

    private var baseChart: some View {
        Chart {
            if let baseline {
                RuleMark(y: .value("Baseline", baseline))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.8))
            }
            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(slices) { item in
                BarMark(
                    x: .value("Date", item.weekStart, unit: isWeekly ? .weekOfYear : .day),
                    y: .value("km", item.km)
                )
                .foregroundStyle(by: .value("Type", item.category))
            }

            ForEach(trend) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value("7d", pt.value),
                    series: .value("Phase", pt.phase)
                )
                .foregroundStyle(Color.primary)
                .lineStyle(StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
        }
        .chartForegroundStyleScale([
            "Walking": RecoveryPillar.volume.accentColor.opacity(0.75),
            "Running": RecoveryPillar.physiology.accentColor.opacity(0.85),
        ])
        .chartLegend(.hidden)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - Generic Daily Bar + 7d Trend Card (Steps, Exercise, Daylight)

struct DailyBarTrendCard: View {
    let metric: RecoveryMetricKey
    let color: Color
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    private var map: [Date: Double] {
        RecoveryAnalytics.seriesMap(for: metric, in: buffer)
    }

    private var windowStart: Date {
        RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
    }

    private var useWeeklyBars: Bool {
        let filteredKeys = map.keys.filter { $0 >= windowStart }
        guard let first = filteredKeys.min(), let last = filteredKeys.max() else { return false }
        return timeWindow == .oneYear || timeWindow == .allTime || RecoveryAnalytics.daysBetween(first, last) > 180
    }

    private var rawPoints: [DailyPoint] {
        let filtered = map.keys.filter { $0 >= windowStart }.sorted()
        if !useWeeklyBars {
            return filtered.compactMap { dt in
                map[dt].map { DailyPoint(date: dt, value: $0) }
            }
        }
        var byWeek: [Date: (sum: Double, count: Int)] = [:]
        for dt in filtered {
            guard let v = map[dt] else { continue }
            let wd = RecoveryAnalytics.calendar.component(.weekday, from: dt)
            let diff = (wd - 2 + 7) % 7
            let wk = RecoveryAnalytics.addDays(dt, -diff)
            var cur = byWeek[wk] ?? (0, 0)
            cur.sum += v
            cur.count += 1
            byWeek[wk] = cur
        }
        return byWeek.keys.sorted().compactMap { wk in
            guard let cur = byWeek[wk], cur.count > 0 else { return nil }
            return DailyPoint(date: wk, value: cur.sum / Double(cur.count))
        }
    }

    private var trendPoints: [DailyPoint] {
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let pts = RecoveryAnalytics.splitRollingMean(
            series: map,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 7
        ).filter { $0.date >= windowStart }
        return RecoveryAnalytics.downsample(pts, maxCount: 260)
    }

    var body: some View {
        let baseline = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(metric.displayName) (\(metric.unit))")
                    .font(.subheadline.bold())
                Spacer()
                if let baseline {
                    Text("Pre-op: \(metric.format(baseline)) \(metric.unit)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if rawPoints.isEmpty {
                Text("No \(metric.shortName.lowercased()) records in this window yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    if let v = map[day] {
                        Text("\(RecoveryAnalytics.scrubLabel(day, windowStart: windowStart)) · \(metric.format(v)) \(metric.unit)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(color)
                    }
                }

                DailyBarTrendChart(
                    raw: rawPoints,
                    trend: trendPoints,
                    baseline: baseline,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: windowStart,
                    color: color,
                    isWeekly: useWeeklyBars,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 155)

                if let last7 = RecoveryAnalytics.recentAverage(series: map, days: 7) {
                    Text("Latest 7-day average: \(metric.format(last7)) \(metric.unit)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(color)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct DailyBarTrendChart: View {
    let raw: [DailyPoint]
    let trend: [DailyPoint]
    let baseline: Double?
    let surgeryDate: Date
    let displayStart: Date
    let color: Color
    var isWeekly: Bool = false
    @Binding var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(raw, trend)
    }

    var body: some View {
        Chart {
            if let baseline {
                RuleMark(y: .value("Baseline", baseline))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.8))
            }
            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(raw) { pt in
                BarMark(
                    x: .value("Date", pt.date, unit: isWeekly ? .weekOfYear : .day),
                    y: .value("Val", pt.value)
                )
                .foregroundStyle(color.opacity(0.32))
            }

            ForEach(trend) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value("7d", pt.value),
                    series: .value("Phase", pt.phase)
                )
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: 2.1, lineCap: .round))
            }
        }
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - Publication-Grade Exportable Volume PNG Card

struct ExportableVolumeCardView: View {
    let buffer: RecoveryBuffer

    var body: some View {
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 0.621371 : 1.0
        let dUnit = imp ? "mi" : "km"
        let buckets = RecoveryAnalytics.weeklyVolumeBuckets(in: buffer, maxWeeks: 26)
        let preMedian = RecoveryAnalytics.preOpWeeklyMedianKm(buckets: buckets, surgeryDate: buffer.settings.surgeryDate)
        let latestWk = buckets.filter { $0.isPostOp }.last
        let bdBuckets = RecoveryAnalytics.walkingBreakdownSeries(in: buffer, window: .sinceSurgery)
        let zoomStart = RecoveryAnalytics.windowStart(for: .sinceSurgery, in: buffer)
        let firstWk = buckets.first?.weekStart ?? buffer.settings.surgeryDate

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                if let latestWk, let preMedian, preMedian > 0 {
                    let pct = Int((latestWk.totalKm / preMedian * 100.0).rounded())
                    Text(String(format: "Movement Volume: %.1f %@/wk (%d%% of Pre-Op Median)", latestWk.totalKm * dScale, dUnit, pct))
                        .font(.system(size: 17.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                } else {
                    Text("Movement Volume: 26-Week Runway & Walking Breakdown")
                        .font(.system(size: 17.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                }
                Text("Weekly total (top) & 10-min step-density breakdown (bottom): Indoor · Short Walk · Sustained · Run")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Weekly Distance (\(dUnit)/wk)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                    Spacer()
                    if let preMedian {
                        Text(String(format: "Pre-op median: %.1f %@/wk", preMedian * dScale, dUnit))
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
                    }
                }
                WeeklyStackedVolumeChart(
                    buckets: buckets,
                    preMedian: preMedian.map { $0 * dScale },
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: firstWk,
                    distanceScale: dScale,
                    selectedDate: .constant(nil),
                    interactive: false
                )
                .padding(.top, 10)
                .frame(height: 145)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Walking Breakdown Since Surgery (\(dUnit)/day)")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                    Spacer()
                    Text("Sustained · Short · Indoor")
                        .font(.system(size: 10))
                        .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
                }
                WalkingBreakdownChart(
                    buckets: bdBuckets,
                    isWeekly: false,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: zoomStart,
                    distanceScale: dScale,
                    selectedDate: .constant(nil),
                    interactive: false
                )
                .frame(height: 132)
            }

            Text("Source: On-device Apple Health buffer (10-min Watch vs. iPhone step-density calibration).")
                .font(.system(size: 10))
                .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
        }
        .padding(22)
        .background(Color.white)
    }
}
