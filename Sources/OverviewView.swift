import Charts
import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var store: LocalBufferStore
    @EnvironmentObject private var healthKit: HealthKitRecoveryService
    @EnvironmentObject private var watchManager: PhoneWatchSessionManager
    @EnvironmentObject private var reminders: ReminderScheduler

    @Binding var selectedTab: AppTab
    @Binding var timeWindow: ChartTimeWindow

    @State private var showCheckInSheet = false
    @State private var showProfileSheet = false

    private var daysPostOp: Int {
        RecoveryAnalytics.daysBetween(store.buffer.settings.surgeryDate, Date())
    }

    private var weeksPostOpText: String {
        if daysPostOp < 0 {
            return "Pre-Op (T\(daysPostOp)d)"
        }
        let wk = Double(daysPostOp) / 7.0
        return String(format: "Week %.1f Post-Op · Day %d", wk, daysPostOp)
    }

    private var scorecardData: (series: [ScorecardSeries], summaries: [PillarSummary]) {
        RecoveryAnalytics.computeScorecards(in: store.buffer)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerCard

                    if store.buffer.dailyAggregates.isEmpty {
                        emptyPromptCard
                    } else {
                        let sc = scorecardData
                        Picker("Time Window", selection: $timeWindow) {
                            ForEach(ChartTimeWindow.allCases) { w in
                                Text(w.rawValue).tag(w)
                            }
                        }
                        .pickerStyle(.segmented)

                        kpiGrid(summaries: sc.summaries)

                        // Chart 1: 4-Pillar Unified Recovery Sequence
                        scorecardSection(series: sc.series, summaries: sc.summaries)
                            .expandableChart()

                        // Chart 2: Movement Quality 2x2 Mini-Grid
                        SummaryGaitMiniGridCard(
                            buffer: store.buffer,
                            timeWindow: timeWindow,
                            onOpenDetail: { selectedTab = .gait }
                        )

                        // Chart 3: 26-Week Stacked Weekly Volume
                        VStack(alignment: .leading, spacing: 6) {
                            WeeklyStackedVolumeCard(
                                buckets: RecoveryAnalytics.weeklyVolumeBuckets(in: store.buffer, maxWeeks: 26),
                                surgeryDate: store.buffer.settings.surgeryDate,
                                compact: true,
                                usesImperial: store.buffer.settings.usesImperial
                            )
                            .expandableChart()
                            Button {
                                selectedTab = .volume
                            } label: {
                                HStack {
                                    Text("Daily Distance, Steps & Exercise")
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                }
                                .font(.caption.bold())
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Color(.secondarySystemGroupedBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }

                        // Chart 4: Internal Physiology & Rhythm 2x2 Mini-Grid (graceful Watch-optional fallback)
                        let hasWatchVitals = !RecoveryAnalytics.seriesMap(for: .restingHrBpm, in: store.buffer).isEmpty
                            || !RecoveryAnalytics.seriesMap(for: .hrvSdnnMs, in: store.buffer).isEmpty
                            || !RecoveryAnalytics.seriesMap(for: .wristTempC, in: store.buffer).isEmpty
                        let hasSleep = !RecoveryAnalytics.seriesMap(for: .sleepHours, in: store.buffer).isEmpty
                        if hasWatchVitals || hasSleep {
                            SummaryPhysiologyMiniGridCard(
                                buffer: store.buffer,
                                timeWindow: timeWindow,
                                onOpenDetail: { selectedTab = .vitals }
                            )
                        } else {
                            watchOptionalCard
                        }
                    }

                    quickActionsCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Post-Surgery Recovery")
            .sheet(isPresented: $showCheckInSheet) {
                CheckInSheet { entry in
                    store.addCheckIn(entry)
                }
            }
            .sheet(isPresented: $showProfileSheet) {
                SurgeryProfileSheet(isOnboarding: !store.buffer.settings.hasConfiguredProfile)
            }
            .onAppear {
                if !store.buffer.settings.hasConfiguredProfile &&
                   store.buffer.dailyAggregates.isEmpty &&
                   !ProcessInfo.processInfo.arguments.contains("--demo") {
                    showProfileSheet = true
                }
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(weeksPostOpText)
                        .font(.title3.bold())
                    HStack(spacing: 6) {
                        Text("\(store.buffer.settings.procedureName)\(store.buffer.settings.bodySide != "N/A" ? " (\(store.buffer.settings.bodySide))" : "") · \(RecoveryAnalytics.yyyyMMdd(store.buffer.settings.surgeryDate))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Edit") {
                            showProfileSheet = true
                        }
                        .font(.caption.bold())
                    }
                }
                Spacer()
                Text(store.isSyncDue ? "Sync Due" : "Up to Date")
                    .font(.caption2.bold())
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background((store.isSyncDue ? Color.orange : Color.green).opacity(0.16))
                    .foregroundStyle(store.isSyncDue ? Color.orange : Color.green)
                    .clipShape(Capsule())
            }

            Button {
                Task {
                    await healthKit.syncIncremental(into: store)
                    let snap = RecoveryAnalytics.makeWatchSnapshot(from: store.buffer, isSyncDue: store.isSyncDue)
                    watchManager.pushSnapshot(snap)
                    await reminders.applySchedule(for: store.buffer.settings)
                }
            } label: {
                HStack {
                    if healthKit.isSyncing {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                    Text(healthKit.isSyncing ? "Pulling Apple Health..." : "Sync Apple Health Now")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .disabled(healthKit.isSyncing)

            if healthKit.isSyncing {
                ProgressView(value: healthKit.progress)
            }

            HStack {
                if let last = store.buffer.lastSyncedAt {
                    Text("Last buffered: \(last.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(healthKit.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(store.buffer.settings.cadence.shortLabel)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }

            if let warn = healthKit.lastWarning {
                Text(warn)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            if let err = healthKit.lastError {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var emptyPromptCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Local Buffer Empty", systemImage: "internaldrive")
                .font(.headline)
            Text("Tap \"Sync Apple Health Now\" to pull your recovery metrics from Apple Health, or load sample data to explore the charts first.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button {
                store.loadDemoData()
            } label: {
                Label("Load Sample Recovery Data", systemImage: "sparkles")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func kpiGrid(summaries: [PillarSummary]) -> some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(summaries) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.pillar.rawValue.uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if let pct = item.currentPct {
                        Text("\(Int(pct.rounded()))%")
                            .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                    } else {
                        Text("—")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    Text(item.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(item.pillar.accentColor)
                        .frame(height: 3.5)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.pillar.rawValue), \(item.currentPct.map { "\(Int($0.rounded())) percent" } ?? "no data"), \(item.subtitle)")
            }
        }
    }

    private var watchOptionalCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Apple Watch Optional", systemImage: "applewatch")
                .font(.subheadline.bold())
            Text("Your iPhone tracks Gait Mechanics, Walking Breakdown, Cadence, and Daytime Sitting Streaks. Pairing an Apple Watch adds Resting HR, HRV, Wrist Temp, and VO₂ Max.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func scorecardSection(series: [ScorecardSeries], summaries: [PillarSummary]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Recovery Sequence Across Four Pillars")
                    .font(.headline)
                Text("Drag across chart to inspect · Tap for full screen · Indexed to pre-op baseline (100%)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScorecardChartView(
                series: series,
                surgeryDate: store.buffer.settings.surgeryDate,
                displayStart: RecoveryAnalytics.windowStart(for: timeWindow, in: store.buffer),
                interactive: true
            )

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 6) {
                ForEach(summaries) { item in
                    HStack(spacing: 6) {
                        Circle().fill(item.pillar.accentColor).frame(width: 8, height: 8)
                        Text(item.pillar.rawValue)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                        Text(item.currentPct.map { "\(Int($0.rounded()))%" } ?? "—")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(item.pillar.accentColor)
                    }
                }
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Pain & Milestones")
                    .font(.headline)
                Spacer()
                Button {
                    showCheckInSheet = true
                } label: {
                    Label("Log", systemImage: "plus.circle.fill")
                        .font(.subheadline.bold())
                }
            }

            if store.buffer.checkIns.isEmpty {
                Text("No check-ins logged yet. Tap Log here or use your Apple Watch companion.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.buffer.checkIns.prefix(3)) { item in
                    HStack {
                        Text("Pain \(item.painScore)/10")
                            .font(.caption.bold().monospacedDigit())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(painColor(item.painScore).opacity(0.15))
                            .foregroundStyle(painColor(item.painScore))
                            .clipShape(Capsule())

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.milestone ?? item.note ?? "Check-in")
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            Text("\(item.dateString) · \(item.source)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func painColor(_ score: Int) -> Color {
        if score <= 2 { return .green }
        if score <= 5 { return .orange }
        return .red
    }
}

// MARK: - Summary Embedded 2x2 Gait Mini-Grid

struct SummaryGaitMiniGridCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow
    let onOpenDetail: () -> Void

    var body: some View {
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Movement Quality: Gait Mechanics")
                    .font(.headline)
                Spacer()
                Button("Details →", action: onOpenDetail)
                    .font(.caption.bold())
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                miniGaitTile(.asymmetryPct, color: RecoveryPillar.physiology.accentColor, start: start)
                miniGaitTile(.doubleSupportPct, color: RecoveryPillar.physiology.accentColor, start: start)
                miniGaitTile(.walkSpeedKmh, color: RecoveryPillar.volume.accentColor, start: start)
                miniGaitTile(.stepLengthCm, color: RecoveryPillar.gait.accentColor, start: start)
            }

            Button(action: onOpenDetail) {
                HStack {
                    Text("Full Gait, Stairs & Steadiness")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.caption.bold())
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func miniGaitTile(_ metric: RecoveryMetricKey, color: Color, start: Date) -> some View {
        let imp = buffer.settings.usesImperial
        let base = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let l3 = RecoveryAnalytics.gaitLatest3Day(for: metric, in: buffer)
        let yRange = RecoveryAnalytics.gaitDomain(for: metric, in: buffer, window: timeWindow)

        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(metric.shortName)
                    .font(.caption2.bold())
                    .lineLimit(1)
                Spacer()
                if let l3 {
                    Text(metric.formatDisplay(l3, imperial: imp))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(color)
                }
            }
            GaitPanelChart(
                metric: metric,
                color: color,
                yRange: yRange,
                buffer: buffer,
                displayStart: start,
                baseline: base,
                selectedDate: .constant(nil),
                interactive: false,
                showSurgeryLabel: false,
                compactAxis: true
            )
            .frame(height: 92)
        }
    }
}

// MARK: - Summary Embedded 2x2 Physiology & Rhythm Mini-Grid

struct SummaryPhysiologyMiniGridCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow
    let onOpenDetail: () -> Void

    var body: some View {
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Internal Physiology & Sleep")
                    .font(.headline)
                Spacer()
                Button("Details →", action: onOpenDetail)
                    .font(.caption.bold())
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                miniPhysTile(.restingHrBpm, color: RecoveryPillar.physiology.accentColor, window: 5, start: start)
                miniPhysTile(.hrvSdnnMs, color: RecoveryPillar.gait.accentColor, window: 5, start: start)
                miniWristTempTile(start: start)
                miniPhysTile(.sleepHours, color: RecoveryPillar.volume.accentColor, window: 5, start: start)
            }

            Button(action: onOpenDetail) {
                HStack {
                    Text("Heart Spread, VO₂ Max & Daylight")
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .font(.caption.bold())
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func miniPhysTile(_ metric: RecoveryMetricKey, color: Color, window: Int, start: Date) -> some View {
        let map = RecoveryAnalytics.seriesMap(for: metric, in: buffer)
        let base = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let rawAll = map.keys.filter { $0 >= start }.sorted().compactMap { dt in map[dt].map { DailyPoint(date: dt, value: $0) } }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(series: map, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: window)
            .filter { $0.date >= start }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(metric.shortName)
                    .font(.caption2.bold())
                    .lineLimit(1)
                Spacer()
                if let last = trendAll.last {
                    Text(metric.format(last.value))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(color)
                }
            }
            PhysiologyTrendChart(
                raw: raw,
                trend: trend,
                baseline: base,
                surgeryDate: buffer.settings.surgeryDate,
                displayStart: start,
                color: color,
                metricName: metric.shortName,
                selectedDate: .constant(nil),
                interactive: false,
                compactAxis: true
            )
            .frame(height: 92)
        }
    }

    private func miniWristTempTile(start: Date) -> some View {
        let imp = buffer.settings.usesImperial
        let res = RecoveryAnalytics.wristTempDeltaSeries(in: buffer)
        let scale = imp ? 1.8 : 1.0
        let rawAll = res.map.keys.filter { $0 >= start }.sorted().compactMap { dt in
            res.map[dt].map { DailyPoint(date: dt, value: $0 * scale) }
        }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(series: res.map, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 4)
            .filter { $0.date >= start }
            .map { DailyPoint(date: $0.date, value: $0.value * scale, phase: $0.phase) }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        return VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text("Wrist Temp")
                    .font(.caption2.bold())
                    .lineLimit(1)
                Spacer()
                if let last = trendAll.last {
                    Text(String(format: "%+.2f°", last.value))
                        .font(.caption2.bold().monospacedDigit())
                        .foregroundStyle(.pink)
                }
            }
            PhysiologyTrendChart(
                raw: raw,
                trend: trend,
                baseline: 0.0,
                surgeryDate: buffer.settings.surgeryDate,
                displayStart: start,
                color: .pink,
                metricName: imp ? "Δ°F" : "Δ°C",
                selectedDate: .constant(nil),
                interactive: false,
                compactAxis: true
            )
            .frame(height: 92)
        }
    }
}

// MARK: - Native Swift Charts Scorecard

struct ScorecardChartView: View {
    let series: [ScorecardSeries]
    let surgeryDate: Date
    let displayStart: Date
    var interactive: Bool = true

    @State private var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(series.flatMap(\.points))
    }

    private var filteredSeries: [ScorecardSeries] {
        series.map { item in
            let pts = item.points.filter { $0.date >= displayStart }
            return ScorecardSeries(
                pillar: item.pillar,
                points: RecoveryAnalytics.downsample(pts, maxCount: 260)
            )
        }
    }

    private var selectedCallout: (dateLabel: String, scores: [(pillar: RecoveryPillar, value: Double)])? {
        guard interactive, let sel = selectedDate else { return nil }
        let target = RecoveryAnalytics.startOfDay(sel)
        var scores: [(RecoveryPillar, Double)] = []
        for item in filteredSeries {
            if let closest = item.points.min(by: { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }),
               abs(RecoveryAnalytics.daysBetween(closest.date, target)) <= 2 {
                scores.append((item.pillar, closest.value))
            }
        }
        guard !scores.isEmpty else { return nil }
        return (RecoveryAnalytics.scrubLabel(target, windowStart: displayStart), scores)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let callout = selectedCallout {
                HStack(spacing: 10) {
                    Text(callout.dateLabel)
                        .font(.caption.bold())
                    ForEach(callout.scores, id: \.pillar) { item in
                        Text("\(shortPillar(item.pillar)) \(Int(item.value.rounded()))%")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(item.pillar.accentColor)
                    }
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            chartBody
                .chartFrame(height: 230)
        }
    }

    @ViewBuilder
    private var chartBody: some View {
        if interactive {
            baseChart.chartXSelection(value: $selectedDate)
        } else {
            baseChart
        }
    }

    private var baseChart: some View {
        Chart {
            RectangleMark(
                yStart: .value("Zone Low", 90),
                yEnd: .value("Zone High", 110)
            )
            .foregroundStyle(Color.green.opacity(0.08))

            RuleMark(y: .value("Baseline", 100))
                .lineStyle(StrokeStyle(lineWidth: 1.1, dash: [4, 3]))
                .foregroundStyle(.secondary)

            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                    .foregroundStyle(.primary.opacity(0.75))
                    .annotation(position: .top, alignment: .leading) {
                        Text("Surgery")
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                    }
            }

            ForEach(filteredSeries) { item in
                ForEach(item.points) { pt in
                    LineMark(
                        x: .value("Date", pt.date),
                        y: .value("Index", pt.value),
                        series: .value("Segment", "\(item.pillar.rawValue)-\(pt.phase)")
                    )
                    .foregroundStyle(item.pillar.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
                }
            }

            if interactive, let sel = selectedDate {
                RuleMark(x: .value("Selected", RecoveryAnalytics.startOfDay(sel)))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(.secondary.opacity(0.45))
            }
        }
        .chartYScale(domain: 0...130)
        .chartYAxis {
            AxisMarks(values: [0, 25, 50, 75, 100, 125]) { val in
                AxisGridLine()
                AxisValueLabel {
                    if let n = val.as(Int.self) {
                        Text("\(n)%").font(.caption2.monospacedDigit())
                    }
                }
            }
        }
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }

    private func shortPillar(_ p: RecoveryPillar) -> String {
        switch p {
        case .gait: return "Gait"
        case .volume: return "Vol"
        case .rhythm: return "Rhy"
        case .physiology: return "HR"
        }
    }
}

// MARK: - Exportable Light-Mode Scorecard View

struct ExportableScorecardView: View {
    let buffer: RecoveryBuffer

    private var scorecardData: (series: [ScorecardSeries], summaries: [PillarSummary]) {
        RecoveryAnalytics.computeScorecards(in: buffer)
    }

    private var weeksPostOpLabel: String {
        let days = max(0, RecoveryAnalytics.daysBetween(buffer.settings.surgeryDate, Date()))
        let wk = Double(days) / 7.0
        return String(format: "Week %.1f Post-Op", wk)
    }

    var body: some View {
        let span = RecoveryAnalytics.displayWindowSpanLabel(for: buffer)

        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Recovery Sequence: Four Pillars vs. Pre-Op Baseline")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                Text("\(span) · \(weeksPostOpLabel) · Indexed to pre-op baseline (100%)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
            }

            HStack(spacing: 10) {
                ForEach(scorecardData.summaries) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.pillar.rawValue)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(item.pillar.accentColor)
                        Text(item.currentPct.map { "\(Int($0.rounded()))%" } ?? "—")
                            .font(.system(size: 20, weight: .bold).monospacedDigit())
                            .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(red: 0.973, green: 0.980, blue: 0.988))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }

            ScorecardChartView(
                series: scorecardData.series,
                surgeryDate: buffer.settings.surgeryDate,
                displayStart: RecoveryAnalytics.displayWindowStart(for: buffer),
                interactive: false
            )

            HStack(spacing: 16) {
                ForEach(scorecardData.summaries) { item in
                    HStack(spacing: 5) {
                        Circle().fill(item.pillar.accentColor).frame(width: 7, height: 7)
                        Text(item.pillar.rawValue)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
                    }
                }
                Spacer()
                Text("On-device Apple Health buffer")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
            }
        }
        .padding(22)
        .background(Color.white)
    }
}

