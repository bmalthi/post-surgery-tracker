import Foundation
import SwiftUI

// MARK: - Metric Definitions

enum RecoveryPillar: String, Codable, CaseIterable, Identifiable {
    case gait = "Movement Quality"
    case volume = "Movement Volume"
    case rhythm = "Daily Rhythm"
    case physiology = "Heart & HRV"

    var id: String { rawValue }

    var accentColor: Color {
        switch self {
        case .gait: return Color(red: 0.051, green: 0.580, blue: 0.533)       // #0D9488 teal
        case .volume: return Color(red: 0.145, green: 0.388, blue: 0.922)     // #2563EB blue
        case .rhythm: return Color(red: 0.851, green: 0.467, blue: 0.024)     // #D97706 amber
        case .physiology: return Color(red: 0.918, green: 0.345, blue: 0.047) // #EA580C orange
        }
    }
}

enum RecoveryMetricKey: String, Codable, CaseIterable, Identifiable {
    case asymmetryPct
    case doubleSupportPct
    case walkSpeedKmh
    case stepLengthCm
    case steadinessPct
    case steadyCadenceSpm
    case walkPaceRetentionPct
    case stairAscentMs
    case stairDescentMs
    case sixMinWalkM
    case distanceKm
    case steps
    case runningKm
    case exerciseMin
    case activeWakingHours
    case maxSedentaryStreakMin
    case walkSustainedKm
    case walkShortFocusedKm
    case walkIndoorConfirmedKm
    case walkIndoorWatchOnlyKm
    case rawHealthKitWalkKm
    case watchImpliedStrideCm
    case iphoneImpliedStrideCm
    case restingHrBpm
    case walkingHrBpm
    case hrvSdnnMs
    case wristTempC
    case vo2Max
    case sleepHours
    case daylightMin

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .asymmetryPct: return "Walking Asymmetry"
        case .doubleSupportPct: return "Double Support Time"
        case .walkSpeedKmh: return "Walking Speed"
        case .stepLengthCm: return "Step Length"
        case .steadinessPct: return "Walking Steadiness"
        case .steadyCadenceSpm: return "Steady Walk Cadence"
        case .walkPaceRetentionPct: return "Late-Walk Pace Retention"
        case .stairAscentMs: return "Stair Ascent Speed"
        case .stairDescentMs: return "Stair Descent Speed"
        case .sixMinWalkM: return "Six-Minute Walk"
        case .distanceKm: return "Walking + Running Distance"
        case .steps: return "Step Count"
        case .runningKm: return "Running Workouts"
        case .exerciseMin: return "Exercise Minutes"
        case .activeWakingHours: return "Mobilized Waking Hours"
        case .maxSedentaryStreakMin: return "Longest Daytime Sitting Streak"
        case .walkSustainedKm: return "Sustained Outdoor Walk"
        case .walkShortFocusedKm: return "Short Focused Walk"
        case .walkIndoorConfirmedKm: return "Indoor (Dual-Confirmed)"
        case .walkIndoorWatchOnlyKm: return "Indoor (Watch-Only Adj.)"
        case .rawHealthKitWalkKm: return "Raw HealthKit Walk"
        case .watchImpliedStrideCm: return "Watch Implied Stride"
        case .iphoneImpliedStrideCm: return "iPhone Implied Stride"
        case .restingHrBpm: return "Resting Heart Rate"
        case .walkingHrBpm: return "Walking Heart Rate"
        case .hrvSdnnMs: return "HRV (SDNN)"
        case .wristTempC: return "Sleeping Wrist Temp"
        case .vo2Max: return "Cardio Fitness (VO₂ Max)"
        case .sleepHours: return "Sleep Duration"
        case .daylightMin: return "Time in Daylight"
        }
    }

    var shortName: String {
        switch self {
        case .asymmetryPct: return "Asymmetry"
        case .doubleSupportPct: return "Double Support"
        case .walkSpeedKmh: return "Walk Speed"
        case .stepLengthCm: return "Step Length"
        case .steadinessPct: return "Steadiness"
        case .steadyCadenceSpm: return "Cadence"
        case .walkPaceRetentionPct: return "Pace Retention"
        case .stairAscentMs: return "Stair Up"
        case .stairDescentMs: return "Stair Down"
        case .sixMinWalkM: return "6-Min Walk"
        case .distanceKm: return "Distance"
        case .steps: return "Steps"
        case .runningKm: return "Running"
        case .exerciseMin: return "Exercise"
        case .activeWakingHours: return "Active Hours"
        case .maxSedentaryStreakMin: return "Max Sit Streak"
        case .walkSustainedKm: return "Sustained Walk"
        case .walkShortFocusedKm: return "Short Walk"
        case .walkIndoorConfirmedKm: return "Indoor Confirmed"
        case .walkIndoorWatchOnlyKm: return "Indoor Watch"
        case .rawHealthKitWalkKm: return "Raw HK Walk"
        case .watchImpliedStrideCm: return "Watch Stride"
        case .iphoneImpliedStrideCm: return "iPhone Stride"
        case .restingHrBpm: return "Resting HR"
        case .walkingHrBpm: return "Walking HR"
        case .hrvSdnnMs: return "HRV SDNN"
        case .wristTempC: return "Wrist Temp"
        case .vo2Max: return "VO₂ Max"
        case .sleepHours: return "Sleep"
        case .daylightMin: return "Daylight"
        }
    }

    var unit: String {
        switch self {
        case .asymmetryPct, .doubleSupportPct, .steadinessPct, .walkPaceRetentionPct: return "%"
        case .walkSpeedKmh: return "km/h"
        case .stepLengthCm, .watchImpliedStrideCm, .iphoneImpliedStrideCm: return "cm"
        case .stairAscentMs, .stairDescentMs: return "m/s"
        case .sixMinWalkM: return "m"
        case .distanceKm, .runningKm, .walkSustainedKm, .walkShortFocusedKm,
             .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm: return "km"
        case .steps: return "steps"
        case .steadyCadenceSpm: return "spm"
        case .exerciseMin, .daylightMin, .maxSedentaryStreakMin: return "min"
        case .activeWakingHours: return "hrs"
        case .restingHrBpm, .walkingHrBpm: return "bpm"
        case .hrvSdnnMs: return "ms"
        case .wristTempC: return "°C"
        case .vo2Max: return "mL/kg·min"
        case .sleepHours: return "h"
        }
    }

    var higherIsBetter: Bool {
        switch self {
        case .asymmetryPct, .doubleSupportPct, .restingHrBpm, .walkingHrBpm, .wristTempC, .maxSedentaryStreakMin:
            return false
        case .walkSpeedKmh, .stepLengthCm, .steadinessPct, .steadyCadenceSpm, .walkPaceRetentionPct,
             .stairAscentMs, .stairDescentMs, .sixMinWalkM,
             .distanceKm, .steps, .runningKm, .exerciseMin, .activeWakingHours,
             .walkSustainedKm, .walkShortFocusedKm,
             .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm,
             .watchImpliedStrideCm, .iphoneImpliedStrideCm, .hrvSdnnMs, .vo2Max, .sleepHours, .daylightMin:
            return true
        }
    }

    var isCumulative: Bool {
        switch self {
        case .distanceKm, .steps, .runningKm, .exerciseMin, .activeWakingHours,
             .walkSustainedKm, .walkShortFocusedKm, .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm,
             .sleepHours, .daylightMin:
            return true
        default:
            return false
        }
    }

    var pillar: RecoveryPillar {
        switch self {
        case .asymmetryPct, .doubleSupportPct, .walkSpeedKmh, .stepLengthCm, .steadinessPct,
             .steadyCadenceSpm, .walkPaceRetentionPct, .stairAscentMs, .stairDescentMs, .sixMinWalkM:
            return .gait
        case .distanceKm, .steps, .runningKm, .exerciseMin, .activeWakingHours, .maxSedentaryStreakMin,
             .walkSustainedKm, .walkShortFocusedKm, .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm,
             .watchImpliedStrideCm, .iphoneImpliedStrideCm:
            return .volume
        case .sleepHours, .daylightMin:
            return .rhythm
        case .restingHrBpm, .walkingHrBpm, .hrvSdnnMs, .wristTempC, .vo2Max:
            return .physiology
        }
    }

    var decimals: Int {
        switch self {
        case .steps, .daylightMin, .restingHrBpm, .walkingHrBpm, .exerciseMin, .sixMinWalkM,
             .steadyCadenceSpm, .walkPaceRetentionPct, .activeWakingHours, .maxSedentaryStreakMin: return 0
        case .hrvSdnnMs, .asymmetryPct, .doubleSupportPct, .stepLengthCm, .steadinessPct, .vo2Max,
             .watchImpliedStrideCm, .iphoneImpliedStrideCm: return 1
        case .walkSpeedKmh, .stairAscentMs, .stairDescentMs, .distanceKm, .runningKm,
             .walkSustainedKm, .walkShortFocusedKm, .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm,
             .wristTempC, .sleepHours: return 2
        }
    }

    func format(_ value: Double) -> String {
        String(format: "%.\(decimals)f", value)
    }

    func displayUnit(imperial: Bool) -> String {
        guard imperial else { return unit }
        switch self {
        case .walkSpeedKmh: return "mph"
        case .stepLengthCm, .watchImpliedStrideCm, .iphoneImpliedStrideCm: return "in"
        case .stairAscentMs, .stairDescentMs: return "ft/s"
        case .sixMinWalkM: return "ft"
        case .distanceKm, .runningKm, .walkSustainedKm, .walkShortFocusedKm,
             .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm: return "mi"
        case .wristTempC: return "°F"
        default: return unit
        }
    }

    func displayValue(_ metricVal: Double, imperial: Bool) -> Double {
        guard imperial else { return metricVal }
        switch self {
        case .walkSpeedKmh, .distanceKm, .runningKm, .walkSustainedKm, .walkShortFocusedKm,
             .walkIndoorConfirmedKm, .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm:
            return metricVal * 0.621371
        case .stepLengthCm, .watchImpliedStrideCm, .iphoneImpliedStrideCm:
            return metricVal / 2.54
        case .stairAscentMs, .stairDescentMs, .sixMinWalkM:
            return metricVal * 3.28084
        case .wristTempC:
            return metricVal * 1.8 + 32.0
        default:
            return metricVal
        }
    }

    func displayDecimals(imperial: Bool) -> Int {
        guard imperial else { return decimals }
        switch self {
        case .walkSpeedKmh, .stepLengthCm, .watchImpliedStrideCm, .iphoneImpliedStrideCm:
            return 1
        case .stairAscentMs, .stairDescentMs, .distanceKm, .runningKm,
             .walkSustainedKm, .walkShortFocusedKm, .walkIndoorConfirmedKm,
             .walkIndoorWatchOnlyKm, .rawHealthKitWalkKm, .wristTempC:
            return 2
        case .sixMinWalkM:
            return 0
        default:
            return decimals
        }
    }

    func formatDisplay(_ metricVal: Double, imperial: Bool) -> String {
        let converted = displayValue(metricVal, imperial: imperial)
        return String(format: "%.\(displayDecimals(imperial: imperial))f", converted)
    }
}

