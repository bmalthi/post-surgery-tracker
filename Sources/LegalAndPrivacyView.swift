import SwiftUI

struct LegalAndPrivacySheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Informational Wellness Tool Only", systemImage: "cross.case")
                        .font(.subheadline.bold())
                        .foregroundStyle(RecoveryPillar.physiology.accentColor)

                    Text("PostSurgery displays personal mobility, gait, and physiological metrics already recorded on your iPhone and Apple Watch. It is not a medical device, does not diagnose, treat, cure, or prevent any disease or injury, and does not provide clinical advice.")
                        .font(.footnote)

                    Text("Always follow your surgeon's and physical therapist's specific weight-bearing, range-of-motion, and activity restrictions—even when wellness trends appear recovered. Seek immediate medical attention if you develop acute or worsening pain, fever, redness, wound drainage, calf swelling, or shortness of breath.")
                        .font(.footnote)
                } header: {
                    Text("Medical & Rehabilitation Disclaimer")
                }

                Section {
                    Text("• Four-Pillar Recovery Sequence indexes gait, volume, sleep/daylight, and HR/HRV relative to your own pre-surgery baseline (100%).")
                        .font(.footnote)
                    Text("• Walking Breakdown classifies 10-minute step-density bouts calibrated automatically from your own 7-day CoreMotion stride and pre-op Apple Health step length.")
                        .font(.footnote)
                    Text("• Late-Walk Pace Retention compares cadence in the final third vs. first half of continuous walks (≥8 min).")
                        .font(.footnote)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Published Sources & Methodology")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)
                        Text("1. Apple Inc., \"Measuring Walking Quality Through iPhone Mobility Metrics\" (2022).")
                        Text("2. Studenski S. et al., \"Gait Speed and Survival in Older Adults,\" JAMA 305(1):50–58 (2011).")
                        Text("3. Perry J. & Burnfield J.M., \"Gait Analysis: Normal and Pathological Function,\" 2nd ed. (2010).")
                        Text("4. Shaffer F. & Ginsberg J.P., \"An Overview of Heart Rate Variability Metrics and Norms,\" Front. Public Health 5:258 (2017).")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                } header: {
                    Text("Methodology & References")
                }

                Section {
                    Label("100% On-Device Encrypted Storage", systemImage: "lock.shield")
                        .font(.subheadline.bold())
                        .foregroundStyle(.green)

                    Text("All buffered health aggregates, calibration constants, pain scores, and milestone notes live exclusively inside PostSurgery's local sandboxed storage protected by iOS file-level encryption.")
                        .font(.footnote)

                    Text("PostSurgery uses zero cloud sync, zero user accounts, zero third-party analytics or ad SDKs, and makes zero network requests. HealthKit and CoreMotion are read-only and stay on your device unless you explicitly share a chart or export file via iOS Share Sheet. Backup & Restore JSON files are unencrypted user-initiated files stored only where you choose.")
                        .font(.footnote)
                } header: {
                    Text("Privacy Policy")
                }
            }
            .navigationTitle("Disclaimer & Privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