// MARK: - Pain & Milestone Sheet

struct CheckInSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (CheckInEntry) -> Void

    @State private var painScore: Double = 2
    @State private var selectedMilestone: String = ""
    @State private var note: String = ""

    private let presets = ["PT Session", "Long Walk", "Stairs", "Cane Free", "Soreness", "Great Day"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Pain Level (0 = None, 10 = Severe)") {
                    HStack {
                        Slider(value: $painScore, in: 0...10, step: 1)
                        Text("\(Int(painScore))/10")
                            .font(.headline.monospacedDigit())
                            .frame(width: 48, alignment: .trailing)
                    }
                }

                Section("Milestone Tag") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(presets, id: \.self) { tag in
                                Button(tag) {
                                    selectedMilestone = (selectedMilestone == tag) ? "" : tag
                                }
                                .buttonStyle(.bordered)
                                .tint(selectedMilestone == tag ? RecoveryPillar.gait.accentColor : .secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    TextField("Custom milestone (optional)", text: $selectedMilestone)
                }

                Section("Notes") {
                    TextField("How did today's walk or PT feel?", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Log Check-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let entry = CheckInEntry(
                            painScore: Int(painScore),
                            milestone: selectedMilestone,
                            note: note,
                            source: "iPhone"
                        )
                        onSave(entry)
                        dismiss()
                    }
                }
            }
        }
    }
}