enum UnitSystemPreference: String, Codable, CaseIterable, Identifiable {
    case system
    case metric
    case imperial

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System Default"
        case .metric: return "Metric (km, cm, °C)"
        case .imperial: return "Imperial (mi, in, °F)"
        }
    }

    var shortLabel: String {
        switch self {
        case .system: return usesImperial ? "Auto (mi)" : "Auto (km)"
        case .metric: return "Metric"
        case .imperial: return "Imperial"
        }
    }

    var usesImperial: Bool {
        switch self {
        case .metric: return false
        case .imperial: return true
        case .system: return Locale.current.measurementSystem == .us
        }
    }
}

enum ProcedureCategory: String, Codable, CaseIterable, Identifiable {
    case lowerLimb = "Lower Body (Hip, Knee, Ankle)"
    case spineOrCore = "Spine / Pelvis / Core"
    case upperLimb = "Upper Body (Shoulder, Arm)"
    case generalMedical = "General / Cardiac / Abdominal"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .lowerLimb: return "Lower Body"
        case .spineOrCore: return "Spine / Core"
        case .upperLimb: return "Upper Body"
        case .generalMedical: return "General / Medical"
        }
    }

    var includesLimpAsymmetryInScorecard: Bool {
        switch self {
        case .lowerLimb, .spineOrCore: return true
        case .upperLimb, .generalMedical: return false
        }
    }
}

enum ChartTimeWindow: String, CaseIterable, Identifiable {
    case sinceSurgery = "Surgery"
    case last7 = "L7"
    case last28 = "L28"
    case oneYear = "1Y"
    case allTime = "All"

    var id: String { rawValue }
}

struct WalkingBreakdownBucket: Identifiable, Hashable {
    let date: Date
    let indoorConfirmedKm: Double
    let indoorWatchKm: Double
    let shortFocusedKm: Double
    let sustainedWalkKm: Double
    let runningKm: Double
    let realTotalKm: Double
    let rawTotalKm: Double

    var id: Date { date }

    var focusedSharePct: Double {
        guard realTotalKm > 0 else { return 0 }
        return (shortFocusedKm + sustainedWalkKm + runningKm) / realTotalKm * 100.0
    }
}

struct WeeklyVolumeBucket: Identifiable, Hashable {
    let weekStart: Date
    let label: String
    let walkKm: Double
    let runKm: Double
    let totalKm: Double
    let isPostOp: Bool

    var id: Date { weekStart }
}

// MARK: - Core Persisted Records

struct DailyMetricAggregate: Codable, Hashable, Identifiable {
    let date: String // YYYY-MM-DD (local)
    let metric: RecoveryMetricKey
    let mean: Double
    let median: Double?
    let minVal: Double?
    let maxVal: Double?
    let sumVal: Double?
    let count: Int

    var id: String { "\(date)|\(metric.rawValue)" }

    var value: Double {
        if metric.isCumulative {
            return sumVal ?? mean
        }
        return mean
    }
}

struct CheckInEntry: Codable, Hashable, Identifiable {
    let id: UUID
    let timestamp: Date
    let dateString: String
    let painScore: Int
    let milestone: String?
    let note: String?
    let source: String // "iPhone" or "Apple Watch"

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        dateString: String? = nil,
        painScore: Int,
        milestone: String? = nil,
        note: String? = nil,
        source: String = "iPhone"
    ) {
        self.id = id
        self.timestamp = timestamp
        self.dateString = dateString ?? RecoveryAnalytics.yyyyMMdd(timestamp)
        self.painScore = max(0, min(10, painScore))
        self.milestone = milestone?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.note = note?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        self.source = source
    }
}

enum RefreshCadence: String, Codable, CaseIterable, Identifiable {
    case twiceWeekly
    case every5Days
    case every6Days
    case weekly
    case manual

    var id: String { rawValue }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = (try? container.decode(String.self)) ?? ""
        switch raw {
        case "twiceWeekly", "biweekly": self = .twiceWeekly
        case "every5Days": self = .every5Days
        case "every6Days": self = .every6Days
        case "weekly": self = .weekly
        case "manual": self = .manual
        default: self = .twiceWeekly
        }
    }

    var label: String {
        switch self {
        case .twiceWeekly: return "Twice Weekly (Every 3 Days — Gap-Safe)"
        case .every5Days: return "Every 5 Days (2-Day Grace)"
        case .every6Days: return "Every 6 Days (Max Safe)"
        case .weekly: return "Weekly (Every 7 Days — HealthKit Only)"
        case .manual: return "Manual Only"
        }
    }

    var shortLabel: String {
        switch self {
        case .twiceWeekly: return "Every 3d"
        case .every5Days: return "Every 5d"
        case .every6Days: return "Every 6d"
        case .weekly: return "Weekly"
        case .manual: return "Manual"
        }
    }

    var intervalDays: Int? {
        switch self {
        case .twiceWeekly: return 3
        case .every5Days: return 5
        case .every6Days: return 6
        case .weekly: return 7
        case .manual: return nil
        }
    }
}

enum CalibrationSource: String, Codable {
    case coreMotionAndHealthKit = "7-Day CoreMotion + HealthKit"
    case coreMotionOnly = "7-Day CoreMotion"
    case healthKitStepLength = "HealthKit Step Length"
    case healthKitHeight = "HealthKit Height"
    case populationDefault = "Standard Default"
}

struct CalibrationProfile: Codable, Equatable {
    var source: CalibrationSource
    var calibratedAt: Date?
    var sustainedStrideM: Double
    var shortWalkStrideM: Double
    var indoorStrideM: Double
    var watchIndoorDiscount: Double
    var naturalCadenceSpm: Double
    var sustainedSteps10Min: Double
    var shortSteps10Min: Double

    static let standardDefault = CalibrationProfile(
        source: .populationDefault,
        calibratedAt: nil,
        sustainedStrideM: 0.72,
        shortWalkStrideM: 0.66,
        indoorStrideM: 0.58,
        watchIndoorDiscount: 0.88,
        naturalCadenceSpm: 100.0,
        sustainedSteps10Min: 495.0,
        shortSteps10Min: 355.0
    )
}

struct RecoverySettings: Codable, Equatable {
    var surgeryDate: Date
    var preOpWindowDays: Int
    var cadence: RefreshCadence
    var reminderWeekday: Int // 1 = Sunday ... 7 = Saturday
    var reminderHour: Int
    var procedureName: String
    var bodySide: String
    var hasConfiguredProfile: Bool
    var calibration: CalibrationProfile?
    var enableCoreMotionInsights: Bool
    var unitPreference: UnitSystemPreference
    var procedureCategory: ProcedureCategory
    var hasAcceptedDisclaimer: Bool

    var usesImperial: Bool {
        unitPreference.usesImperial
    }

