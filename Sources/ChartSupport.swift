import Charts
import SwiftUI
import UIKit

// MARK: - Adaptive Date Axis (day → month → year ticks)

/// Picks calendar-aligned X-axis ticks and labels that stay readable from a 7-day window
/// up to multi-year history (e.g. "Sep ’25 · Nov · Jan ’26" or "2024 · 2025 · 2026"
/// instead of repeating "Jan 1").
struct DateAxisPlan {
    enum Granularity {
        case day
        case month
        case year
    }

    let ticks: [Date]
    let granularity: Granularity
    private let labels: [Date: String]

    init(start: Date, end: Date, desiredCount: Int = 5) {
        let cal = RecoveryAnalytics.calendar
        let s = cal.startOfDay(for: min(start, end))
        let e = cal.startOfDay(for: max(start, end))
        let maxTicks = max(2, desiredCount)
        let spanDays = cal.dateComponents([.day], from: s, to: e).day ?? 0

        var ticks: [Date] = []
        let granularity: Granularity

        if spanDays <= 92 {
            granularity = .day
            let strides = [1, 2, 3, 5, 7, 14, 21, 28]
            let step = strides.first { spanDays / $0 + 1 <= maxTicks } ?? 28
            var cursor = s
            while cursor <= e {
                ticks.append(cursor)
                guard let next = cal.date(byAdding: .day, value: step, to: cursor) else { break }
                cursor = next
            }
        } else {
            var comps = cal.dateComponents([.year, .month], from: s)
            comps.day = 1
            var firstMonth = cal.date(from: comps) ?? s
            if firstMonth < s, let next = cal.date(byAdding: .month, value: 1, to: firstMonth) {
                firstMonth = next
            }

            func ticksForStep(_ step: Int) -> [Date] {
                var result: [Date] = []
                var cursor = firstMonth
                while cursor <= e {
                    let y = cal.component(.year, from: cursor)
                    let m = cal.component(.month, from: cursor)
                    if (y * 12 + (m - 1)) % step == 0 {
                        result.append(cursor)
                    }
                    guard let next = cal.date(byAdding: .month, value: 1, to: cursor) else { break }
                    cursor = next
                }
                return result
            }

            let strides = [1, 2, 3, 4, 6, 12, 24, 36, 60]
            var chosenIndex = strides.firstIndex { ticksForStep($0).count <= maxTicks } ?? (strides.count - 1)
            var candidateTicks = ticksForStep(strides[chosenIndex])
            if candidateTicks.count < 2 && s < e && chosenIndex > 0 {
                chosenIndex -= 1
                candidateTicks = ticksForStep(strides[chosenIndex])
            }
            let step = strides[chosenIndex]
            granularity = step >= 12 ? .year : .month
            ticks = candidateTicks
        }

        self.ticks = ticks
        self.granularity = granularity

        let crossesYears = cal.component(.year, from: s) != cal.component(.year, from: e)
        var labels: [Date: String] = [:]
        var previousYear: Int?
        for tick in ticks {
            let year = cal.component(.year, from: tick)
            let yearChanged = previousYear.map { $0 != year } ?? true
            switch granularity {
            case .year:
                labels[tick] = String(year)
            case .month:
                let month = DateAxisPlan.monthFormatter.string(from: tick)
                labels[tick] = yearChanged ? "\(month) ’\(DateAxisPlan.twoDigitYear(year))" : month
            case .day:
                let day = DateAxisPlan.dayFormatter.string(from: tick)
                labels[tick] = (crossesYears && yearChanged) ? "\(day) ’\(DateAxisPlan.twoDigitYear(year))" : day
            }
            previousYear = year
        }
        self.labels = labels
    }

    func label(for date: Date) -> String {
        let day = RecoveryAnalytics.calendar.startOfDay(for: date)
        return labels[day] ?? DateAxisPlan.dayFormatter.string(from: date)
    }

    private static func twoDigitYear(_ year: Int) -> String {
        String(format: "%02d", year % 100)
    }

    private static let monthFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale.current
        df.setLocalizedDateFormatFromTemplate("MMM")
        return df
    }()

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale.current
        df.setLocalizedDateFormatFromTemplate("MMMd")
        return df
    }()
}

/// Drop-in replacement for `AxisMarks(values: .automatic) { AxisValueLabel(format: .dateTime.month().day()) }`
/// that adapts tick spacing and labels to the visible span.
func recoveryDateAxis(start: Date, end: Date?, desiredCount: Int = 5) -> some AxisContent {
    let plan = DateAxisPlan(start: start, end: end ?? start, desiredCount: desiredCount)
    return AxisMarks(values: plan.ticks) { value in
        AxisGridLine()
        AxisValueLabel {
            if let date = value.as(Date.self) {
                Text(plan.label(for: date))
            }
        }
    }
}

