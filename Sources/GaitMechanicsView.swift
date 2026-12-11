import Charts
import SwiftUI

struct GaitMechanicsView: View {
    @EnvironmentObject private var store: LocalBufferStore
    @Binding var timeWindow: ChartTimeWindow

    @State private var exportedPNGURL: URL?
    @State private var showExportSheet = false

    private var compositeGaitPct: Int? {
        let (_, summaries) = RecoveryAnalytics.computeScorecards(in: store.buffer)
        guard let g = summaries.first(where: { $0.pillar == .gait })?.currentPct else { return nil }
        return Int(g.rounded())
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

                    headlineCard

                    if store.buffer.dailyAggregates.isEmpty {
                        Text("Sync Apple Health on Summary (or load sample data) to render Gait Mechanics.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding()
                    } else {
                        GaitPanelCard(
                            metric: .asymmetryPct,
                            color: RecoveryPillar.physiology.accentColor,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()
                        GaitPanelCard(
                            metric: .doubleSupportPct,
                            color: RecoveryPillar.physiology.accentColor,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()
                        GaitPanelCard(
                            metric: .walkSpeedKmh,
                            color: RecoveryPillar.volume.accentColor,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()
                        GaitPanelCard(
                            metric: .stepLengthCm,
                            color: RecoveryPillar.gait.accentColor,
                            buffer: store.buffer,
                            timeWindow: timeWindow
                        )
                        .expandableChart()

                        WalkCadenceAndFatigueCard(buffer: store.buffer, timeWindow: timeWindow)
                            .expandableChart()

                        StairSpeedsCard(buffer: store.buffer, timeWindow: timeWindow)
                            .expandableChart()

                        WalkingSteadinessChartCard(buffer: store.buffer, timeWindow: timeWindow)
                            .expandableChart()
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Movement Quality")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.buffer.dailyAggregates.isEmpty {
                        Button {
                            exportCardPNGAndPresent()
                        } label: {
                            Label("Export PNG", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
            .sheet(isPresented: $showExportSheet) {
                if let url = exportedPNGURL {
                    PNGExportPreviewSheet(imageURL: url, title: "Movement Quality: Gait Mechanics")
                }
            }
        }
    }

    private var headlineCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let pct = compositeGaitPct {
                Text("Gait Mechanics ~\(pct)% Restored")
                    .font(.title3.bold())
            } else {
                Text("Movement Quality: Gait Mechanics")
                    .font(.title3.bold())
            }
            Text("Drag any chart to inspect · Tap a card for full screen · Daily means (dots) & 3-day trend (line) vs. pre-op (dashed)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func exportCardPNGAndPresent() {
        let card = ExportableGaitCardView(buffer: store.buffer)
        if let url = store.renderPNG(
            view: card,
            filename: "movement_quality_gait_\(RecoveryAnalytics.yyyyMMdd(Date())).png",
            size: CGSize(width: 700, height: 470)
        ) {
            exportedPNGURL = url
            showExportSheet = true
        }
    }
}

// MARK: - Modal Preview & Share Sheet for Exported PNG

struct PNGExportPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let imageURL: URL
    let title: String

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let uiImage = UIImage(contentsOfFile: imageURL.path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                } else {
                    ContentUnavailableView("Preview Unavailable", systemImage: "photo")
                }

                ShareLink(item: imageURL) {
                    Label("Share / Save 3× Retina PNG", systemImage: "square.and.arrow.up")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Individual Gait Panel (Swift Charts with Touch Scrubbing)

struct GaitPanelCard: View {
    let metric: RecoveryMetricKey
    let color: Color
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    private var rawMap: [Date: Double] {
        RecoveryAnalytics.seriesMap(for: metric, in: buffer)
    }

    private var trendMap: [Date: Double] {
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let tr = RecoveryAnalytics.splitRollingMean(
            series: rawMap,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 3
        )
        return Dictionary(uniqueKeysWithValues: tr.map { ($0.date, $0.value) })
    }

    private var scrubbedInfo: (dateStr: String, daily: Double?, trend: Double?)? {
        guard let sel = selectedDate else { return nil }
        let day = RecoveryAnalytics.startOfDay(sel)
        let windowStart = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let dVal = rawMap[day]
        let tVal = trendMap[day]
        if dVal == nil && tVal == nil {
            let nearest = rawMap.keys.min(by: { abs($0.timeIntervalSince(day)) < abs($1.timeIntervalSince(day)) })
            if let n = nearest, abs(RecoveryAnalytics.daysBetween(n, day)) <= 2 {
                return (RecoveryAnalytics.scrubLabel(n, windowStart: windowStart), rawMap[n], trendMap[n])
            }
            return nil
        }
        return (RecoveryAnalytics.scrubLabel(day, windowStart: windowStart), dVal, tVal)
    }

    var body: some View {
        let imp = buffer.settings.usesImperial
        let unit = metric.displayUnit(imperial: imp)
        let displayStart = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let baseline = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let latest3d = RecoveryAnalytics.gaitLatest3Day(for: metric, in: buffer)
        let yRange = RecoveryAnalytics.gaitDomain(for: metric, in: buffer, window: timeWindow)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(metric.displayName) (\(unit))")
                    .font(.subheadline.bold())
                Spacer()
                if let b = baseline {
                    Text("Pre-op: \(metric.formatDisplay(b, imperial: imp)) \(unit)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if let info = scrubbedInfo {
                HStack(spacing: 10) {
                    Text(info.dateStr)
                        .font(.caption.bold())
                    if let d = info.daily {
                        Text("Day: \(metric.formatDisplay(d, imperial: imp)) \(unit)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    if let t = info.trend {
                        Text("3d: \(metric.formatDisplay(t, imperial: imp)) \(unit)")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundStyle(color)
                    }
                    Spacer()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            GaitPanelChart(
                metric: metric,
                color: color,
                yRange: yRange,
                buffer: buffer,
                displayStart: displayStart,
                baseline: baseline,
                selectedDate: $selectedDate,
                interactive: true,
                showSurgeryLabel: true
            )
            .padding(.top, 14)
            .chartFrame(height: 168)

            if let l3 = latest3d {
                HStack {
                    Text("Latest 3-day trend:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(metric.formatDisplay(l3, imperial: imp)) \(unit)")
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(color)
                    Spacer()
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct GaitPanelChart: View {
    let metric: RecoveryMetricKey
    let color: Color
    let yRange: ClosedRange<Double>
    let buffer: RecoveryBuffer
    let displayStart: Date
    let baseline: Double?
    @Binding var selectedDate: Date?
    var interactive: Bool = false
    var showSurgeryLabel: Bool = false
    var compactAxis: Bool = false

    private var usesImperial: Bool {
        buffer.settings.usesImperial
    }

    private var axisEnd: Date {
        RecoveryAnalytics.lastDate(rawPoints, trendPoints) ?? RecoveryAnalytics.windowEnd(in: buffer)
    }

    private var convertedYRange: ClosedRange<Double> {
        let lo = metric.displayValue(yRange.lowerBound, imperial: usesImperial)
        let hi = metric.displayValue(yRange.upperBound, imperial: usesImperial)
        return min(lo, hi)...max(lo, hi)
    }

    private var rawPoints: [DailyPoint] {
        let map = RecoveryAnalytics.seriesMap(for: metric, in: buffer)
        let imp = usesImperial
        let pts = map.keys
            .filter { $0 >= displayStart }
            .sorted()
            .compactMap { dt in
                map[dt].map { DailyPoint(date: dt, value: clampToRange(metric.displayValue($0, imperial: imp))) }
            }
        return RecoveryAnalytics.downsample(pts, maxCount: 180)
    }

    private var trendPoints: [DailyPoint] {
        let map = RecoveryAnalytics.seriesMap(for: metric, in: buffer)
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let imp = usesImperial
        let pts = RecoveryAnalytics.splitRollingMean(
            series: map,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 3
        )
        .filter { $0.date >= displayStart }
        .map { DailyPoint(date: $0.date, value: clampToRange(metric.displayValue($0.value, imperial: imp)), phase: $0.phase) }
        return RecoveryAnalytics.downsample(pts, maxCount: 260)
    }

    private func clampToRange(_ v: Double) -> Double {
        let r = convertedYRange
        return max(r.lowerBound, min(r.upperBound, v))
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
            if let base = baseline {
                RuleMark(y: .value("Pre-op", clampToRange(metric.displayValue(base, imperial: usesImperial))))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(.secondary.opacity(0.8))
            }

            if showSurgeryLabel && buffer.settings.surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", buffer.settings.surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
                    .annotation(
                        position: .top,
                        alignment: metric == .asymmetryPct ? .trailing : .leading
                    ) {
                        Text("Surgery")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
            } else if buffer.settings.surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", buffer.settings.surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(rawPoints) { pt in
                PointMark(
                    x: .value("Date", pt.date),
                    y: .value(metric.shortName, pt.value)
                )
                .symbolSize(compactAxis ? 8 : 16)
                .foregroundStyle(color.opacity(0.35))
            }

            ForEach(trendPoints) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value(metric.shortName, pt.value),
                    series: .value("Phase", pt.phase)
                )
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: compactAxis ? 1.8 : 2.2, lineCap: .round, lineJoin: .round))
            }

            if let last = trendPoints.last {
                PointMark(
                    x: .value("Date", last.date),
                    y: .value(metric.shortName, last.value)
                )
                .symbolSize(compactAxis ? 20 : 34)
                .foregroundStyle(color)
            }

            if interactive, let sel = selectedDate {
                RuleMark(x: .value("Selected", RecoveryAnalytics.startOfDay(sel)))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(.secondary.opacity(0.45))
            }
        }
        .chartYScale(domain: convertedYRange)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd, desiredCount: compactAxis ? 3 : 5)
        }
    }
}

// MARK: - Chart 4b (2.2): Within-Walk Fatigue & Steady Cadence

struct WalkCadenceAndFatigueCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let retMap = RecoveryAnalytics.seriesMap(for: .walkPaceRetentionPct, in: buffer)
        let cadMap = RecoveryAnalytics.seriesMap(for: .steadyCadenceSpm, in: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let dates = RecoveryAnalytics.dateRange(for: buffer)

        let rawAll = retMap.keys.filter { $0 >= start }.sorted().compactMap { dt in
            retMap[dt].map { DailyPoint(date: dt, value: $0) }
        }
        let trendAll = RecoveryAnalytics.splitRollingMean(
            series: retMap,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 4
        ).filter { $0.date >= start }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        let latestCad = RecoveryAnalytics.recentAverage(series: cadMap, days: 7)
        let latestRet = trendAll.last?.value ?? rawAll.last?.value
        let retBase = RecoveryAnalytics.preOpBaseline(for: .walkPaceRetentionPct, in: buffer)

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Within-Walk Endurance & Cadence")
                        .font(.subheadline.bold())
                    Text("Late-walk vs. early-walk pace retention on ≥8 min walks")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    if let latestRet {
                        Text("\(Int(latestRet.rounded()))% retained")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(latestRet >= 94 ? RecoveryPillar.gait.accentColor : .orange)
                    }
                    if let latestCad {
                        Text("\(Int(latestCad.rounded())) spm")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if rawAll.isEmpty {
                Text("Populates from 7-day CoreMotion on physical iPhone when ≥8 min continuous walks are recorded.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    let r = retMap[day]
                    let c = cadMap[day]
                    if r != nil || c != nil {
                        HStack(spacing: 10) {
                            Text(RecoveryAnalytics.scrubLabel(day, windowStart: start)).font(.caption.bold())
                            if let r { Text("Retention \(Int(r.rounded()))%").font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.gait.accentColor) }
                            if let c { Text("Steady \(Int(c.rounded())) spm").font(.caption2.monospacedDigit()).foregroundStyle(.secondary) }
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                WalkPaceRetentionChart(
                    raw: raw,
                    trend: trend,
                    baseline: retBase,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 155)

                Text("Green band = steady pace (95–105%) · <90% reflects a slower pace late in the walk")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct WalkPaceRetentionChart: View {
    let raw: [DailyPoint]
    let trend: [DailyPoint]
    let baseline: Double?
    let surgeryDate: Date
    let displayStart: Date
    @Binding var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(raw, trend)
    }

    var body: some View {
        Chart {
            RectangleMark(yStart: .value("Steady Low", 95), yEnd: .value("Steady High", 105))
                .foregroundStyle(Color.green.opacity(0.08))

            RuleMark(y: .value("No Fatigue", 100))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .foregroundStyle(.secondary.opacity(0.75))

            if let baseline, abs(baseline - 100.0) > 1.0 {
                RuleMark(y: .value("Pre-op", baseline))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [2, 3]))
                    .foregroundStyle(RecoveryPillar.gait.accentColor.opacity(0.5))
            }

            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(raw) { pt in
                PointMark(x: .value("Date", pt.date), y: .value("%", pt.value))
                    .symbolSize(16)
                    .foregroundStyle(RecoveryPillar.gait.accentColor.opacity(0.35))
            }

            ForEach(trend) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value("%", pt.value),
                    series: .value("Phase", pt.phase)
                )
                .foregroundStyle(RecoveryPillar.gait.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
        .chartYScale(domain: 70...112)
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - Chart 5: Stair Ascent & Descent Speeds

struct StairSeriesPoint: Identifiable {
    let date: Date
    let value: Double
    let seriesKey: String
    var id: String { "\(date.timeIntervalSince1970)-\(seriesKey)" }
}

struct StairSpeedsCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    private var upMap: [Date: Double] { RecoveryAnalytics.seriesMap(for: .stairAscentMs, in: buffer) }
    private var downMap: [Date: Double] { RecoveryAnalytics.seriesMap(for: .stairDescentMs, in: buffer) }
    private var windowStart: Date { RecoveryAnalytics.windowStart(for: timeWindow, in: buffer) }

    var body: some View {
        let imp = buffer.settings.usesImperial
        let speedScale = imp ? 3.28084 : 1.0
        let speedUnit = RecoveryMetricKey.stairAscentMs.displayUnit(imperial: imp)
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let upTrend = RecoveryAnalytics.splitRollingMean(series: upMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= windowStart }
            .map { DailyPoint(date: $0.date, value: $0.value * speedScale, phase: $0.phase) }
        let downTrend = RecoveryAnalytics.splitRollingMean(series: downMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= windowStart }
            .map { DailyPoint(date: $0.date, value: $0.value * speedScale, phase: $0.phase) }
        let upBase = RecoveryAnalytics.preOpBaseline(for: .stairAscentMs, in: buffer).map { $0 * speedScale }
        let downBase = RecoveryAnalytics.preOpBaseline(for: .stairDescentMs, in: buffer).map { $0 * speedScale }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Stair Ascent & Descent Speed (\(speedUnit))")
                    .font(.subheadline.bold())
                Spacer()
                if let upLast = upTrend.last, let downLast = downTrend.last {
                    Text(String(format: "↑%.2f · ↓%.2f", upLast.value, downLast.value))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.gait.accentColor)
                }
            }

            if upTrend.isEmpty && downTrend.isEmpty {
                Text("No stair speed records buffered in this window yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    let u = upMap[day].map { $0 * speedScale }
                    let d = downMap[day].map { $0 * speedScale }
                    if u != nil || d != nil {
                        HStack(spacing: 10) {
                            Text(RecoveryAnalytics.scrubLabel(day, windowStart: windowStart)).font(.caption.bold())
                            if let u { Text(String(format: "Up %.2f %@", u, speedUnit)).font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.volume.accentColor) }
                            if let d { Text(String(format: "Down %.2f %@", d, speedUnit)).font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.gait.accentColor) }
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                StairSpeedsChart(
                    upTrend: upTrend,
                    downTrend: downTrend,
                    upBase: upBase,
                    downBase: downBase,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: windowStart,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 165)

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.volume.accentColor).frame(width: 7, height: 7)
                        Text(upBase.map { String(format: "Ascent (pre %.2f)", $0) } ?? "Ascent").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.gait.accentColor).frame(width: 7, height: 7)
                        Text(downBase.map { String(format: "Descent (pre %.2f)", $0) } ?? "Descent").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct StairSpeedsChart: View {
    let upTrend: [DailyPoint]
    let downTrend: [DailyPoint]
    let upBase: Double?
    let downBase: Double?
    let surgeryDate: Date
    let displayStart: Date
    @Binding var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(upTrend, downTrend)
    }

    private var points: [StairSeriesPoint] {
        upTrend.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "Up-\($0.phase)") } +
        downTrend.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "Down-\($0.phase)") }
    }

    var body: some View {
        Chart {
            if let upBase {
                RuleMark(y: .value("Up Pre", upBase))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                    .foregroundStyle(RecoveryPillar.volume.accentColor.opacity(0.45))
            }
            if let downBase {
                RuleMark(y: .value("Down Pre", downBase))
                    .lineStyle(StrokeStyle(lineWidth: 0.9, dash: [4, 3]))
                    .foregroundStyle(RecoveryPillar.gait.accentColor.opacity(0.45))
            }
            if surgeryDate >= displayStart {
                RuleMark(x: .value("Surgery", surgeryDate))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                    .foregroundStyle(.primary.opacity(0.75))
            }

            ForEach(points) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value("m/s", pt.value),
                    series: .value("Series", pt.seriesKey)
                )
                .foregroundStyle(pt.seriesKey.hasPrefix("Up") ? RecoveryPillar.volume.accentColor : RecoveryPillar.gait.accentColor)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXSelection(value: $selectedDate)
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd)
        }
    }
}

// MARK: - Chart 6: Weekly Walking Steadiness Chart (+ Six-Minute Walk)

struct WalkingSteadinessChartCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    private var steadinessPoints: [DailyPoint] {
        let map = RecoveryAnalytics.seriesMap(for: .steadinessPct, in: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        return map.keys.filter { $0 >= start }.sorted().compactMap { dt in
            map[dt].map { DailyPoint(date: dt, value: $0) }
        }
    }

    private var latestSixMin: Double? {
        let map = RecoveryAnalytics.seriesMap(for: .sixMinWalkM, in: buffer)
        guard let last = map.keys.max() else { return nil }
        return map[last]
    }

    var body: some View {
        let base = RecoveryAnalytics.preOpBaseline(for: .steadinessPct, in: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Apple Walking Steadiness (%)")
                    .font(.subheadline.bold())
                Spacer()
                if let last = steadinessPoints.last {
                    Text(String(format: "%.1f%%", last.value))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.gait.accentColor)
                }
            }

            if steadinessPoints.isEmpty {
                Text("No weekly Walking Steadiness samples found in this window yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Chart {
                    RectangleMark(yStart: .value("OK Low", 75), yEnd: .value("OK High", 100))
                        .foregroundStyle(Color.green.opacity(0.08))

                    if let base {
                        RuleMark(y: .value("Pre-op", base))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .foregroundStyle(.secondary.opacity(0.8))
                    }
                    if buffer.settings.surgeryDate >= start {
                        RuleMark(x: .value("Surgery", buffer.settings.surgeryDate))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                            .foregroundStyle(.primary.opacity(0.75))
                    }

                    ForEach(steadinessPoints) { pt in
                        LineMark(x: .value("Date", pt.date), y: .value("%", pt.value))
                            .foregroundStyle(RecoveryPillar.gait.accentColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.3, lineCap: .round))
                        PointMark(x: .value("Date", pt.date), y: .value("%", pt.value))
                            .foregroundStyle(RecoveryPillar.gait.accentColor)
                            .symbolSize(40)
                    }
                }
                .chartYScale(domain: 40...102)
                .chartXAxis {
                    recoveryDateAxis(start: start, end: RecoveryAnalytics.windowEnd(in: buffer))
                }
                .chartFrame(height: 155)

                HStack {
                    Text("Green band = OK steadiness (≥75%)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let six = latestSixMin {
                        let imp = buffer.settings.usesImperial
                        let sixVal = RecoveryMetricKey.sixMinWalkM.displayValue(six, imperial: imp)
                        let sixUnit = RecoveryMetricKey.sixMinWalkM.displayUnit(imperial: imp)
                        Text(String(format: "6-Min Walk: %.0f %@", sixVal, sixUnit))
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

// MARK: - Publication-Grade Exportable 2x2 PNG Card

struct ExportableGaitCardView: View {
    let buffer: RecoveryBuffer

    private var compositePct: Int? {
        let (_, summaries) = RecoveryAnalytics.computeScorecards(in: buffer)
        guard let g = summaries.first(where: { $0.pillar == .gait })?.currentPct else { return nil }
        return Int(g.rounded())
    }

    private var weeksPostOpLabel: String {
        let days = max(0, RecoveryAnalytics.daysBetween(buffer.settings.surgeryDate, Date()))
        let wk = Double(days) / 7.0
        return String(format: "Week %.1f Post-Op", wk)
    }

    private var steadinessFooter: String {
        let items = buffer.dailyAggregates
            .filter { $0.metric == .steadinessPct }
            .sorted { $0.date < $1.date }
        guard !items.isEmpty else {
            return "Source: On-device Apple Health buffer · Daily means (dots) & 3-day trend (line)."
        }
        let trail = items.suffix(3).map { "\(String(format: "%.1f", $0.value))% (\($0.date.dropFirst(5)))" }.joined(separator: " → ")
        return "Apple Walking Steadiness (weekly): \(trail)"
    }

    var body: some View {
        let displayStart = RecoveryAnalytics.displayWindowStart(for: buffer)
        let span = RecoveryAnalytics.displayWindowSpanLabel(for: buffer)

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(compositePct.map { "Movement Quality: Gait Mechanics ~\($0)% Restored" } ?? "Movement Quality: Gait Mechanics")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                Text("\(span) · \(weeksPostOpLabel) · Daily means (dots) & 3-day trend (line) vs. pre-op (dashed)")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
            }

            Grid(horizontalSpacing: 22, verticalSpacing: 14) {
                GridRow {
                    miniPanel(.asymmetryPct, color: RecoveryPillar.physiology.accentColor, displayStart: displayStart, topRow: true)
                    miniPanel(.doubleSupportPct, color: RecoveryPillar.physiology.accentColor, displayStart: displayStart, topRow: true)
                }
                GridRow {
                    miniPanel(.walkSpeedKmh, color: RecoveryPillar.volume.accentColor, displayStart: displayStart, topRow: false)
                    miniPanel(.stepLengthCm, color: RecoveryPillar.gait.accentColor, displayStart: displayStart, topRow: false)
                }
            }

            Text(steadinessFooter)
                .font(.system(size: 10.5))
                .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
        }
        .padding(22)
        .background(Color.white)
    }

    private func miniPanel(_ metric: RecoveryMetricKey, color: Color, displayStart: Date, topRow: Bool) -> some View {
        let imp = buffer.settings.usesImperial
        let unit = metric.displayUnit(imperial: imp)
        let base = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let l3 = RecoveryAnalytics.gaitLatest3Day(for: metric, in: buffer)
        let yRange = RecoveryAnalytics.gaitDomain(for: metric, in: buffer)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(metric.displayName) (\(unit))")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                    .lineLimit(1)
                Spacer()
                if let base {
                    Text("Pre \(metric.formatDisplay(base, imperial: imp))")
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
                }
                if let l3 {
                    Text("Now \(metric.formatDisplay(l3, imperial: imp))")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(color)
                }
            }
            GaitPanelChart(
                metric: metric,
                color: color,
                yRange: yRange,
                buffer: buffer,
                displayStart: displayStart,
                baseline: base,
                selectedDate: .constant(nil),
                interactive: false,
                showSurgeryLabel: topRow,
                compactAxis: true
            )
            .padding(.top, topRow ? 14 : 0)
            .frame(height: topRow ? 136 : 122)
        }
    }
}