    init(
        surgeryDate: Date,
        preOpWindowDays: Int,
        cadence: RefreshCadence,
        reminderWeekday: Int,
        reminderHour: Int,
        procedureName: String = "Surgery Recovery",
        bodySide: String = "N/A",
        hasConfiguredProfile: Bool = false,
        calibration: CalibrationProfile? = nil,
        enableCoreMotionInsights: Bool = true,
        unitPreference: UnitSystemPreference = .system,
        procedureCategory: ProcedureCategory = .lowerLimb,
        hasAcceptedDisclaimer: Bool = false
    ) {
        self.surgeryDate = surgeryDate
        self.preOpWindowDays = preOpWindowDays
        self.cadence = cadence
        self.reminderWeekday = reminderWeekday
        self.reminderHour = reminderHour
        self.procedureName = procedureName
        self.bodySide = bodySide
        self.hasConfiguredProfile = hasConfiguredProfile
        self.calibration = calibration
        self.enableCoreMotionInsights = enableCoreMotionInsights
        self.unitPreference = unitPreference
        self.procedureCategory = procedureCategory
        self.hasAcceptedDisclaimer = hasAcceptedDisclaimer
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.surgeryDate = try c.decode(Date.self, forKey: .surgeryDate)
        self.preOpWindowDays = try c.decodeIfPresent(Int.self, forKey: .preOpWindowDays) ?? 45
        let hadProfileFlag = try c.decodeIfPresent(Bool.self, forKey: .hasConfiguredProfile)
        let decodedCadence = try c.decodeIfPresent(RefreshCadence.self, forKey: .cadence) ?? .twiceWeekly
        // Upgrade migrated v1.0 buffers (which lacked hasConfiguredProfile) to gap-safe twiceWeekly
        self.cadence = (hadProfileFlag == nil) ? .twiceWeekly : decodedCadence
        self.reminderWeekday = try c.decodeIfPresent(Int.self, forKey: .reminderWeekday) ?? 1
        self.reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 9
        self.procedureName = try c.decodeIfPresent(String.self, forKey: .procedureName) ?? "Surgery Recovery"
        self.bodySide = try c.decodeIfPresent(String.self, forKey: .bodySide) ?? "N/A"
        // Existing saved settings from v1/v2 already had a user-configured surgery timeline
        self.hasConfiguredProfile = hadProfileFlag ?? true
        self.calibration = try c.decodeIfPresent(CalibrationProfile.self, forKey: .calibration)
        self.enableCoreMotionInsights = try c.decodeIfPresent(Bool.self, forKey: .enableCoreMotionInsights) ?? true
        self.unitPreference = try c.decodeIfPresent(UnitSystemPreference.self, forKey: .unitPreference) ?? .system
        self.procedureCategory = try c.decodeIfPresent(ProcedureCategory.self, forKey: .procedureCategory) ?? .lowerLimb
        self.hasAcceptedDisclaimer = try c.decodeIfPresent(Bool.self, forKey: .hasAcceptedDisclaimer) ?? (hadProfileFlag != nil)
    }

    static var `default`: RecoverySettings {
        RecoverySettings(
            surgeryDate: RecoveryAnalytics.startOfDay(Date()),
            preOpWindowDays: 45,
            cadence: .twiceWeekly,
            reminderWeekday: 1,
            reminderHour: 9,
            procedureName: "Surgery Recovery",
            bodySide: "N/A",
            hasConfiguredProfile: false,
            calibration: nil,
            enableCoreMotionInsights: true,
            unitPreference: .system,
            procedureCategory: .lowerLimb,
            hasAcceptedDisclaimer: false
        )
    }
}

struct RecoveryBuffer: Codable {
    static let currentSchemaVersion = 4

    var schemaVersion: Int
    var settings: RecoverySettings
    var lastSyncedAt: Date?
    var dailyAggregates: [DailyMetricAggregate]
    var checkIns: [CheckInEntry]
    var revision: UUID = UUID()

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case settings
        case lastSyncedAt
        case dailyAggregates
        case checkIns
    }

    var nextSyncDueDate: Date? {
        guard let interval = settings.cadence.intervalDays, let last = lastSyncedAt else { return nil }
        return RecoveryAnalytics.addDays(last, interval)
    }

    static func empty(settings: RecoverySettings = .default) -> RecoveryBuffer {
        RecoveryBuffer(
            schemaVersion: currentSchemaVersion,
            settings: settings,
            lastSyncedAt: nil,
            dailyAggregates: [],
            checkIns: [],
            revision: UUID()
        )
    }
}

// MARK: - Watch Companion Snapshot

struct WatchMetricItem: Codable, Hashable, Identifiable {
    let key: RecoveryMetricKey
    let latestValue: Double?
    let baselineValue: Double?

    var id: String { key.rawValue }
}

struct WatchPillarItem: Codable, Hashable, Identifiable {
    let pillar: RecoveryPillar
    let scorePct: Double?

    var id: String { pillar.rawValue }
}

struct WatchRecoverySnapshot: Codable {
    let procedureName: String
    let syncedAt: Date?
    let surgeryDateString: String
    let daysPostOp: Int
    let weeksPostOp: Double
    let pillars: [WatchPillarItem]
    let gaitMetrics: [WatchMetricItem]
    let latestSteadinessPct: Double?
    let latestSteadinessDate: String?
    let cadenceLabel: String
    let isSyncDue: Bool
    let recentCheckIns: [CheckInEntry]
    let usesImperial: Bool

    init(
        procedureName: String = "Post-Surgery",
        syncedAt: Date?,
        surgeryDateString: String,
        daysPostOp: Int,
        weeksPostOp: Double,
        pillars: [WatchPillarItem],
        gaitMetrics: [WatchMetricItem],
        latestSteadinessPct: Double?,
        latestSteadinessDate: String?,
        cadenceLabel: String,
        isSyncDue: Bool,
        recentCheckIns: [CheckInEntry],
        usesImperial: Bool = false
    ) {
        self.procedureName = procedureName
        self.syncedAt = syncedAt
        self.surgeryDateString = surgeryDateString
        self.daysPostOp = daysPostOp
        self.weeksPostOp = weeksPostOp
        self.pillars = pillars
        self.gaitMetrics = gaitMetrics
        self.latestSteadinessPct = latestSteadinessPct
        self.latestSteadinessDate = latestSteadinessDate
        self.cadenceLabel = cadenceLabel
        self.isSyncDue = isSyncDue
        self.recentCheckIns = recentCheckIns
        self.usesImperial = usesImperial
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.procedureName = try c.decodeIfPresent(String.self, forKey: .procedureName) ?? "Post-Surgery"
        self.syncedAt = try c.decodeIfPresent(Date.self, forKey: .syncedAt)
        self.surgeryDateString = try c.decode(String.self, forKey: .surgeryDateString)
        self.daysPostOp = try c.decode(Int.self, forKey: .daysPostOp)
        self.weeksPostOp = try c.decode(Double.self, forKey: .weeksPostOp)
        self.pillars = try c.decode([WatchPillarItem].self, forKey: .pillars)
        self.gaitMetrics = try c.decode([WatchMetricItem].self, forKey: .gaitMetrics)
        self.latestSteadinessPct = try c.decodeIfPresent(Double.self, forKey: .latestSteadinessPct)
        self.latestSteadinessDate = try c.decodeIfPresent(String.self, forKey: .latestSteadinessDate)
        self.cadenceLabel = try c.decode(String.self, forKey: .cadenceLabel)
        self.isSyncDue = try c.decode(Bool.self, forKey: .isSyncDue)
        self.recentCheckIns = try c.decodeIfPresent([CheckInEntry].self, forKey: .recentCheckIns) ?? []
        self.usesImperial = try c.decodeIfPresent(Bool.self, forKey: .usesImperial) ?? false
    }
}

// MARK: - Analytics & Derived Series

struct DailyPoint: Identifiable, Hashable {
    let date: Date
    let value: Double
    let phase: String

    var id: Date { date }

    init(date: Date, value: Double, phase: String = "post") {
        self.date = date
        self.value = value
        self.phase = phase
    }
}

struct PillarSummary: Identifiable {
    let pillar: RecoveryPillar
    let currentPct: Double?
    let subtitle: String
    var id: RecoveryPillar { pillar }
}

struct ScorecardSeries: Identifiable {
    let pillar: RecoveryPillar
    let points: [DailyPoint]
    var id: RecoveryPillar { pillar }
}