extension RecoveryAnalytics {
    /// Scrub / tooltip date label. Adds the year whenever the visible window spans more than one
    /// calendar year or reaches outside the current calendar year.
    static func scrubLabel(_ date: Date, windowStart: Date, windowEnd: Date? = nil) -> String {
        let cal = calendar
        let nowYear = cal.component(.year, from: Date())
        let refYear = cal.component(.year, from: windowEnd ?? Date())
        let showYear = cal.component(.year, from: windowStart) != refYear
            || cal.component(.year, from: windowStart) != nowYear
            || cal.component(.year, from: date) != nowYear
        return showYear ? scrubYearFormatter.string(from: date) : scrubDayFormatter.string(from: date)
    }

    /// Latest date across several point series (used as the right edge of the date axis).
    static func lastDate(_ series: [DailyPoint]...) -> Date? {
        series.compactMap { $0.map(\.date).max() }.max()
    }

    private static let scrubDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale.current
        df.setLocalizedDateFormatFromTemplate("MMMd")
        return df
    }()

    private static let scrubYearFormatter: DateFormatter = {
        let df = DateFormatter()
        df.locale = Locale.current
        df.setLocalizedDateFormatFromTemplate("MMMdyyyy")
        return df
    }()
}

// MARK: - Full-Screen (Landscape-Capable) Chart Cards

private struct ChartExpandedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// `true` when a chart card is being shown in the full-screen viewer.
    var isChartExpanded: Bool {
        get { self[ChartExpandedKey.self] }
        set { self[ChartExpandedKey.self] = newValue }
    }
}

private struct ChartFrameModifier: ViewModifier {
    @Environment(\.isChartExpanded) private var isExpanded
    let height: CGFloat

    func body(content: Content) -> some View {
        if isExpanded {
            content.frame(minHeight: min(height, 110), maxHeight: .infinity)
        } else {
            content.frame(height: height)
        }
    }
}

extension View {
    /// Fixed chart height in the scrolling card list; grows to fill the screen in the full-screen viewer.
    func chartFrame(height: CGFloat) -> some View {
        modifier(ChartFrameModifier(height: height))
    }

    /// Makes a chart card open full-screen (and rotatable to landscape) when tapped.
    func expandableChart() -> some View {
        ExpandableChartCard(content: self)
    }
}

struct ExpandableChartCard<Content: View>: View {
    @Environment(\.isChartExpanded) private var isExpanded
    @State private var showFullScreen = false
    let content: Content

    var body: some View {
        if isExpanded {
            content
        } else {
            content
                .overlay(alignment: .topTrailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .padding(4)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
                .simultaneousGesture(TapGesture().onEnded { showFullScreen = true })
                .accessibilityAction(named: "Show Full Screen") { showFullScreen = true }
                .fullScreenCover(isPresented: $showFullScreen) {
                    FullScreenChartContainer(content: content)
                }
        }
    }
}

struct FullScreenChartContainer<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let content: Content

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                if verticalSizeClass != .compact {
                    Label("Rotate for a wider view", systemImage: "rotate.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    OrientationController.lockPortrait()
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Close full screen chart")
            }

            content
                .environment(\.isChartExpanded, true)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear { OrientationController.allowLandscape() }
        .onDisappear { OrientationController.lockPortrait() }
    }
}

// MARK: - Orientation Control (portrait app, landscape-capable full-screen charts)

final class AppOrientationDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        OrientationController.mask
    }
}

@MainActor
enum OrientationController {
    static var mask: UIInterfaceOrientationMask = .portrait

    static func allowLandscape() {
        let needsMaskUpdate = mask != .allButUpsideDown
        mask = .allButUpsideDown
        let target: UIInterfaceOrientationMask?
        switch UIDevice.current.orientation {
        case .landscapeLeft:
            target = .landscapeRight
        case .landscapeRight:
            target = .landscapeLeft
        default:
            target = nil
        }
        if needsMaskUpdate || target != nil {
            refresh(requesting: target)
        }
    }

    static func lockPortrait() {
        guard mask != .portrait else { return }
        mask = .portrait
        refresh(requesting: .portrait)
    }

    private static func refresh(requesting orientation: UIInterfaceOrientationMask?) {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                var controller = window.rootViewController
                while let vc = controller {
                    vc.setNeedsUpdateOfSupportedInterfaceOrientations()
                    controller = vc.presentedViewController
                }
            }
            if let orientation {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: orientation)) { _ in }
            }
        }
    }
}
