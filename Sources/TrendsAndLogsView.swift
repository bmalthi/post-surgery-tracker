import Charts
import SwiftUI

struct TrendsAndLogsView: View {
    @EnvironmentObject private var store: LocalBufferStore
    @Binding var timeWindow: ChartTimeWindow

    @State private var showCheckInSheet = false
    @State private var exportedPNGURL: URL?
    @State private var showExportSheet = false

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
                        emptyState("Sync Apple Health on Summary (or load sample data) to render Vitals & Rhythm charts.")
                    } else {
                        let hasWalkHr = !RecoveryAnalytics.seriesMap(for: .walkingHrBpm, in: store.buffer).isEmpty
                        let hasRestHr = !RecoveryAnalytics.seriesMap(for: .restingHrBpm, in: store.buffer).isEmpty
                        let hasHrv = !RecoveryAnalytics.seriesMap(for: .hrvSdnnMs, in: store.buffer).isEmpty
                        let hasTemp = !RecoveryAnalytics.seriesMap(for: .wristTempC, in: store.buffer).isEmpty
                        let hasVo2 = !RecoveryAnalytics.seriesMap(for: .vo2Max, in: store.buffer).isEmpty
                        let hasSleep = !RecoveryAnalytics.seriesMap(for: .sleepHours, in: store.buffer).isEmpty
                        let hasDaylight = !RecoveryAnalytics.seriesMap(for: .daylightMin, in: store.buffer).isEmpty

                        if hasWalkHr || hasRestHr {
                            HeartRateSpreadCard(buffer: store.buffer, timeWindow: timeWindow)
                                .expandableChart()
                        }
                        if hasRestHr {
                            PhysiologyPanelCard(
                                metric: .restingHrBpm,
                                color: RecoveryPillar.physiology.accentColor,
                                window: 5,
                                buffer: store.buffer,
                                timeWindow: timeWindow
                            )
                            .expandableChart()
                        }
                        if hasHrv {
                            PhysiologyPanelCard(
                                metric: .hrvSdnnMs,
                                color: RecoveryPillar.gait.accentColor,
                                window: 5,
                                buffer: store.buffer,
                                timeWindow: timeWindow
                            )
                            .expandableChart()
                        }
                        if hasTemp {
                            WristTempDeltaCard(buffer: store.buffer, timeWindow: timeWindow)
                                .expandableChart()
                        }
                        if hasVo2 {
                            PhysiologyPanelCard(
                                metric: .vo2Max,
                                color: RecoveryPillar.volume.accentColor,
                                window: 3,
                                buffer: store.buffer,
                                timeWindow: timeWindow
                            )
                            .expandableChart()
                        }
                        if hasSleep {
                            PhysiologyPanelCard(
                                metric: .sleepHours,
                                color: RecoveryPillar.volume.accentColor,
                                window: 5,
                                buffer: store.buffer,
                                timeWindow: timeWindow
                            )
                            .expandableChart()
                        }
                        if hasDaylight {
                            DailyBarTrendCard(
                                metric: .daylightMin,
                                color: RecoveryPillar.rhythm.accentColor,
                                buffer: store.buffer,
                                timeWindow: timeWindow
                            )
                            .expandableChart()
                        }

                        let missingWatchMetrics: [String] = [
                            hasRestHr ? nil : "Resting HR",
                            hasWalkHr ? nil : "Walking HR",
                            hasHrv ? nil : "HRV SDNN",
                            hasTemp ? nil : "Wrist Temp",
                            hasVo2 ? nil : "VO₂ Max",
                            hasSleep ? nil : "Sleep",
                            hasDaylight ? nil : "Daylight",
                        ].compactMap { $0 }

                        if !missingWatchMetrics.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("Unavailable / Apple Watch Metrics", systemImage: "applewatch")
                                    .font(.caption.bold())
                                Text("No samples buffered yet for: \(missingWatchMetrics.joined(separator: ", ")). Most of these require wearing an Apple Watch.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }

                    painAndCheckInsSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Vitals & Rhythm")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !store.buffer.dailyAggregates.isEmpty {
                        Button {
                            exportPhysiologyPNG()
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                    Button {
                        showCheckInSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showCheckInSheet) {
                CheckInSheet { entry in
                    store.addCheckIn(entry)
                }
            }
            .sheet(isPresented: $showExportSheet) {
                if let url = exportedPNGURL {
                    PNGExportPreviewSheet(imageURL: url, title: "Internal Physiology & Rhythm")
                }
            }
        }
    }

    private var painAndCheckInsSection: some View {
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: bufferForPain)
        let sortedEntries = store.buffer.checkIns
            .filter { $0.timestamp >= start }
            .sorted { $0.timestamp < $1.timestamp }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Pain (0–10) & Milestones")
                    .font(.headline)
                Spacer()
                Button {
                    showCheckInSheet = true
                } label: {
                    Label("Add", systemImage: "plus.circle.fill")
                        .font(.subheadline.bold())
                }
            }

            if !sortedEntries.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                Text("Pain Trend (0–10)")
                    .font(.subheadline.bold())
                Chart {
                    if store.buffer.settings.surgeryDate >= start {
                        RuleMark(x: .value("Surgery", store.buffer.settings.surgeryDate))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
                            .foregroundStyle(.primary.opacity(0.75))
                    }

                    ForEach(sortedEntries) { item in
                        LineMark(
                            x: .value("Date", item.timestamp),
                            y: .value("Pain", item.painScore)
                        )
                        .foregroundStyle(Color.pink)
                        .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))

                        PointMark(
                            x: .value("Date", item.timestamp),
                            y: .value("Pain", item.painScore)
                        )
                        .foregroundStyle(Color.pink)
                        .symbolSize(36)
                    }
                }
                .chartYScale(domain: 0...10)
                .chartXAxis {
                    recoveryDateAxis(start: start, end: sortedEntries.last?.timestamp, desiredCount: 4)
                }
                .chartFrame(height: 135)
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .expandableChart()
            }

            if store.buffer.checkIns.isEmpty {
                emptyState("Tap + to log pain (0–10) or recovery milestones on iPhone or Apple Watch.")
            } else {
                ForEach(store.buffer.checkIns) { entry in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(entry.painScore)")
                            .font(.headline.bold().monospacedDigit())
                            .frame(width: 34, height: 34)
                            .background(painBadgeColor(entry.painScore).opacity(0.16))
                            .foregroundStyle(painBadgeColor(entry.painScore))
                            .clipShape(Circle())

                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.milestone ?? "Pain Check-In")
                                .font(.subheadline.bold())
                            if let note = entry.note {
                                Text(note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text("\(entry.dateString) · \(entry.source)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button(role: .destructive) {
                            store.deleteCheckIn(id: entry.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    private var bufferForPain: RecoveryBuffer { store.buffer }

    private func exportPhysiologyPNG() {
        let card = ExportablePhysiologyCardView(buffer: store.buffer)
        if let url = store.renderPNG(
            view: card,
            filename: "internal_physiology_\(RecoveryAnalytics.yyyyMMdd(Date())).png",
            size: CGSize(width: 700, height: 470)
        ) {
            exportedPNGURL = url
            showExportSheet = true
        }
    }

    private func emptyState(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func painBadgeColor(_ score: Int) -> Color {
        if score <= 2 { return .green }
        if score <= 5 { return .orange }
        return .red
    }
}

// MARK: - Chart 1: Heart Rate Exertion Spread (Walking HR vs Resting HR)

struct HeartRateSpreadCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let walkMap = RecoveryAnalytics.seriesMap(for: .walkingHrBpm, in: buffer)
        let restMap = RecoveryAnalytics.seriesMap(for: .restingHrBpm, in: buffer)
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)

        let walkTrend = RecoveryAnalytics.splitRollingMean(series: walkMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= start }
        let restTrend = RecoveryAnalytics.splitRollingMean(series: restMap, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 5)
            .filter { $0.date >= start }

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Heart Rate Exertion Spread (bpm)")
                    .font(.subheadline.bold())
                Spacer()
                if let w = walkTrend.last?.value, let r = restTrend.last?.value {
                    Text(String(format: "Walk %.0f · Rest %.0f", w, r))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(RecoveryPillar.physiology.accentColor)
                }
            }

            if walkTrend.isEmpty && restTrend.isEmpty {
                Text("No heart rate records buffered in this window yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    let w = walkMap[day]
                    let r = restMap[day]
                    if w != nil || r != nil {
                        HStack(spacing: 10) {
                            Text(RecoveryAnalytics.scrubLabel(day, windowStart: start)).font(.caption.bold())
                            if let w { Text(String(format: "Walk %.0f bpm", w)).font(.caption2.bold().monospacedDigit()).foregroundStyle(.pink) }
                            if let r { Text(String(format: "Rest %.0f bpm", r)).font(.caption2.bold().monospacedDigit()).foregroundStyle(RecoveryPillar.physiology.accentColor) }
                            Spacer()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(.tertiarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }

                HeartRateSpreadChart(
                    walkTrend: walkTrend,
                    restTrend: restTrend,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: start,
                    selectedDate: $selectedDate
                )
                .chartFrame(height: 165)

                HStack(spacing: 14) {
                    HStack(spacing: 5) {
                        Circle().fill(Color.pink).frame(width: 7, height: 7)
                        Text("Walking HR (5d mean)").font(.caption2).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 5) {
                        Circle().fill(RecoveryPillar.physiology.accentColor).frame(width: 7, height: 7)
                        Text("Resting HR (5d mean)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct HeartRateSpreadChart: View {
    let walkTrend: [DailyPoint]
    let restTrend: [DailyPoint]
    let surgeryDate: Date
    let displayStart: Date
    @Binding var selectedDate: Date?

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(walkTrend, restTrend)
    }

    private var points: [StairSeriesPoint] {
        walkTrend.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "Walk-\($0.phase)") } +
        restTrend.map { StairSeriesPoint(date: $0.date, value: $0.value, seriesKey: "Rest-\($0.phase)") }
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
                    y: .value("bpm", pt.value),
                    series: .value("Series", pt.seriesKey)
                )
                .foregroundStyle(pt.seriesKey.hasPrefix("Walk") ? Color.pink : RecoveryPillar.physiology.accentColor)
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

// MARK: - Chart 4: Sleeping Wrist Temperature (Delta vs Pre-Op)

struct WristTempDeltaCard: View {
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 1.8 : 1.0
        let deltaUnit = imp ? "Δ°F" : "Δ°C"
        let absUnit = imp ? "°F" : "°C"
        let res = RecoveryAnalytics.wristTempDeltaSeries(in: buffer)
        let start = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let rawAll = res.map.keys.filter { $0 >= start }.sorted().compactMap { dt in
            res.map[dt].map { DailyPoint(date: dt, value: $0 * dScale) }
        }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(
            series: res.map,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: 4
        )
        .filter { $0.date >= start }
        .map { DailyPoint(date: $0.date, value: $0.value * dScale, phase: $0.phase) }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Sleeping Wrist Temp (\(deltaUnit) vs. Pre-Op)")
                    .font(.subheadline.bold())
                Spacer()
                if let baseAbs = res.baselineAbsC {
                    let convertedAbs = imp ? (baseAbs * 1.8 + 32.0) : baseAbs
                    Text(String(format: "Pre: %.2f%@", convertedAbs, absUnit))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if rawAll.isEmpty {
                Text("No sleeping wrist temperature records buffered yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    if let d = res.map[day] {
                        Text(String(format: "%@ · %+.2f%@", RecoveryAnalytics.scrubLabel(day, windowStart: start), d * dScale, absUnit))
                            .font(.caption.bold().monospacedDigit())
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
                    metricName: deltaUnit,
                    selectedDate: $selectedDate,
                    interactive: true
                )
                .chartFrame(height: 150)

                if let last = trendAll.last {
                    Text(String(format: "Latest 4-day delta: %+.2f%@", last.value, absUnit))
                        .font(.caption.bold().monospacedDigit())
                        .foregroundStyle(.pink)
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Reusable Physiology Panel + Trend Chart

struct PhysiologyPanelCard: View {
    let metric: RecoveryMetricKey
    let color: Color
    let window: Int
    let buffer: RecoveryBuffer
    let timeWindow: ChartTimeWindow

    @State private var selectedDate: Date?

    var body: some View {
        let map = RecoveryAnalytics.seriesMap(for: metric, in: buffer)
        let baseline = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let displayStart = RecoveryAnalytics.windowStart(for: timeWindow, in: buffer)
        let rawAll = map.keys.filter { $0 >= displayStart }.sorted().compactMap { dt in
            map[dt].map { DailyPoint(date: dt, value: $0) }
        }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(
            series: map,
            dates: dates,
            surgeryDate: buffer.settings.surgeryDate,
            window: window
        ).filter { $0.date >= displayStart }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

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

            if rawAll.isEmpty {
                Text("No samples buffered yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                if let sel = selectedDate {
                    let day = RecoveryAnalytics.startOfDay(sel)
                    if let v = map[day] {
                        Text("\(RecoveryAnalytics.scrubLabel(day, windowStart: displayStart)) · \(metric.format(v)) \(metric.unit)")
                            .font(.caption.bold().monospacedDigit())
                            .foregroundStyle(color)
                    }
                }

                PhysiologyTrendChart(
                    raw: raw,
                    trend: trend,
                    baseline: baseline,
                    surgeryDate: buffer.settings.surgeryDate,
                    displayStart: displayStart,
                    color: color,
                    metricName: metric.shortName,
                    selectedDate: $selectedDate,
                    interactive: true
                )
                .chartFrame(height: 150)

                if let last = trendAll.last {
                    Text("Latest \(window)-day mean: \(metric.format(last.value)) \(metric.unit)")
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

struct PhysiologyTrendChart: View {
    let raw: [DailyPoint]
    let trend: [DailyPoint]
    let baseline: Double?
    let surgeryDate: Date
    let displayStart: Date
    let color: Color
    let metricName: String
    @Binding var selectedDate: Date?
    var interactive: Bool = false
    var compactAxis: Bool = false

    private var axisEnd: Date? {
        RecoveryAnalytics.lastDate(raw, trend)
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

            ForEach(raw) { pt in
                PointMark(
                    x: .value("Date", pt.date),
                    y: .value(metricName, pt.value)
                )
                .symbolSize(compactAxis ? 8 : 14)
                .foregroundStyle(color.opacity(0.32))
            }

            ForEach(trend) { pt in
                LineMark(
                    x: .value("Date", pt.date),
                    y: .value(metricName, pt.value),
                    series: .value("Phase", pt.phase)
                )
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: compactAxis ? 1.8 : 2.2, lineCap: .round))
            }

            if let last = trend.last {
                PointMark(
                    x: .value("Date", last.date),
                    y: .value(metricName, last.value)
                )
                .symbolSize(compactAxis ? 20 : 32)
                .foregroundStyle(color)
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXAxis {
            recoveryDateAxis(start: displayStart, end: axisEnd, desiredCount: compactAxis ? 3 : 5)
        }
    }
}

// MARK: - Publication-Grade Exportable Physiology 2x2 PNG Card

struct ExportablePhysiologyCardView: View {
    let buffer: RecoveryBuffer

    var body: some View {
        let start = RecoveryAnalytics.displayWindowStart(for: buffer)
        let span = RecoveryAnalytics.displayWindowSpanLabel(for: buffer)
        let days = max(0, RecoveryAnalytics.daysBetween(buffer.settings.surgeryDate, Date()))
        let wk = Double(days) / 7.0

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Internal Physiology & Recovery Rhythm")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                Text(String(format: "%@ · Week %.1f Post-Op · Daily readings (dots) & rolling trend vs. pre-op (dashed)", span, wk))
                    .font(.system(size: 11))
                    .foregroundStyle(Color(red: 0.278, green: 0.333, blue: 0.412))
            }

            Grid(horizontalSpacing: 22, verticalSpacing: 14) {
                GridRow {
                    miniPhysPanel(.restingHrBpm, color: RecoveryPillar.physiology.accentColor, window: 5, start: start)
                    miniPhysPanel(.hrvSdnnMs, color: RecoveryPillar.gait.accentColor, window: 5, start: start)
                }
                GridRow {
                    miniWristTempPanel(start: start)
                    miniPhysPanel(.sleepHours, color: RecoveryPillar.volume.accentColor, window: 5, start: start)
                }
            }

            Text("Source: On-device Apple Health buffer (Resting HR, HRV SDNN, Wrist Temp, Continuous Sleep).")
                .font(.system(size: 10))
                .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
        }
        .padding(22)
        .background(Color.white)
    }

    private func miniPhysPanel(_ metric: RecoveryMetricKey, color: Color, window: Int, start: Date) -> some View {
        let map = RecoveryAnalytics.seriesMap(for: metric, in: buffer)
        let base = RecoveryAnalytics.preOpBaseline(for: metric, in: buffer)
        let rawAll = map.keys.filter { $0 >= start }.sorted().compactMap { dt in map[dt].map { DailyPoint(date: dt, value: $0) } }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(series: map, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: window)
            .filter { $0.date >= start }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(metric.displayName) (\(metric.unit))")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                    .lineLimit(1)
                Spacer()
                if let base {
                    Text("Pre \(metric.format(base))")
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundStyle(Color(red: 0.392, green: 0.455, blue: 0.545))
                }
                if let last = trendAll.last {
                    Text("Now \(metric.format(last.value))")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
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
            .frame(height: 128)
        }
    }

    private func miniWristTempPanel(start: Date) -> some View {
        let imp = buffer.settings.usesImperial
        let dScale = imp ? 1.8 : 1.0
        let deltaUnit = imp ? "Δ°F" : "Δ°C"
        let absUnit = imp ? "°F" : "°C"
        let res = RecoveryAnalytics.wristTempDeltaSeries(in: buffer)
        let rawAll = res.map.keys.filter { $0 >= start }.sorted().compactMap { dt in
            res.map[dt].map { DailyPoint(date: dt, value: $0 * dScale) }
        }
        let dates = RecoveryAnalytics.dateRange(for: buffer)
        let trendAll = RecoveryAnalytics.splitRollingMean(series: res.map, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 4)
            .filter { $0.date >= start }
            .map { DailyPoint(date: $0.date, value: $0.value * dScale, phase: $0.phase) }
        let raw = RecoveryAnalytics.downsample(rawAll, maxCount: 180)
        let trend = RecoveryAnalytics.downsample(trendAll, maxCount: 260)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("Wrist Temp (\(deltaUnit))")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(red: 0.059, green: 0.090, blue: 0.165))
                Spacer()
                if let last = trendAll.last {
                    Text(String(format: "Now %+.2f%@", last.value, absUnit))
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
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
                metricName: deltaUnit,
                selectedDate: .constant(nil),
                interactive: false,
                compactAxis: true
            )
            .frame(height: 128)
        }
    }
}