enum RecoveryAnalytics {
    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }()

    private static let formatterLock = NSLock()
    private static let parseCacheLock = NSLock()
    private static var parsedDateCache: [String: Date] = [:]

    private static let indexLock = NSLock()
    private static var cachedIndex: CachedBufferIndex?

    private struct BufferCacheKey: Equatable {
        let revision: UUID
        let settings: RecoverySettings
        let aggregateCount: Int
        let lastSyncedAt: Date?
    }

    private final class CachedBufferIndex {
        let key: BufferCacheKey
        let byMetric: [RecoveryMetricKey: [Date: Double]]
        let minDate: Date?
        let maxDate: Date?
        let fullDateRange: [Date]
        var preOpBaselines: [RecoveryMetricKey: Double?] = [:]
        var scorecards: (series: [ScorecardSeries], summaries: [PillarSummary])?

        init(
            key: BufferCacheKey,
            byMetric: [RecoveryMetricKey: [Date: Double]],
            minDate: Date?,
            maxDate: Date?,
            fullDateRange: [Date]
        ) {
            self.key = key
            self.byMetric = byMetric
            self.minDate = minDate
            self.maxDate = maxDate
            self.fullDateRange = fullDateRange
        }
    }

    private static func bufferIndex(for buffer: RecoveryBuffer) -> CachedBufferIndex {
        let key = BufferCacheKey(
            revision: buffer.revision,
            settings: buffer.settings,
            aggregateCount: buffer.dailyAggregates.count,
            lastSyncedAt: buffer.lastSyncedAt
        )

        indexLock.lock()
        if let existing = cachedIndex, existing.key == key {
            indexLock.unlock()
            return existing
        }
        indexLock.unlock()

        var byMetric: [RecoveryMetricKey: [Date: Double]] = [:]
        var minDate: Date?
        var maxDate: Date?

        for agg in buffer.dailyAggregates {
            guard let dt = parseDate(agg.date) else { continue }
            byMetric[agg.metric, default: [:]][dt] = agg.value
            if let curMin = minDate {
                if dt < curMin { minDate = dt }
            } else {
                minDate = dt
            }
            if let curMax = maxDate {
                if dt > curMax { maxDate = dt }
            } else {
                maxDate = dt
            }
        }

        let surg = startOfDay(buffer.settings.surgeryDate)
        let minD = minDate ?? addDays(surg, -buffer.settings.preOpWindowDays)
        let maxD = maxDate ?? max(startOfDay(Date()), addDays(surg, 7))
        let start = min(minD, addDays(surg, -min(buffer.settings.preOpWindowDays, 90)))
        let total = max(1, daysBetween(start, maxD))
        let fullDateRange = (0...total).map { addDays(start, $0) }

        let built = CachedBufferIndex(
            key: key,
            byMetric: byMetric,
            minDate: minDate,
            maxDate: maxDate,
            fullDateRange: fullDateRange
        )

        indexLock.lock()
        cachedIndex = built
        indexLock.unlock()
        return built
    }

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    private static let shortDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "MMM d"
        return df
    }()

    static func yyyyMMdd(_ date: Date) -> String {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return dayFormatter.string(from: date)
    }

    static func parseDate(_ str: String) -> Date? {
        parseCacheLock.lock()
        if let hit = parsedDateCache[str] {
            parseCacheLock.unlock()
            return hit
        }
        parseCacheLock.unlock()

        var parsed: Date?
        let bytes = Array(str.utf8)
        if bytes.count == 10, bytes[4] == 45, bytes[7] == 45 {
            func digit(_ b: UInt8) -> Int? {
                (b >= 48 && b <= 57) ? Int(b - 48) : nil
            }
            if let y1 = digit(bytes[0]), let y2 = digit(bytes[1]),
               let y3 = digit(bytes[2]), let y4 = digit(bytes[3]),
               let m1 = digit(bytes[5]), let m2 = digit(bytes[6]),
               let d1 = digit(bytes[8]), let d2 = digit(bytes[9]) {
                let y = y1 * 1000 + y2 * 100 + y3 * 10 + y4
                let m = m1 * 10 + m2
                let d = d1 * 10 + d2
                if (1...12).contains(m), (1...31).contains(d) {
                    var comps = DateComponents()
                    comps.calendar = calendar
                    comps.timeZone = calendar.timeZone
                    comps.year = y
                    comps.month = m
                    comps.day = d
                    parsed = comps.date
                }
            }
        }

        if parsed == nil {
            formatterLock.lock()
            let raw = dayFormatter.date(from: str)
            formatterLock.unlock()
            parsed = raw.map(startOfDay)
        }

        if let parsed {
            parseCacheLock.lock()
            if parsedDateCache.count > 8_000 {
                parsedDateCache.removeAll(keepingCapacity: true)
            }
            parsedDateCache[str] = parsed
            parseCacheLock.unlock()
        }
        return parsed
    }

    static func shortLabel(_ date: Date) -> String {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return shortDateFormatter.string(from: date)
    }

    static func startOfDay(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    static func addDays(_ date: Date, _ days: Int) -> Date {
        calendar.date(byAdding: .day, value: days, to: startOfDay(date)) ?? date
    }

    static func daysBetween(_ from: Date, _ to: Date) -> Int {
        calendar.dateComponents([.day], from: startOfDay(from), to: startOfDay(to)).day ?? 0
    }

    static func seriesMap(
        for metric: RecoveryMetricKey,
        in buffer: RecoveryBuffer
    ) -> [Date: Double] {
        bufferIndex(for: buffer).byMetric[metric] ?? [:]
    }

    static func preOpBaseline(
        for metric: RecoveryMetricKey,
        in buffer: RecoveryBuffer
    ) -> Double? {
        let idx = bufferIndex(for: buffer)
        indexLock.lock()
        if let cached = idx.preOpBaselines[metric] {
            indexLock.unlock()
            return cached
        }
        indexLock.unlock()

        let surg = startOfDay(buffer.settings.surgeryDate)
        let preStart = addDays(surg, -buffer.settings.preOpWindowDays)
        let map = idx.byMetric[metric] ?? [:]
        var sum = 0.0
        var count = 0
        for (dt, v) in map where dt >= preStart && dt < surg {
            sum += v
            count += 1
        }
        let result: Double? = count > 0 ? (sum / Double(count)) : nil

        indexLock.lock()
        idx.preOpBaselines[metric] = result
        indexLock.unlock()
        return result
    }

    static func downsample(_ points: [DailyPoint], maxCount: Int) -> [DailyPoint] {
        guard maxCount > 2, points.count > maxCount else { return points }

        func sampleRun(_ run: ArraySlice<DailyPoint>, target: Int) -> [DailyPoint] {
            guard target > 2, run.count > target else { return Array(run) }
            let arr = Array(run)
            var out: [DailyPoint] = []
            out.reserveCapacity(target)
            let lastIdx = arr.count - 1
            for i in 0..<target {
                let pos = Int((Double(i) * Double(lastIdx) / Double(target - 1)).rounded())
                out.append(arr[min(lastIdx, max(0, pos))])
            }
            return out
        }

        // Preserve phase boundary ("pre" vs "post") without bridging across surgery
        var runs: [ArraySlice<DailyPoint>] = []
        var runStart = 0
        for i in 1..<points.count {
            if points[i].phase != points[i - 1].phase {
                runs.append(points[runStart..<i])
                runStart = i
            }
        }
        runs.append(points[runStart..<points.count])

        if runs.count == 1 {
            return sampleRun(runs[0], target: maxCount)
        }

        var out: [DailyPoint] = []
        out.reserveCapacity(maxCount)
        for run in runs {
            let share = max(2, Int((Double(run.count) / Double(points.count) * Double(maxCount)).rounded()))
            out.append(contentsOf: sampleRun(run, target: share))
        }
        return out
    }

    static func splitRollingMean(
        series: [Date: Double],
        dates: [Date],
        surgeryDate: Date,
        window: Int,
        minObservations: Int = 1
    ) -> [DailyPoint] {
        let surg = startOfDay(surgeryDate)
        let preDates = dates.filter { startOfDay($0) < surg }
        let postDates = dates.filter { startOfDay($0) >= surg }

        func smooth(_ subset: [Date], phase: String) -> [DailyPoint] {
            var out: [DailyPoint] = []
            for i in subset.indices {
                let lo = max(0, i - window + 1)
                var vals: [Double] = []
                for k in lo...i {
                    if let v = series[subset[k]] {
                        vals.append(v)
                    }
                }
                if vals.count >= minObservations, series[subset[i]] != nil {
                    out.append(DailyPoint(date: subset[i], value: vals.reduce(0, +) / Double(vals.count), phase: phase))
                }
            }
            return out
        }

        return smooth(preDates, phase: "pre") + smooth(postDates, phase: "post")
    }

    static func trailingMean(
        series: [Date: Double],
        dates: [Date],
        surgeryDate: Date,
        window: Int,
        minObservations: Int = 1
    ) -> [DailyPoint] {
        let surg = startOfDay(surgeryDate)
        let preDates = dates.filter { startOfDay($0) < surg }
        let postDates = dates.filter { startOfDay($0) >= surg }

        func smooth(_ subset: [Date], phase: String) -> [DailyPoint] {
            var out: [DailyPoint] = []
            for i in subset.indices {
                let lo = max(0, i - window + 1)
                var vals: [Double] = []
                for k in lo...i {
                    if let v = series[subset[k]] {
                        vals.append(v)
                    }
                }
                if vals.count >= minObservations {
                    out.append(DailyPoint(date: subset[i], value: vals.reduce(0, +) / Double(vals.count), phase: phase))
                }
            }
            return out
        }

        return smooth(preDates, phase: "pre") + smooth(postDates, phase: "post")
    }

    static func dateRange(for buffer: RecoveryBuffer, fallbackWindowDays: Int = 90) -> [Date] {
        let idx = bufferIndex(for: buffer)
        if fallbackWindowDays == 90 {
            return idx.fullDateRange
        }
        let surg = startOfDay(buffer.settings.surgeryDate)
        let minD = idx.minDate ?? addDays(surg, -buffer.settings.preOpWindowDays)
        let maxD = idx.maxDate ?? max(startOfDay(Date()), addDays(surg, 7))
        let start = min(minD, addDays(surg, -min(buffer.settings.preOpWindowDays, fallbackWindowDays)))
        let total = max(1, daysBetween(start, maxD))
        return (0...total).map { addDays(start, $0) }
    }

    private static let mediumDateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.timeZone = .current
        df.dateFormat = "MMM d, yyyy"
        return df
    }()

    static func displayWindowStart(for buffer: RecoveryBuffer) -> Date {
        let idx = bufferIndex(for: buffer)
        let surg = startOfDay(buffer.settings.surgeryDate)
        let maxDate = idx.maxDate ?? startOfDay(Date())
        if maxDate < surg {
            return addDays(maxDate, -30)
        }
        return addDays(surg, -14)
    }

    static func windowStart(for window: ChartTimeWindow, in buffer: RecoveryBuffer) -> Date {
        let idx = bufferIndex(for: buffer)
        let minDate = idx.minDate ?? displayWindowStart(for: buffer)
        let maxDate = idx.maxDate ?? startOfDay(Date())

        switch window {
        case .sinceSurgery:
            return max(minDate, displayWindowStart(for: buffer))
        case .last7:
            return max(minDate, addDays(maxDate, -6))
        case .last28:
            return max(minDate, addDays(maxDate, -27))
        case .oneYear:
            return max(minDate, addDays(maxDate, -365))
        case .allTime:
            return minDate
        }
    }

    /// Latest buffered day (right edge of every chart window).
    static func windowEnd(in buffer: RecoveryBuffer) -> Date {
        bufferIndex(for: buffer).maxDate ?? startOfDay(Date())
    }

    static func windowSpanLabel(for window: ChartTimeWindow, in buffer: RecoveryBuffer) -> String {
        let idx = bufferIndex(for: buffer)
        let start = windowStart(for: window, in: buffer)
        let end = idx.maxDate ?? startOfDay(Date())
        let days = daysBetween(start, end)
        if days > 180 {
            formatterLock.lock()
            let sStr = mediumDateFormatter.string(from: start)
            let eStr = mediumDateFormatter.string(from: end)
            formatterLock.unlock()
            return "\(sStr) – \(eStr)"
        }
        return "\(shortLabel(start)) – \(shortLabel(end))"
    }

    static func displayWindowSpanLabel(for buffer: RecoveryBuffer) -> String {
        windowSpanLabel(for: .sinceSurgery, in: buffer)
    }

    static func walkingBreakdownSeries(
        in buffer: RecoveryBuffer,
        window: ChartTimeWindow,
        forceWeekly: Bool? = nil
    ) -> [WalkingBreakdownBucket] {
        let start = windowStart(for: window, in: buffer)
        let indConfMap = seriesMap(for: .walkIndoorConfirmedKm, in: buffer)
        let indWatchMap = seriesMap(for: .walkIndoorWatchOnlyKm, in: buffer)
        let shortMap = seriesMap(for: .walkShortFocusedKm, in: buffer)
        let sustMap = seriesMap(for: .walkSustainedKm, in: buffer)
        let runMap = seriesMap(for: .runningKm, in: buffer)
        let distMap = seriesMap(for: .distanceKm, in: buffer)
        let rawWalkMap = seriesMap(for: .rawHealthKitWalkKm, in: buffer)

        let allDates = Set(indConfMap.keys)
            .union(indWatchMap.keys)
            .union(shortMap.keys)
            .union(sustMap.keys)
            .union(runMap.keys)
            .filter { $0 >= start }
            .sorted()

        guard !allDates.isEmpty else { return [] }

        let spanDays = daysBetween(allDates.first!, allDates.last!)
        let useWeekly = forceWeekly ?? (window == .oneYear || window == .allTime || spanDays > 100)

        func mondayOfWeek(containing dt: Date) -> Date {
            let wd = calendar.component(.weekday, from: dt)
            let diff = (wd - 2 + 7) % 7
            return addDays(dt, -diff)
        }

        if !useWeekly {
            return allDates.map { dt in
                let ic = indConfMap[dt] ?? 0
                let iw = indWatchMap[dt] ?? 0
                let sf = shortMap[dt] ?? 0
                let sw = sustMap[dt] ?? 0
                let r = runMap[dt] ?? 0
                let realTot = ic + iw + sf + sw + r
                let rawTot = rawWalkMap[dt].map { $0 + r } ?? distMap[dt] ?? realTot
                return WalkingBreakdownBucket(
                    date: dt,
                    indoorConfirmedKm: ic,
                    indoorWatchKm: iw,
                    shortFocusedKm: sf,
                    sustainedWalkKm: sw,
                    runningKm: r,
                    realTotalKm: realTot,
                    rawTotalKm: rawTot
                )
            }
        } else {
            var byWeek: [Date: (ic: Double, iw: Double, sf: Double, sw: Double, r: Double, raw: Double)] = [:]
            for dt in allDates {
                let wk = mondayOfWeek(containing: dt)
                var cur = byWeek[wk] ?? (0, 0, 0, 0, 0, 0)
                let ic = indConfMap[dt] ?? 0
                let iw = indWatchMap[dt] ?? 0
                let sf = shortMap[dt] ?? 0
                let sw = sustMap[dt] ?? 0
                let r = runMap[dt] ?? 0
                cur.ic += ic
                cur.iw += iw
                cur.sf += sf
                cur.sw += sw
                cur.r += r
                cur.raw += (rawWalkMap[dt].map { $0 + r } ?? distMap[dt] ?? (ic + iw + sf + sw + r))
                byWeek[wk] = cur
            }
            return byWeek.keys.sorted().map { wk in
                let c = byWeek[wk]!
                return WalkingBreakdownBucket(
                    date: wk,
                    indoorConfirmedKm: c.ic,
                    indoorWatchKm: c.iw,
                    shortFocusedKm: c.sf,
                    sustainedWalkKm: c.sw,
                    runningKm: c.r,
                    realTotalKm: c.ic + c.iw + c.sf + c.sw + c.r,
                    rawTotalKm: c.raw
                )
            }
        }
    }

    static func weeklyVolumeBuckets(in buffer: RecoveryBuffer, maxWeeks: Int = 26) -> [WeeklyVolumeBucket] {
        let distMap = seriesMap(for: .distanceKm, in: buffer)
        let runMap = seriesMap(for: .runningKm, in: buffer)
        guard let maxDay = distMap.keys.max() ?? runMap.keys.max() else { return [] }

        let surg = startOfDay(buffer.settings.surgeryDate)
        // Anchor weeks on Monday (weekday 2 in Gregorian)
        func mondayOfWeek(containing dt: Date) -> Date {
            let wd = calendar.component(.weekday, from: dt)
            let diff = (wd - 2 + 7) % 7
            return addDays(dt, -diff)
        }

        let latestMonday = mondayOfWeek(containing: maxDay)
        var byWeek: [Date: (dist: Double, run: Double, hasObs: Bool)] = [:]

        for (dt, d) in distMap {
            let wk = mondayOfWeek(containing: dt)
            var cur = byWeek[wk] ?? (0, 0, false)
            cur.dist += d
            cur.hasObs = true
            byWeek[wk] = cur
        }
        for (dt, r) in runMap {
            let wk = mondayOfWeek(containing: dt)
            var cur = byWeek[wk] ?? (0, 0, false)
            cur.run += r
            cur.hasObs = true
            byWeek[wk] = cur
        }

        let oldestAllowed = addDays(latestMonday, -(maxWeeks - 1) * 7)
        let sortedWeeks = byWeek.keys.filter { $0 >= oldestAllowed }.sorted()

        return sortedWeeks.compactMap { wkStart in
            guard let vals = byWeek[wkStart], vals.hasObs else { return nil }
            let runKm = min(vals.run, vals.dist > 0 ? vals.dist : vals.run)
            let totalKm = max(vals.dist, runKm)
            let walkKm = max(0.0, totalKm - runKm)
            let isPost = wkStart >= mondayOfWeek(containing: surg)
            return WeeklyVolumeBucket(
                weekStart: wkStart,
                label: shortLabel(wkStart),
                walkKm: walkKm,
                runKm: runKm,
                totalKm: totalKm,
                isPostOp: isPost
            )
        }
    }

    static func preOpWeeklyMedianKm(buckets: [WeeklyVolumeBucket], surgeryDate: Date) -> Double? {
        let surg = startOfDay(surgeryDate)
        let pre = buckets
            .filter { addDays($0.weekStart, 6) < surg && $0.totalKm > 0 }
            .map(\.totalKm)
            .sorted()
        guard !pre.isEmpty else { return nil }
        let mid = pre.count / 2
        if pre.count % 2 == 0 {
            return (pre[mid - 1] + pre[mid]) / 2.0
        }
        return pre[mid]
    }

    static func wristTempDeltaSeries(in buffer: RecoveryBuffer) -> (map: [Date: Double], baselineAbsC: Double?) {
        let absMap = seriesMap(for: .wristTempC, in: buffer)
        guard let baseAbs = preOpBaseline(for: .wristTempC, in: buffer) else {
            return ([:], nil)
        }
        var delta: [Date: Double] = [:]
        for (dt, v) in absMap {
            delta[dt] = v - baseAbs
        }
        return (delta, baseAbs)
    }

    static func gaitDomain(
        for metric: RecoveryMetricKey,
        in buffer: RecoveryBuffer,
        window: ChartTimeWindow = .sinceSurgery
    ) -> ClosedRange<Double> {
        let fallback: ClosedRange<Double>
        let minSpan: Double
        switch metric {
        case .asymmetryPct:
            fallback = 0...35
            minSpan = 5.0
        case .doubleSupportPct:
            fallback = 24...36
            minSpan = 2.5
        case .walkSpeedKmh:
            fallback = 2.0...5.2
            minSpan = 0.6
        case .stepLengthCm:
            fallback = 48...76
            minSpan = 8.0
        default:
            fallback = 0...100
            minSpan = 10.0
        }

        let displayStart = windowStart(for: window, in: buffer)
        let map = seriesMap(for: metric, in: buffer)
        var vals = map.compactMap { dt, v -> Double? in
            dt >= displayStart ? v : nil
        }
        if let base = preOpBaseline(for: metric, in: buffer) {
            vals.append(base)
        }
        guard let minV = vals.min(), let maxV = vals.max() else {
            return fallback
        }

        let span = max(minSpan, maxV - minV)
        let pad = span * 0.14
        let lo = (metric == .asymmetryPct || metric == .walkSpeedKmh) ? max(0.0, minV - pad) : (minV - pad)
        let hi = maxV + pad
        return lo...hi
    }

    // MARK: - 4-Pillar Composite Recovery Index

    static func computeScorecards(in buffer: RecoveryBuffer) -> (series: [ScorecardSeries], summaries: [PillarSummary]) {
        let idx = bufferIndex(for: buffer)
        indexLock.lock()
        if let cached = idx.scorecards {
            indexLock.unlock()
            return cached
        }
        indexLock.unlock()

        let dates = idx.fullDateRange
        let surg = startOfDay(buffer.settings.surgeryDate)

        let asymMap = seriesMap(for: .asymmetryPct, in: buffer)
        let dsMap = seriesMap(for: .doubleSupportPct, in: buffer)
        let spdMap = seriesMap(for: .walkSpeedKmh, in: buffer)
        let stpMap = seriesMap(for: .stepLengthCm, in: buffer)
        let distMap = seriesMap(for: .distanceKm, in: buffer)
        let slpMap = seriesMap(for: .sleepHours, in: buffer)
        let dlMap = seriesMap(for: .daylightMin, in: buffer)
        let rhrMap = seriesMap(for: .restingHrBpm, in: buffer)
        let hrvMap = seriesMap(for: .hrvSdnnMs, in: buffer)

        let bAsy = preOpBaseline(for: .asymmetryPct, in: buffer)
        let bDs = preOpBaseline(for: .doubleSupportPct, in: buffer)
        let bSpd = preOpBaseline(for: .walkSpeedKmh, in: buffer)
        let bStp = preOpBaseline(for: .stepLengthCm, in: buffer)
        let bDist = preOpBaseline(for: .distanceKm, in: buffer)
        let bSlp = preOpBaseline(for: .sleepHours, in: buffer)
        let bDl = preOpBaseline(for: .daylightMin, in: buffer)
        let bRhr = preOpBaseline(for: .restingHrBpm, in: buffer)
        let bHrv = preOpBaseline(for: .hrvSdnnMs, in: buffer)

        var gaitDaily: [Date: Double] = [:]
        var volDaily: [Date: Double] = [:]
        var rhyDaily: [Date: Double] = [:]
        var physDaily: [Date: Double] = [:]

        let includeLimp = buffer.settings.procedureCategory.includesLimpAsymmetryInScorecard
        let minGaitComponents = includeLimp ? 2 : 1

        for dt in dates {
            var gComps: [Double] = []
            if let v = spdMap[dt], let b = bSpd, b > 0 {
                gComps.append(clamp(v / b * 100.0, 0, 125))
            }
            if let v = stpMap[dt], let b = bStp, b > 0 {
                gComps.append(clamp(v / b * 100.0, 0, 125))
            }
            if includeLimp {
                if let v = dsMap[dt], let b = bDs {
                    gComps.append(clamp(100.0 - (v - b) / 8.0 * 100.0, 0, 110))
                }
                if let v = asymMap[dt], let b = bAsy {
                    gComps.append(clamp(100.0 - max(0.0, v - b) / 30.0 * 100.0, 0, 105))
                }
            }
            if gComps.count >= minGaitComponents {
                gaitDaily[dt] = gComps.reduce(0, +) / Double(gComps.count)
            }

            if let v = distMap[dt], let b = bDist, b > 0 {
                volDaily[dt] = clamp(v / b * 100.0, 0, 130)
            }

            var rComps: [Double] = []
            if let v = slpMap[dt], let b = bSlp, b > 0 {
                rComps.append(clamp(v / b * 100.0, 0, 130))
            }
            if let v = dlMap[dt], let b = bDl, b > 0 {
                rComps.append(clamp(v / b * 100.0, 0, 135))
            }
            if !rComps.isEmpty {
                rhyDaily[dt] = rComps.reduce(0, +) / Double(rComps.count)
            }

            var pComps: [Double] = []
            if let v = hrvMap[dt], let b = bHrv, b > 0 {
                pComps.append(clamp(v / b * 100.0, 0, 125))
            }
            if let v = rhrMap[dt], let b = bRhr {
                let rhrScale = max(10.0, b * 0.22)
                pComps.append(clamp(100.0 - (v - b) / rhrScale * 100.0, 0, 125))
            }
            if !pComps.isEmpty {
                physDaily[dt] = pComps.reduce(0, +) / Double(pComps.count)
            }
        }

        let trGait = splitRollingMean(series: gaitDaily, dates: dates, surgeryDate: surg, window: 4)
        let trVol = trailingMean(series: volDaily, dates: dates, surgeryDate: surg, window: 5)
        let trRhy = trailingMean(series: rhyDaily, dates: dates, surgeryDate: surg, window: 6)
        let trPhys = trailingMean(series: physDaily, dates: dates, surgeryDate: surg, window: 5)

        let series: [ScorecardSeries] = [
            ScorecardSeries(pillar: .rhythm, points: trRhy),
            ScorecardSeries(pillar: .gait, points: trGait),
            ScorecardSeries(pillar: .volume, points: trVol),
            ScorecardSeries(pillar: .physiology, points: trPhys),
        ]

        let latestGait = trGait.last?.value
        let latestVol = trVol.last?.value
        let latestRhy = trRhy.last?.value
        let latestPhys = trPhys.last?.value

        let latestDist7 = recentAverage(series: distMap, days: 7)
        let latestSlp7 = recentAverage(series: slpMap, days: 7)
        let latestRhr5 = recentAverage(series: rhrMap, days: 5)
        let latestHrv5 = recentAverage(series: hrvMap, days: 5)

        let imperial = buffer.settings.usesImperial

        let gaitSub: String = {
            if let spd = recentAverage(series: spdMap, days: 3), let stp = recentAverage(series: stpMap, days: 3) {
                let spdStr = RecoveryMetricKey.walkSpeedKmh.formatDisplay(spd, imperial: imperial)
                let spdUnit = RecoveryMetricKey.walkSpeedKmh.displayUnit(imperial: imperial)
                let stpStr = RecoveryMetricKey.stepLengthCm.formatDisplay(stp, imperial: imperial)
                let stpUnit = RecoveryMetricKey.stepLengthCm.displayUnit(imperial: imperial)
                return "\(spdStr) \(spdUnit) · \(stpStr) \(stpUnit)"
            }
            return includeLimp ? "Speed, step, support, asym" : "Walking speed & step length"
        }()

        let volSub: String = {
            if let d = latestDist7 {
                let distVal = RecoveryMetricKey.distanceKm.displayValue(d, imperial: imperial)
                let distUnit = RecoveryMetricKey.distanceKm.displayUnit(imperial: imperial)
                return "\(String(format: "%.1f", distVal)) \(distUnit)/d (7d avg)"
            }
            return "Daily walking distance"
        }()

        let rhySub: String = {
            if let s = latestSlp7 {
                return "\(String(format: "%.2f", s)) h sleep (7d avg)"
            }
            return "Sleep & daylight"
        }()

        let physSub: String = {
            if let r = latestRhr5, let h = latestHrv5 {
                return "RHR \(String(format: "%.0f", r)) · HRV \(String(format: "%.0f", h)) ms"
            }
            if rhrMap.isEmpty && hrvMap.isEmpty {
                return "Requires Apple Watch"
            }
            return "Resting HR & HRV SDNN"
        }()

        let summaries: [PillarSummary] = [
            PillarSummary(pillar: .gait, currentPct: latestGait, subtitle: gaitSub),
            PillarSummary(pillar: .volume, currentPct: latestVol, subtitle: volSub),
            PillarSummary(pillar: .rhythm, currentPct: latestRhy, subtitle: rhySub),
            PillarSummary(pillar: .physiology, currentPct: latestPhys, subtitle: physSub),
        ]

        let result = (series, summaries)
        indexLock.lock()
        idx.scorecards = result
        indexLock.unlock()
        return result
    }

    static func recentAverage(series: [Date: Double], days: Int) -> Double? {
        let sorted = series.keys.sorted()
        guard let last = sorted.last else { return nil }
        let cutoff = addDays(last, -(days - 1))
        let vals = sorted.filter { $0 >= cutoff }.compactMap { series[$0] }
        guard !vals.isEmpty else { return nil }
        return vals.reduce(0, +) / Double(vals.count)
    }

    static func gaitLatest3Day(for metric: RecoveryMetricKey, in buffer: RecoveryBuffer) -> Double? {
        let dates = dateRange(for: buffer)
        let map = seriesMap(for: metric, in: buffer)
        let tr = splitRollingMean(series: map, dates: dates, surgeryDate: buffer.settings.surgeryDate, window: 3)
        return tr.last?.value
    }

    static func latestSteadiness(in buffer: RecoveryBuffer) -> (date: String, value: Double)? {
        let items = buffer.dailyAggregates
            .filter { $0.metric == .steadinessPct }
            .sorted { $0.date < $1.date }
        guard let last = items.last else { return nil }
        return (last.date, last.value)
    }

    static func makeWatchSnapshot(from buffer: RecoveryBuffer, isSyncDue: Bool) -> WatchRecoverySnapshot {
        let surg = startOfDay(buffer.settings.surgeryDate)
        let now = startOfDay(Date())
        let daysPost = max(0, daysBetween(surg, now))
        let weeksPost = Double(daysPost) / 7.0
        let (_, summaries) = computeScorecards(in: buffer)

        let gaitKeys: [RecoveryMetricKey] = [.asymmetryPct, .doubleSupportPct, .walkSpeedKmh, .stepLengthCm]
        let gaitItems = gaitKeys.map { key in
            WatchMetricItem(
                key: key,
                latestValue: gaitLatest3Day(for: key, in: buffer),
                baselineValue: preOpBaseline(for: key, in: buffer)
            )
        }

        let steadiness = latestSteadiness(in: buffer)
        let recent = Array(buffer.checkIns.sorted { $0.timestamp > $1.timestamp }.prefix(5))

        return WatchRecoverySnapshot(
            procedureName: buffer.settings.procedureName,
            syncedAt: buffer.lastSyncedAt,
            surgeryDateString: yyyyMMdd(surg),
            daysPostOp: daysPost,
            weeksPostOp: (weeksPost * 10).rounded() / 10,
            pillars: summaries.map { WatchPillarItem(pillar: $0.pillar, scorePct: $0.currentPct) },
            gaitMetrics: gaitItems,
            latestSteadinessPct: steadiness?.value,
            latestSteadinessDate: steadiness?.date,
            cadenceLabel: buffer.settings.cadence.shortLabel,
            isSyncDue: isSyncDue,
            recentCheckIns: recent,
            usesImperial: buffer.settings.usesImperial
        )
    }

    static func clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
        max(lo, min(hi, x))
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}

