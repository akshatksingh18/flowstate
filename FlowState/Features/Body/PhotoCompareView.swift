import SwiftUI

/// Two progress photos side by side: a before and an after date and one pose, each with the
/// 7-day mean weight on its day.
struct PhotoCompareView: View {
    /// Oldest first.
    let photos: [ProgressPhoto]
    let readings: [WeightReading]
    /// The unit chosen in Settings; nil uses the latest weigh-in's.
    var unit: MassUnit?

    @State private var pose: PhotoPose = .front
    @State private var before: Day?
    @State private var after: Day?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Panel(footer: readings.isEmpty ? nil : "Weight is your 7-day average on that day.") {
                    HStack(alignment: .top, spacing: 8) {
                        side(before)
                        side(after)
                    }
                    Picker("Pose", selection: $pose) {
                        ForEach(PhotoPose.allCases, id: \.self) { Text($0.name).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.top, 12)
                }

                Panel("Dates", flush: true) {
                    datePicker("Before", $before)
                    Rectangle().fill(Theme.line).frame(height: 1)
                    datePicker("After", $after)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 24)
        }
        .tabPage()
        .navigationTitle("Compare")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: pickDefaults)
        .onChange(of: pose) { pickDefaults() }
    }

    /// The days with a photo of the pose, newest first.
    private var days: [Day] {
        Array(Set(photos.filter { $0.pose == pose }.map(\.day))).sorted(by: >)
    }

    /// The oldest and newest days with this pose, unless the picked ones still have it.
    private func pickDefaults() {
        if before.map({ !days.contains($0) }) ?? true { before = days.last }
        if after.map({ !days.contains($0) }) ?? true { after = days.first }
    }

    private func side(_ day: Day?) -> some View {
        let photo = day.flatMap { day in photos.filter { $0.pose == pose && $0.day == day }.max { $0.takenAt < $1.takenAt } }
        return VStack(spacing: 6) {
            Group {
                if let photo {
                    PhotoThumbnail(photo: photo, maxPixels: 1200)
                } else {
                    RoundedRectangle(cornerRadius: 10).fill(Theme.surfaceHigh)
                        .overlay(Text("No \(pose.rawValue) photo").font(.caption).foregroundStyle(Theme.text2))
                }
            }
            .aspectRatio(3 / 4, contentMode: .fit)
            Text(caption(day)).font(Theme.font(12.5)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func caption(_ day: Day?) -> String {
        guard let day else { return "—" }
        let date = Format.shortDate(day)
        guard let mean = BodyProgress.sevenDayMean(readings, endingOn: day)?.kilograms else { return date }
        let unit = BodyProgress.displayUnit(readings, preferred: self.unit)
        return "\(date) · \(BodyModel.weight(mean, unit)) \(unit.rawValue)"
    }

    private func datePicker(_ title: String, _ selection: Binding<Day?>) -> some View {
        HStack {
            Text(title).font(Theme.font(15))
            Spacer()
            Picker(title, selection: selection) {
                ForEach(days, id: \.self) { Text(Format.shortDate($0)).tag(Optional($0)) }
            }
            .pickerStyle(.menu)
            .tint(Theme.text)
        }
        .frame(minHeight: 44)
    }
}
