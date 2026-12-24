import Charts
import SwiftUI

/// The Body tab: the weight's 7-day average and trend against the body goal, the 12-week chart,
/// weekly change, tape measurements, progress photos, and the scale against the food log.
struct BodyView: View {
    private struct Reload: Equatable {
        let revision: Int
        let writes: Int
    }

    private enum Page: Hashable { case weighIns, measurements, comparePhotos }

    private enum Sheet: String, Identifiable {
        case weigh, tape, camera, goal
        var id: String { rawValue }
    }

    let sync: HealthSync
    let data: ScreenData
    @Binding var path: NavigationPath

    private typealias Section = Preferences.BodyStart
    @State private var opened = false
    @State private var section: Section = ["waist-how", "measures"].contains(DemoMode.page ?? "") ? .measures
        : DemoMode.page == "photos" ? .photos : .weight
    @Environment(\.tabStarts) private var starts
    @State private var comparing = DemoMode.page == "compare-progress"
    @State private var sessions: [LiftWorkout] = []
    @State private var records: ScreenData.BodyRecords?
    @State private var model: BodyModel?
    @State private var bodyFat: BodyFat.Trend?
    @State private var bloodPressure: BloodPressure.Summary?
    @State private var sheet: Sheet?
    @State private var deletingPhoto: ProgressPhoto?
    /// Whether the measurements that didn't move are listed.
    @State private var showsUnchanged = false
    @State private var showsOlderPhotos = false
    /// Where a finger is on the weight chart.
    @State private var chosenDate: Date?
    @State private var explainsWaist = false
    @State private var explainsCut = DemoMode.page == "cut-how"

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if data.preferences.gentle {
                        Text("Body").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
                        NotePanel(data: data, day: Day(.now), category: .memory)
                        NotesLink(data: data)
                        Text("Strength").font(.headline)
                        strength
                        if let bloodPressure { BloodPressurePanel(summary: bloodPressure) }
                    } else if let model, let records { content(model, records) } else { ProgressView().frame(maxWidth: .infinity).padding(.top, 80) }
                    if let error = data.error { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 24)
            }
            .tabPage()
            .scrolledTitle("Body")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { QuickLog(data: data, sync: sync) } }
            .onAppear {
                guard !opened else { return }
                opened = true
                if !["measures", "waist-how", "photos"].contains(DemoMode.page ?? "") {
                    section = data.preferences.initialBodyView
                }
            }
            .onChange(of: data.preferences.quiet) { section = data.preferences.initialBodyView }
            .onChange(of: starts) { section = data.preferences.initialBodyView }
            .onChange(of: LaunchRequest.shared.onScreen, initial: true) {
                guard LaunchRequest.shared.onScreen == .weight else { return }
                LaunchRequest.shared.onScreen = nil
                section = .weight
                sheet = .weigh
            }
            .refreshable { await sync.sync(reason: "pulled to refresh") }
            .toolbar {
                if !data.preferences.gentle {
                    ToolbarItem(placement: .topBarTrailing) { Button("Goal") { sheet = .goal } }
                }
            }
            .task(id: Reload(revision: sync.revision, writes: data.revision)) {
                let today = Day(.now)
                let loaded = data.body(on: today, profile: sync.profile, history: sync.history)
                sessions = data.lifts().finished
                records = loaded
                model = BodyModel.make(loaded, today: today, weekday: data.preferences.weekday, unit: data.preferences.massUnit,
                                       length: data.preferences.length, units: data.preferences.units,
                                       height: sync.profile.heightCentimeters)
                if DemoMode.page == "waist-how", model?.waistToHeight != nil { explainsWaist = true }
                bodyFat = await readBodyFat(today)
                bloodPressure = await readBloodPressure(today)
            }
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .weighIns: WeighInsView(data: data)
                case .measurements: MeasurementSessionsView(data: data)
                case .comparePhotos:
                    PhotoCompareView(photos: records?.photos ?? [], readings: data.preferences.quiet ? [] : (records?.readings ?? []), unit: data.preferences.massUnit)
                }
            }
            .demoPage("weigh-ins") { WeighInsView(data: data) }
            .sheet(isPresented: $comparing) {
                if let records, let model {
                    ProgressComparison(model: model, records: records, sessions: sessions, quiet: data.preferences.quiet)
                }
            }
            .sheet(item: $sheet) { which in
                switch which {
                case .weigh:
                    WeighInView(data: data, last: data.preferences.quiet ? nil : (records?.readings ?? data.weighIns()).max { $0.measuredAt < $1.measuredAt }) { sheet = nil }
                        .presentationDetents([.medium, .large])
                case .tape:
                    NavigationStack { MeasurementsView(data: data, sessions: records?.measurements ?? []) { sheet = nil } }
                case .camera:
                    ProgressCameraView(data: data, photos: records?.photos ?? []) { sheet = nil }
                case .goal:
                    NavigationStack {
                        BodyGoalView(data: data, records: records ?? .empty) { sheet = nil }
                    }
                }
            }
            .sheet(isPresented: $explainsCut) { HowSheet(how: .cutCheck) }
            .sheet(isPresented: $explainsWaist) {
                if let ratio = model?.waistToHeight { HowSheet(how: .waistToHeight(ratio)) }
            }
            .confirmationDialog("Delete this photo?", isPresented: Binding(get: { deletingPhoto != nil }, set: { if !$0 { deletingPhoto = nil } }),
                                titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let photo = deletingPhoto { data.deletePhoto(photo.id) }
                    deletingPhoto = nil
                }
            } message: {
                Text("FlowState has the only copy, so it can't be brought back.")
            }
        }
    }

    /// Other apps' body fat from Apple Health, as a trend; a failed read is reported.
    private func readBodyFat(_ today: Day) async -> BodyFat.Trend? {
        guard !DemoMode.isOn else { return BodyFat.trend(DemoData.bodyFat(today: today), today: today) }
        let since = today.adding(days: -BodyFat.window, calendar: .current).start(calendar: .current)
        do {
            return BodyFat.trend(try await HealthReader.otherBodyFat(since: since), today: today)
        } catch {
            if !HealthProblem.isUnconnected(error) { data.report("Reading body fat failed: \(HealthProblem.words(error))") }
            return nil
        }
    }

    /// A cuff's readings from Apple Health over 4 weeks; a failed read is reported.
    private func readBloodPressure(_ today: Day) async -> BloodPressure.Summary? {
        guard !DemoMode.isOn else { return BloodPressure.summary(DemoData.bloodPressure(today: today), today: today) }
        let since = today.adding(days: -BloodPressure.window, calendar: .current).start(calendar: .current)
        do {
            return BloodPressure.summary(try await HealthReader.bloodPressure(since: since), today: today)
        } catch {
            if !HealthProblem.isUnconnected(error) { data.report("Reading blood pressure failed: \(HealthProblem.words(error))") }
            return nil
        }
    }

    @ViewBuilder
    private func content(_ model: BodyModel, _ records: ScreenData.BodyRecords) -> some View {
        let quiet = data.preferences.quiet
        HStack {
            Text("Body").font(Theme.display(34)).accessibilityAddTraits(.isHeader)
            Spacer()
            Button(quiet ? "Quiet on" : "Quiet mode", systemImage: "moon") {
                data.setPreferences { $0.setQuiet(!quiet) }
            }.font(.subheadline)
        }
        HStack {
            Text("Progress").font(.subheadline).foregroundStyle(Theme.text2)
            Spacer()
            let visible = quiet && section == .weight ? Section.strength : section
            if visible == (data.preferences.bodyStart ?? .weight) {
                Label("Default", systemImage: "pin.fill").font(.caption).foregroundStyle(Theme.text2)
            } else if !quiet || visible != .photos {
                Button("Open here first", systemImage: "pin") { data.setPreferences { $0.bodyStart = visible } }
                    .font(.subheadline)
            }
        }
        Picker("Body view", selection: Binding(get: { quiet && section == .weight ? Section.strength : section }, set: { section = $0 })) {
            ForEach(Section.allCases.filter { !quiet || $0 != .weight }, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented)
        switch quiet && section == .weight ? Section.strength : section {
        case .weight: weight(model, records)
        case .strength:
            compareButton("Compare progress")
            strength
            if quiet {
                Button { sheet = .weigh } label: { Text("Enter weight").frame(minHeight: 44).contentShape(Rectangle()) }
            }
        case .measures:
            measurements(model)
            if !records.measurements.isEmpty { allRow("All measurements", records.measurements.count, .measurements) }
            if let bodyFat {
                Panel("Body fat", trailing: bodyFat.source, footer: BodyHeading.bodyFatLimit) {
                    Text(BodyHeading.bodyFat(bodyFat)).font(Theme.font(15)).foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if let bloodPressure { BloodPressurePanel(summary: bloodPressure) }
        case .photos: photos(model, records)
        }
        Panel(flush: true) { BodyStartPicker(data: data) }
        HowLink(how: .body(units: data.preferences.units))
    }

    @ViewBuilder private var strength: some View {
        let trends = StrengthTrend.compute(sessions, now: DemoMode.now)
        if trends.isEmpty { Text("A strength trend needs four sessions over at least three weeks.").foregroundStyle(Theme.text2) }
        ForEach(trends) { trend in
            RowView(item: RowItem(trend.exercise.name, sub: LiftText.strength(trend)))
        }
    }

    private func compareButton(_ title: String) -> some View {
        Button { comparing = true } label: {
            Label(title, systemImage: "chart.line.uptrend.xyaxis").frame(minHeight: 44).contentShape(Rectangle())
        }
    }

    /// Opens every entry of a kind, with how many there are.
    private func allRow(_ title: String, _ count: Int, _ page: Page) -> some View {
        NavigationLink(value: page) {
            HStack {
                Text(title).font(Theme.font(15))
                Spacer()
                Text("\(count)").font(Theme.number(14, weight: .regular)).foregroundStyle(Theme.text2)
                Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
            }
            .padding(.top, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func weight(_ model: BodyModel, _ records: ScreenData.BodyRecords) -> some View {
        if let hero = model.hero {
            Poster(family: .body, symbol: "figure") { heroCard(hero, model) }
            if !hero.detail.isEmpty {
                Text(hero.detail).font(Theme.font(15)).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
            }
        } else {
            VStack(spacing: 14) {
                Image(systemName: "scalemass").font(.system(size: 60, weight: .light)).foregroundStyle(Theme.body)
                Text("Your weight trend").font(Theme.font(26, weight: .medium))
                Text("Weigh in to start tracking your 7-day average.").foregroundStyle(Theme.text2)
            }.frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.vertical, 40)
            weighButton("Log your first weigh-in")
        }
        compareButton("Compare strength, measurements and photos")
        if let cut = model.cut { NoteRow(title: cut.title, sub: cut.sub) { explainsCut = true } }
        if !records.readings.isEmpty {
            allRow("All weigh-ins", records.readings.count, .weighIns)
        }
        DetailSection("Weekly change & food log", symbol: "chart.bar", expanded: DemoMode.page == "weekly-change") {
            if !model.weeks.isEmpty {
                Panel("Weekly change", trailing: model.unit.rawValue, footer: model.weeksFooter) { weeklyChart(model) }
            }
            Panel("Does your food log match the scale?", flush: !model.scale.isEmpty) {
                if model.scale.isEmpty {
                    Text("Log food on seven days and this compares what you ate with what the scale says.").font(Theme.font(14)).foregroundStyle(Theme.text2)
                }
                ForEach(model.scale.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                    RowView(item: RowItem(model.scale[index].label, sub: model.scale[index].sub, value: model.scale[index].value))
                }
            }
        }
    }

    @ViewBuilder
    private func heroCard(_ hero: BodyModel.Hero, _ model: BodyModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(hero.caption).font(Theme.font(15)).foregroundStyle(Theme.text2)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(hero.value).font(Theme.number(56, weight: .medium))
                    Text(model.unit.rawValue).font(Theme.font(20)).foregroundStyle(Theme.text2)
                }
                Text(hero.trend).font(Theme.font(16, weight: .medium)).foregroundStyle(Theme.body)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !model.dots.isEmpty {
                // One weigh-in is a dot in an empty box: the chart starts at the second.
                if model.dots.count >= 2 { weightChart(model) }
                SourceLink {
                    NumberSource(title: "Weight trend", kind: "Calculated",
                                 explanation: "The line averages weigh-ins over seven days. Coverage counts days with actual weigh-ins in this chart, including today.",
                                 coverage: SourceCoverage(end: Day(.now), days: 84, values: model.dots.map(\.day)))
                }
                if model.dots.count >= 2 {
                    Text(model.target.isEmpty ? "12 weeks  ·  7-day average" : "12 weeks  ·  7-day average  ·  Dashed goal")
                        .font(.caption).foregroundStyle(Theme.text2)
                }
            }
            weighButton("Log weight")
        }
    }

    private func weighButton(_ title: String) -> some View {
        Button { sheet = .weigh } label: {
            Label(title, systemImage: "plus")
                .font(Theme.font(16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(Theme.page)
                .background(Capsule().fill(Theme.body))
        }.buttonStyle(.plain)
    }

    /// The 7-day average nearest the finger.
    private func chosenWeight(_ model: BodyModel) -> BodyModel.Point? {
        guard let chosenDate else { return nil }
        return ChartReading.nearest(model.mean, to: chosenDate.timeIntervalSinceReferenceDate) {
            $0.day.start().timeIntervalSinceReferenceDate
        }.map { model.mean[$0] }
    }

    private func weightChart(_ model: BodyModel) -> some View {
        let calendar = Calendar.current
        return Chart {
            ForEach(model.dots, id: \.day) { point in
                PointMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Weight", point.value))
                    .symbolSize(14)
                    .foregroundStyle(Theme.text2.opacity(0.55))
            }
            ForEach(model.mean, id: \.day) { point in
                LineMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Mean", point.value), series: .value("Line", "mean"))
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 3))
                    .foregroundStyle(Theme.body)
            }
            ForEach(model.target, id: \.day) { point in
                LineMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Goal", point.value), series: .value("Line", "goal"))
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    .foregroundStyle(Theme.text2)
            }
            if let point = chosenWeight(model) {
                PointMark(x: .value("Day", point.day.start(calendar: calendar)), y: .value("Mean", point.value))
                    .symbolSize(50)
                    .foregroundStyle(Theme.body)
                readingRule(x: point.day.start(calendar: calendar),
                            ChartBubble(value: Format.number(point.value, digits: 1), unit: model.unit.rawValue, when: Format.shortDate(point.day)))
            }
        }
        .chartXSelection(value: $chosenDate)
        .sensoryFeedback(.selection, trigger: chosenWeight(model)?.day)
        .chartYScale(domain: .automatic(includesZero: false))
        .chartXScale(range: .plotDimension(endPadding: lastLabelRoom))
        .chartXAxis {
            AxisMarks(preset: .aligned, values: .stride(by: .day, count: model.dateStride)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
                AxisValueLabel(format: .dateTime.month(.abbreviated).day()).foregroundStyle(Theme.text2)
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 136)
        .dynamicTypeSize(...TextSize.largestInCharts)
    }

    private func weeklyChart(_ model: BodyModel) -> some View {
        let labelled = sparseIndices(model.weeks.count, every: 3).map { model.weeks[$0].label }
        return Chart(model.weeks, id: \.start) { week in
            BarMark(x: .value("Week", week.label), y: .value("Change", week.change), width: .ratio(0.6))
                .cornerRadius(2)
                .foregroundStyle(week.onTarget ? Theme.body : Theme.text2.opacity(0.6))
            RuleMark(y: .value("Zero", 0)).foregroundStyle(Theme.line)
        }
        .chartXAxis {
            // Every third week only, checked in the label too, so twelve dates never run together.
            AxisMarks(values: labelled) { value in
                AxisValueLabel(collisionResolution: .disabled) {
                    if let label = value.as(String.self), labelled.contains(label) {
                        Text(label).font(.system(size: 11)).foregroundStyle(Theme.text2).fixedSize()
                    }
                }
            }
        }
        .chartYAxis { valueAxis() }
        .frame(height: 110)
        .dynamicTypeSize(...TextSize.largestInCharts)
    }

    private func measurements(_ model: BodyModel) -> some View {
        Panel("Measurements", trailing: model.tapeDay, flush: true) {
            if model.sites.isEmpty {
                RowView(item: RowItem("No measurements yet", sub: "Waist, chest, arms and more. Fill in only the ones you want."))
            }
            if let ratio = model.waistToHeight {
                Button { explainsWaist = true } label: {
                    HStack(spacing: 12) {
                        RowView(item: RowItem("Waist to height", sub: ratio.sub, value: ratio.value,
                                              viz: ratio.trend.count >= 2 ? AnyView(Sparkline(values: ratio.trend, color: Theme.body, width: 60, height: 22)) : nil))
                        Image(systemName: "chevron.right").font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Explains it")
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            ForEach(model.shownSites, id: \.site) { site in siteRow(site, model) }
            if !model.unchanged.isEmpty {
                Button { showsUnchanged.toggle() } label: {
                    HStack(spacing: 12) {
                        RowView(item: RowItem("No change: \(model.unchanged.count)", sub: model.unchangedNames))
                        Image(systemName: showsUnchanged ? "chevron.up" : "chevron.down")
                            .font(Theme.font(13, weight: .semibold)).foregroundStyle(Theme.text2)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(showsUnchanged ? "Hides them" : "Shows them")
                Rectangle().fill(Theme.line).frame(height: 1)
                if showsUnchanged {
                    ForEach(model.unchanged, id: \.site) { site in siteRow(site, model) }
                }
            }
            Button { sheet = .tape } label: {
                Label("Add measurements", systemImage: "ruler").font(Theme.font(15, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.body)
        }
    }

    @ViewBuilder
    private func siteRow(_ site: BodyModel.Site, _ model: BodyModel) -> some View {
        RowView(item: RowItem(site.site.name, sub: site.sub, value: site.value, unit: model.length.rawValue,
                              viz: site.trend.count >= 2 ? AnyView(Sparkline(values: site.trend, color: Theme.body, width: 60, height: 22)) : nil))
        Rectangle().fill(Theme.line).frame(height: 1)
    }

    private func photos(_ model: BodyModel, _ records: ScreenData.BodyRecords) -> some View {
        Panel("Progress photos",
              footer: model.photoSets.isEmpty ? "Only FlowState keeps them; they never go to your photo library."
                  : "Only FlowState keeps them; they never go to your photo library. Hold a photo to delete it.") {
            if model.photoSets.isEmpty {
                Text("Take front, side and back. Next time, your last photo shows faintly so you can line up the same way.")
                    .font(Theme.font(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }
            // The newest two days, until the older ones are asked for.
            ForEach(showsOlderPhotos ? model.photoSets : Array(model.photoSets.prefix(2)), id: \.day) { set in
                Text(set.label).font(.caption).foregroundStyle(Theme.text2).padding(.bottom, 6)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                    ForEach(set.photos) { photo in
                        PhotoThumbnail(photo: photo)
                            .aspectRatio(3 / 4, contentMode: .fit)
                            .overlay(alignment: .bottomLeading) {
                                Text(photo.pose.name).font(Theme.font(11, weight: .semibold))
                                    .padding(.horizontal, 6).padding(.vertical, 3)
                                    .background(Capsule().fill(.black.opacity(0.55)))
                                    .padding(6)
                            }
                            .contextMenu {
                                Button(role: .destructive) { deletingPhoto = photo } label: { Label("Delete", systemImage: "trash") }
                            }
                    }
                }
                .padding(.bottom, 12)
            }
            if model.photoSets.count > 2 {
                photoButton(showsOlderPhotos ? "Hide older photos" : "Show older photos", showsOlderPhotos ? "chevron.up" : "chevron.down") { showsOlderPhotos.toggle() }
                    .padding(.bottom, 8)
            }
            HStack(spacing: 8) {
                photoButton("Take photos", "camera") { sheet = .camera }
                if model.photoSets.count >= 2 { photoButton("Compare", "square.split.2x1") { path.append(Page.comparePhotos) } }
            }
        }
    }

    private func photoButton(_ title: String, _ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(Theme.font(14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(Theme.surfaceHigh))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.text)
    }
}