// MARK: - Sample Data Generator (for Simulator & Previews)

extension RecoveryBuffer {
    static func makeSampleData(surgeryDate: Date = RecoveryAnalytics.addDays(Date(), -49)) -> RecoveryBuffer {
        let surg = RecoveryAnalytics.startOfDay(surgeryDate)
        let start = RecoveryAnalytics.addDays(surg, -371) // ~53 pre-op weeks + 7 post-op weeks (~14 months)
        let end = RecoveryAnalytics.addDays(surg, 49)
        let totalDays = RecoveryAnalytics.daysBetween(start, end)

        var aggs: [DailyMetricAggregate] = []

        func noise(_ dayIdx: Int, _ salt: Int, _ amp: Double) -> Double {
            let x = sin(Double(dayIdx * 17 + salt * 31)) * cos(Double(dayIdx * 7 + salt * 13))
            return x * amp
        }

        for i in 0...totalDays {
            let dt = RecoveryAnalytics.addDays(start, i)
            let dStr = RecoveryAnalytics.yyyyMMdd(dt)
            let post = RecoveryAnalytics.daysBetween(surg, dt) // <0 pre-op, >=0 post-op

            let p = max(0.0, Double(post) / 49.0) // 0..1 recovery progress over 7 wks
            let rec = pow(p, 0.72)

            // 1. Gait metrics (absent during acute inpatient days 1..4)
            var emitGait = true
            var asym = 0.0, ds = 0.0, spd = 0.0, stp = 0.0
            if post < 0 {
                asym = max(0.5, 2.0 + noise(i, 1, 1.0))
                ds = 28.0 + noise(i, 2, 0.5)
                spd = 4.50 + noise(i, 3, 0.20)
                stp = 70.0 + noise(i, 4, 2.0)
            } else if post <= 4 {
                if post == 0 {
                    asym = 3.0; ds = 30.0; spd = 3.50; stp = 62.0
                } else {
                    emitGait = false
                }
            } else {
                let t = Double(post - 5) / 44.0
                let smoothT = max(0.0, min(1.0, t))
                asym = max(0.5, 40.0 * exp(-2.5 * smoothT) + 2.0 + noise(i, 1, 4.0 * (1.0 - 0.7 * smoothT)))
                ds = 33.0 - 5.0 * pow(smoothT, 0.75) + noise(i, 2, 0.4)
                spd = 2.00 + 2.50 * pow(smoothT, 0.8) + noise(i, 3, 0.15)
                stp = 45.0 + 25.0 * pow(smoothT, 0.8) + noise(i, 4, 1.5)
            }

            if emitGait {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .asymmetryPct, mean: asym, median: asym * 0.85, minVal: max(0, asym - 3), maxVal: asym + 8, sumVal: nil, count: post < 0 ? 32 : 20))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .doubleSupportPct, mean: ds, median: ds, minVal: ds - 1.2, maxVal: ds + 1.4, sumVal: nil, count: 48))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .walkSpeedKmh, mean: spd, median: spd, minVal: spd - 0.5, maxVal: spd + 0.6, sumVal: nil, count: 52))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .stepLengthCm, mean: stp, median: stp, minVal: stp - 5, maxVal: stp + 5, sumVal: nil, count: 52))
            }

            // CoreMotion 2.2: Steady Walk Cadence & Late-Walk Pace Retention (>=8 min walks)
            if post < 0 || post >= 6 {
                let cadSpm: Double = post < 0
                    ? 100.0 + noise(i, 21, 3.0)
                    : 75.0 + 25.0 * rec + noise(i, 21, 3.0)
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadyCadenceSpm, mean: cadSpm, median: cadSpm, minVal: cadSpm - 6, maxVal: cadSpm + 6, sumVal: nil, count: 8))

                let hasLongWalk = post < 0 ? (i % 2 == 0) : (post >= 12 && i % 2 == 1)
                if hasLongWalk {
                    let fatigueRec = max(0.0, Double(max(0, post - 12)) / 37.0)
                    let retention: Double = post < 0
                        ? min(105.0, 100.0 + noise(i, 22, 3.0))
                        : min(105.0, 85.0 + 13.0 * pow(fatigueRec, 0.7) + noise(i, 22, 3.0))
                    aggs.append(DailyMetricAggregate(date: dStr, metric: .walkPaceRetentionPct, mean: retention, median: retention, minVal: retention - 4, maxVal: retention + 4, sumVal: nil, count: 2))
                }
            }

            // Stairs (gradual post-op ramp starting day 10)
            if post < 0 {
                let sUp = 0.30 + noise(i, 11, 0.03)
                let sDn = 0.35 + noise(i, 12, 0.03)
                aggs.append(DailyMetricAggregate(date: dStr, metric: .stairAscentMs, mean: sUp, median: sUp, minVal: sUp - 0.03, maxVal: sUp + 0.03, sumVal: nil, count: 4))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .stairDescentMs, mean: sDn, median: sDn, minVal: sDn - 0.03, maxVal: sDn + 0.03, sumVal: nil, count: 4))
            } else if post >= 10 {
                let st = Double(post - 10) / 39.0
                let sUp = 0.15 + 0.14 * pow(st, 0.85) + noise(i, 11, 0.02)
                let sDn = 0.18 + 0.15 * pow(st, 0.85) + noise(i, 12, 0.02)
                aggs.append(DailyMetricAggregate(date: dStr, metric: .stairAscentMs, mean: sUp, median: sUp, minVal: sUp - 0.02, maxVal: sUp + 0.02, sumVal: nil, count: 3))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .stairDescentMs, mean: sDn, median: sDn, minVal: sDn - 0.02, maxVal: sDn + 0.02, sumVal: nil, count: 3))
            }

            // 2. Volume & Walking Breakdown (10-min density decomposition + stride audit)
            let isRunDay = (post < -28) && (i % 4 == 1)
            let runDist = isRunDay ? max(3.0, 5.0 + noise(i, 13, 1.0)) : 0.0
            let walkDist: Double = post < 0
                ? max(3.0, 6.0 + noise(i, 5, 1.5))
                : max(0.3, 0.5 + 5.5 * rec + noise(i, 5, 1.0))

            // Decompose walking into sustained outdoor, short focused errands, and indoor (confirmed vs Watch-only)
            let focusedShare: Double = post < 0 ? 0.60 : (0.15 + 0.45 * rec)
            let focusedKm = walkDist * focusedShare
            let sustainedKm = focusedKm * 0.72
            let shortFocusedKm = focusedKm * 0.28
            let indoorTotKm = max(0.2, walkDist - focusedKm)
            let indoorConfirmedKm = indoorTotKm * 0.70
            let indoorWatchKm = indoorTotKm * 0.30

            // Simulate Watch hardware stride shift 28 days pre-op (75 cm -> 60 cm) while iPhone stays ~70 cm
            let watchStrideCm = (post < -28) ? (75.0 + noise(i, 17, 1.5)) : (60.0 + 3.0 * rec + noise(i, 17, 1.5))
            let iphoneStrideCm = 70.0 + noise(i, 18, 1.5)
            let rawWalkKm = max(0.2, (sustainedKm + shortFocusedKm) * (watchStrideCm / 72.0) + (indoorConfirmedKm + indoorWatchKm) * (watchStrideCm / 58.0))

            let dist = walkDist + runDist
            let stepCount = dist * 1400.0
            let exMin: Double = post < 0
                ? max(10.0, 35.0 + (isRunDay ? 25.0 : 0.0) + noise(i, 14, 8.0))
                : max(0.0, 5.0 + 30.0 * rec + noise(i, 14, 7.0))

            aggs.append(DailyMetricAggregate(date: dStr, metric: .distanceKm, mean: dist, median: dist, minVal: nil, maxVal: nil, sumVal: dist, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .steps, mean: stepCount, median: stepCount, minVal: nil, maxVal: nil, sumVal: stepCount, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .walkSustainedKm, mean: sustainedKm, median: sustainedKm, minVal: nil, maxVal: nil, sumVal: sustainedKm, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .walkShortFocusedKm, mean: shortFocusedKm, median: shortFocusedKm, minVal: nil, maxVal: nil, sumVal: shortFocusedKm, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .walkIndoorConfirmedKm, mean: indoorConfirmedKm, median: indoorConfirmedKm, minVal: nil, maxVal: nil, sumVal: indoorConfirmedKm, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .walkIndoorWatchOnlyKm, mean: indoorWatchKm, median: indoorWatchKm, minVal: nil, maxVal: nil, sumVal: indoorWatchKm, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .rawHealthKitWalkKm, mean: rawWalkKm, median: rawWalkKm, minVal: nil, maxVal: nil, sumVal: rawWalkKm, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .watchImpliedStrideCm, mean: watchStrideCm, median: watchStrideCm, minVal: nil, maxVal: nil, sumVal: nil, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .iphoneImpliedStrideCm, mean: iphoneStrideCm, median: iphoneStrideCm, minVal: nil, maxVal: nil, sumVal: nil, count: 1))
            if runDist > 0 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .runningKm, mean: runDist, median: runDist, minVal: nil, maxVal: nil, sumVal: runDist, count: 1))
            }
            if exMin >= 1.0 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .exerciseMin, mean: exMin, median: exMin, minVal: nil, maxVal: nil, sumVal: exMin, count: 1))
            }

            // CoreMotion 2.3: Daytime Mobilization Hours (08:00-21:00) & Longest Sitting Streak (min)
            let activeHrs: Double = post < 0
                ? max(7.0, min(13.0, (11.0 + noise(i, 23, 1.4)).rounded()))
                : max(2.0, min(13.0, (4.0 + 6.2 * rec + noise(i, 23, 1.2)).rounded()))
            let sitStreakMin: Double = post < 0
                ? max(45.0, ((80.0 + noise(i, 24, 18.0)) / 15.0).rounded() * 15.0)
                : max(45.0, ((210.0 - 125.0 * rec + noise(i, 24, 22.0)) / 15.0).rounded() * 15.0)
            aggs.append(DailyMetricAggregate(date: dStr, metric: .activeWakingHours, mean: activeHrs, median: activeHrs, minVal: activeHrs, maxVal: activeHrs, sumVal: activeHrs, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .maxSedentaryStreakMin, mean: sitStreakMin, median: sitStreakMin, minVal: sitStreakMin, maxVal: sitStreakMin, sumVal: nil, count: 1))

            // 3. Physiology & Cardio
            let rhr: Double = post < 0
                ? 62.0 + noise(i, 6, 1.5)
                : 62.0 + 10.0 * exp(-2.0 * p) + 2.0 * (1.0 - p) + noise(i, 6, 1.5)
            let walkHr: Double = post < 0
                ? 100.0 + noise(i, 15, 4.0)
                : 100.0 + 12.0 * exp(-1.8 * p) + 4.0 * (1.0 - p) + noise(i, 15, 3.5)
            let hrv: Double = post < 0
                ? 55.0 + noise(i, 7, 5.0)
                : 55.0 - 18.0 * exp(-2.2 * p) - 5.0 * (1.0 - p) + noise(i, 7, 4.0)
            let wt: Double = post < 0
                ? 36.5 + noise(i, 8, 0.15)
                : 36.5 + 1.0 * exp(-5.0 * p) + noise(i, 8, 0.15)
            aggs.append(DailyMetricAggregate(date: dStr, metric: .restingHrBpm, mean: rhr, median: rhr, minVal: rhr - 2, maxVal: rhr + 2, sumVal: nil, count: 1))
            if post < 0 || post >= 5 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .walkingHrBpm, mean: walkHr, median: walkHr, minVal: walkHr - 4, maxVal: walkHr + 4, sumVal: nil, count: 1))
            }
            aggs.append(DailyMetricAggregate(date: dStr, metric: .hrvSdnnMs, mean: hrv, median: hrv, minVal: hrv - 10, maxVal: hrv + 12, sumVal: nil, count: 6))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .wristTempC, mean: wt, median: wt, minVal: wt, maxVal: wt, sumVal: nil, count: 1))

            if (post < -20 && i % 5 == 0) || (post >= 14 && i % 4 == 0) {
                let vo2 = post < 0 ? (42.0 + noise(i, 16, 0.6)) : (37.0 + 4.0 * rec + noise(i, 16, 0.5))
                aggs.append(DailyMetricAggregate(date: dStr, metric: .vo2Max, mean: vo2, median: vo2, minVal: vo2, maxVal: vo2, sumVal: nil, count: 1))
            }

            // 4. Rhythm
            let slp: Double = post < 0
                ? 7.0 + noise(i, 9, 0.5)
                : 7.2 + 0.3 * sin(p * .pi) + noise(i, 9, 0.5)
            let dl: Double = post < 0
                ? 90.0 + noise(i, 10, 30.0)
                : max(15.0, 20.0 + 80.0 * rec + noise(i, 10, 25.0))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .sleepHours, mean: slp, median: slp, minVal: nil, maxVal: nil, sumVal: slp, count: 1))
            aggs.append(DailyMetricAggregate(date: dStr, metric: .daylightMin, mean: dl, median: dl, minVal: nil, maxVal: nil, sumVal: dl, count: 1))

            // Weekly walking steadiness
            if post == -35 || post == -21 || post == -14 || post == -7 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadinessPct, mean: 90.0, median: 90.0, minVal: 90.0, maxVal: 90.0, sumVal: nil, count: 1))
            } else if post == 21 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadinessPct, mean: 60.0, median: 60.0, minVal: 60.0, maxVal: 60.0, sumVal: nil, count: 1))
            } else if post == 28 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadinessPct, mean: 68.0, median: 68.0, minVal: 68.0, maxVal: 68.0, sumVal: nil, count: 1))
            } else if post == 35 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadinessPct, mean: 76.0, median: 76.0, minVal: 76.0, maxVal: 76.0, sumVal: nil, count: 1))
            } else if post == 42 {
                aggs.append(DailyMetricAggregate(date: dStr, metric: .steadinessPct, mean: 84.0, median: 84.0, minVal: 84.0, maxVal: 84.0, sumVal: nil, count: 1))
            }
        }

        let checkIns = [
            CheckInEntry(timestamp: RecoveryAnalytics.addDays(surg, 7), painScore: 6, milestone: "PT Session", note: "Initial range-of-motion exercises", source: "iPhone"),
            CheckInEntry(timestamp: RecoveryAnalytics.addDays(surg, 21), painScore: 3, milestone: "Long Walk", note: "Walked around the neighborhood", source: "Apple Watch"),
            CheckInEntry(timestamp: RecoveryAnalytics.addDays(surg, 35), painScore: 2, milestone: "Stairs", note: "Comfortable with a full flight of stairs", source: "iPhone"),
            CheckInEntry(timestamp: RecoveryAnalytics.addDays(surg, 45), painScore: 1, milestone: "Great Day", note: "Minimal soreness after daily activity", source: "iPhone"),
        ]

        var settings = RecoverySettings.default
        settings.surgeryDate = surg
        settings.procedureName = "Knee / ACL Recovery"
        settings.bodySide = "N/A"
        settings.hasConfiguredProfile = true
        let defCal = CalibrationProfile.standardDefault
        settings.calibration = CalibrationProfile(
            source: .coreMotionAndHealthKit,
            calibratedAt: Date(),
            sustainedStrideM: defCal.sustainedStrideM,
            shortWalkStrideM: defCal.shortWalkStrideM,
            indoorStrideM: defCal.indoorStrideM,
            watchIndoorDiscount: defCal.watchIndoorDiscount,
            naturalCadenceSpm: defCal.naturalCadenceSpm,
            sustainedSteps10Min: defCal.sustainedSteps10Min,
            shortSteps10Min: defCal.shortSteps10Min
        )

        return RecoveryBuffer(
            schemaVersion: currentSchemaVersion,
            settings: settings,
            lastSyncedAt: Date(),
            dailyAggregates: aggs,
            checkIns: checkIns
        )
    }
}
