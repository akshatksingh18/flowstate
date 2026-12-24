import Foundation

/// Everything the Body page shows, computed without SwiftUI. Weights read in the unit chosen in
/// Settings, else the latest weigh-in's; tape in the chosen length unit (stored in inches).
struct BodyModel: Equatable {
    struct Hero: Equatable {
        let value: String
        /// "Your weight, averaged over 7 days", or when the last weigh-in was, if none is that recent.
        let caption: String
        /// The last four weeks against the goal.
        let trend: String
        /// When the goal weight is reached, else the goal itself.
        let detail: String
    }

    struct Point: Equatable {
        let day: Day
        let value: Double
    }

    struct Week: Equatable {
        let start: Day
        let label: String
        /// In the display unit; negative when lost.
        let change: Double
        let onTarget: Bool
    }

    struct Site: Equatable {
        let site: BodySite
        let value: String
        let sub: String?
        let trend: [Double]
        /// Whether it moved in the last four weeks, as shown; true with nothing to compare.
        let changed: Bool
    }

    /// Waist at navel ÷ height, at the top of Measurements.
    struct Ratio: Equatable {
        /// "0.48".
        let value: String
        /// "1.2 in under half your height · −0.01 since Nov 3".
        let sub: String
        let trend: [Double]
        /// "Waist at navel 33.8 in ÷ height 70.1 in, from Apple Health".
        let inputs: String
        /// "Your waist is 1.2 in under half your height."
        let say: String
    }

    struct PhotoSet: Equatable {
        let day: Day
        let label: String
        let photos: [ProgressPhoto]
    }

    struct Row: Equatable {
        let label: String
        let sub: String
        let value: String
    }

    struct Note: Equatable {
        let title: String
        let sub: String
    }

    static let chartDays = 84

    let unit: MassUnit
    let length: Preferences.LengthUnit
    /// nil before the first weigh-in.
    let hero: Hero?
    let dots: [Point]
    let mean: [Point]
    /// The goal's planned line, from its start (or the chart's) to its end (or today).
    let target: [Point]
    let weeks: [Week]
    let weeksFooter: String
    let tapeDay: String?
    let sites: [Site]
    let photoSets: [PhotoSet]
    let scale: [Row]
    /// What is off about a cut; nil when nothing is.
    let cut: Note?
    /// nil without a waist at the navel or a height from Apple Health.
    var waistToHeight: Ratio?

    /// Days between the weight chart's dates: four weeks, closer together while the log is young.
    var dateStride: Int {
        guard let first = dots.first?.day, let last = dots.last?.day else { return 28 }
        let span = Int((last.start().timeIntervalSince(first.start()) / 86_400).rounded())
        return span >= 56 ? 28 : max(1, (span + 3) / 4)
    }

    /// Sites that didn't move, folded into one row when there are two or more.
    var unchanged: [Site] {
        let same = sites.filter { !$0.changed }
        return same.count >= 2 ? same : []
    }

    var shownSites: [Site] { unchanged.isEmpty ? sites : sites.filter(\.changed) }

    /// "Neck, shoulders, upper arm".
    var unchangedNames: String {
        let names = unchanged.map { (site: Site) -> String in
            (site.site.name.split(separator: ",").first.map(String.init) ?? site.site.name).lowercased()
        }.joined(separator: ", ")
        return names.prefix(1).uppercased() + String(names.dropFirst())
    }

    static func make(_ records: ScreenData.BodyRecords, today: Day, weekday: Int, unit preferred: MassUnit? = nil,
                     length: Preferences.LengthUnit = .inch, units: Units = Units(), height: Double? = nil,
                     calendar: Calendar = .current, locale: Locale = .current) -> BodyModel {
        let readings = records.readings
        let unit = BodyProgress.displayUnit(readings, preferred: preferred)
        let phase = BodyProgress.phase(on: today, in: records.phases)
        let first = today.adding(days: -(chartDays - 1), calendar: calendar)
        let shown = { (kilograms: Double) in unit.value(fromKilograms: kilograms) }
        let trend = BodyProgress.trend(readings, endingOn: today, calendar: calendar)

        // Hero.
        var hero: Hero?
        if let latest = BodyProgress.dailyWeights(readings).last {
            let mean = BodyProgress.sevenDayMean(readings, endingOn: today, calendar: calendar)
            let arrival = BodyHeading.arrival(trend, from: mean?.kilograms, phase: phase, readings: readings, today: today, unit: unit,
                                              calendar: calendar, locale: locale)
            hero = Hero(value: Format.number(shown(mean?.kilograms ?? latest.kilograms), digits: 1, locale: locale),
                        caption: mean != nil ? "Your weight, averaged over 7 days"
                            : "Last weigh-in \(Format.shortDate(latest.day, calendar: calendar, locale: locale))",
                        trend: BodyHeading.trend(trend, phase: phase, unit: unit, locale: locale),
                        detail: KeepItOff.state(phases: records.phases, readings: readings, today: today, calendar: calendar)
                            .map { BodyHeading.keepItOff($0, unit: unit, locale: locale) }
                            ?? arrival ?? goalLine(phase, unit, calendar: calendar, locale: locale))
        }

        // Chart.
        let dots = BodyProgress.dailyWeights(readings).filter { $0.day >= first && $0.day <= today }.map { Point(day: $0.day, value: shown($0.kilograms)) }
        let meanLine = BodyProgress.meanLine(readings, from: first, calendar: calendar).filter { $0.day <= today }
            .map { Point(day: $0.day, value: shown($0.kilograms)) }
        var target: [Point] = []
        if let phase, phase.ratePerWeek != nil {
            let from = max(phase.startDay, first), to = min(phase.endDay ?? today, today)
            target = [from, to].compactMap { day in
                BodyProgress.target(on: day, phase: phase, readings: readings, calendar: calendar).map { Point(day: day, value: shown($0)) }
            }
            if target.count == 2, target[0].day == target[1].day { target = [] }
        }

        // Weekly change.
        let blocks = BodyProgress.weekBlocks(readings, weekday: weekday, calendar: calendar)
        let weeks: [Week] = blocks.prefix(12).reversed().compactMap { block in
            guard let change = block.change else { return nil }
            let inForce = BodyProgress.phase(on: block.start.adding(days: 6, calendar: calendar), in: records.phases)
            return Week(start: block.start, label: Format.shortDate(block.start, calendar: calendar, locale: locale),
                        change: shown(change), onTarget: BodyProgress.onTarget(change, phase: inForce))
        }

        // Tape.
        let sessions = records.measurements
        let sites: [Site] = BodySite.allCases.compactMap { site in
            guard let latest = sessions.first(where: { $0[site] != nil }), let inches = latest[site] else { return nil }
            let change = BodyProgress.change(at: site, over: 28, history: sessions, calendar: calendar)
            let trend = sessions.filter { $0.day >= first }.reversed().compactMap { $0[site] }.map(length.value(fromInches:))
            let moved = change.map { abs(length.value(fromInches: $0.inches)) >= 0.05 } ?? true
            return Site(site: site, value: Format.number(length.value(fromInches: inches), digits: 1, locale: locale),
                        sub: change.map { "\(Format.signed(length.value(fromInches: $0.inches), digits: 1, locale: locale)) \(length.rawValue) since \(Format.shortDate($0.since, calendar: calendar, locale: locale))" },
                        trend: trend, changed: moved)
        }

        // Photos, newest day first.
        let photoSets = BodyProgress.photoSets(records.photos).map {
            PhotoSet(day: $0.day, label: Format.shortDate($0.day, calendar: calendar, locale: locale), photos: $0.photos)
        }

        // Scale against the food log.
        var scale: [Row] = []
        if let check = records.scale {
            let perWeek = { (kilograms: Double) in "\(Format.signed(shown(kilograms), digits: 1, locale: locale)) \(unit.rawValue)/week" }
            let eaten = units.energyText(check.eaten, locale: locale), burned = units.energyText(check.maintenance, locale: locale)
            scale = [
                Row(label: "Your food log says", sub: "Ate \(eaten), burned \(burned) \(units.energyName) a day (estimate, \(check.days) days)",
                    value: perWeek(check.predictedPerWeek)),
                Row(label: "Your scale says", sub: "Your weigh-ins of the last 4 weeks", value: trend.map { perWeek($0.perWeek) } ?? "—"),
            ]
        }

        let cut = CutCheck.find(phase: phase, trend: trend,
                                kilograms: BodyProgress.sevenDayMean(readings, endingOn: today, calendar: calendar)?.kilograms,
                                food: records.food, today: today, calendar: calendar)

        return BodyModel(unit: unit, length: length, hero: hero, dots: dots, mean: meanLine, target: target, weeks: weeks,
                         weeksFooter: weeksFooter(phase, unit, locale: locale),
                         tapeDay: sessions.first.map { Format.shortDate($0.day, calendar: calendar, locale: locale) },
                         sites: sites, photoSets: photoSets, scale: scale, cut: cut.map { cutNote($0, locale: locale) },
                         waistToHeight: height.flatMap { ratio(sessions, height: $0, since: first, length: length, calendar: calendar, locale: locale) })
    }

    /// The waist-to-height line from the newest waist at the navel and `height` in cm.
    static func ratio(_ sessions: [BodyMeasurement], height: Double, since first: Day, length: Preferences.LengthUnit,
                      calendar: Calendar = .current, locale: Locale = .current) -> Ratio? {
        guard let waist = sessions.first(where: { $0[.waistNavel] != nil })?[.waistNavel],
              let ratio = WaistToHeight.ratio(waistInches: waist, heightCentimetres: height) else { return nil }
        let under = WaistToHeight.underHalf(waistInches: waist, heightCentimetres: height)
        let distance = "\(Format.number(length.value(fromInches: abs(under)), digits: 1, locale: locale)) \(length.rawValue)"
        let side = under >= 0 ? "under" : "over"
        var sub = "\(distance) \(side) half your height"
        if let change = BodyProgress.change(at: .waistNavel, over: 28, history: sessions, calendar: calendar) {
            let moved = change.inches * WaistToHeight.centimetresPerInch / height
            sub += " · \(Format.signed(moved, digits: 2, locale: locale)) since \(Format.shortDate(change.since, calendar: calendar, locale: locale))"
        }
        let trend = sessions.filter { $0.day >= first }.reversed().compactMap { $0[.waistNavel] }
            .compactMap { WaistToHeight.ratio(waistInches: $0, heightCentimetres: height) }
        let heightText = Format.number(length.value(fromInches: height / WaistToHeight.centimetresPerInch), digits: length == .inch ? 1 : 0, locale: locale)
        return Ratio(value: Format.number(ratio, digits: 2, locale: locale), sub: sub, trend: trend,
                     inputs: "Waist at navel \(Format.number(length.value(fromInches: waist), digits: 1, locale: locale)) \(length.rawValue) ÷ height \(heightText) \(length.rawValue), from Apple Health",
                     say: "Your waist is \(distance) \(side) half your height.")
    }

    // MARK: Wording

    static func cutNote(_ check: CutCheck, locale: Locale = .current) -> Note {
        switch check {
        case .tooFast(let percent):
            let limit = Format.number(CutCheck.weeklyPercent, digits: 1, locale: locale)
            return Note(title: "Losing faster than \(limit)% a week",
                        sub: "\(Format.number(percent, digits: 1, locale: locale))% a week. Slower cuts kept more muscle in studies.")
        case .lowProtein(let grams, let wanted):
            return Note(title: "Protein averages \(Format.number(grams, locale: locale)) g a day",
                        sub: "About \(Format.number(wanted, locale: locale)) g suits your weight. It helps keep muscle on a cut.")
        case .lowFibre(let grams):
            return Note(title: "Fibre averages \(Format.number(grams, locale: locale)) g a day",
                        sub: "\(Format.number(CutCheck.fibre, locale: locale)) g or more suits most people.")
        }
    }

    /// "78.4", one decimal, in `unit`.
    static func weight(_ kilograms: Double, _ unit: MassUnit, locale: Locale = .current) -> String {
        Format.number(unit.value(fromKilograms: kilograms), digits: 1, locale: locale)
    }

    /// "−0.4 kg per week".
    static func rate(_ kilogramsPerWeek: Double, _ unit: MassUnit, locale: Locale = .current) -> String {
        "\(Format.signed(unit.value(fromKilograms: kilogramsPerWeek), digits: 1, locale: locale)) \(unit.rawValue) per week"
    }

    /// "Cut · 77 kg · target −0.5 kg per week · until Feb 1".
    static func goalLine(_ phase: GoalPhase?, _ unit: MassUnit, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let phase else { return "Tap Goal at the top to set a goal" }
        var parts = [phase.phase.rawValue.capitalized]
        if let goal = phase.targetKilograms, phase.phase != .maintain { parts.append("\(BodyHeading.weight(goal, unit, locale: locale)) \(unit.rawValue)") }
        if let rate = phase.ratePerWeek { parts.append("target \(Self.rate(rate, unit, locale: locale))") }
        if let end = phase.endDay { parts.append("until \(Format.shortDate(end, calendar: calendar, locale: locale))") }
        return parts.joined(separator: " · ")
    }

    static func weeksFooter(_ phase: GoalPhase?, _ unit: MassUnit, locale: Locale = .current) -> String {
        let base = "Each week's average against the week before."
        guard let phase else { return base + " Set a goal to see which weeks were on target." }
        if let rate = phase.ratePerWeek {
            let amount = "\(Format.number(unit.value(fromKilograms: abs(rate)), digits: 1, locale: locale)) \(unit.rawValue)"
            return base + " Coloured: on target (\(amount) or more \(rate < 0 ? "lost" : "gained"))."
        }
        if phase.phase == .maintain {
            let band = Format.number(unit.value(fromKilograms: BodyProgress.maintainTolerance), digits: 2, locale: locale)
            return base + " Coloured: on target (within \(band) \(unit.rawValue))."
        }
        return base + " Add a weekly rate to your goal to see which weeks were on target."
    }

    // MARK: Weigh-in list

    struct WeighInRow: Equatable {
        let reading: WeightReading
        let label: String
        let sub: String
        let value: String
        let unit: String
        /// The day's first weigh-in, its weight.
        let counts: Bool
    }

    struct WeighInSection: Equatable {
        let title: String
        let mean: String
        let rows: [WeighInRow]
    }

    /// The weigh-in list by week; each weight in the chosen unit, else the unit it was typed in,
    /// the means in the display unit.
    static func weighIns(_ readings: [WeightReading], today: Day, weekday: Int, unit preferred: MassUnit? = nil,
                         calendar: Calendar = .current, locale: Locale = .current) -> [WeighInSection] {
        let unit = BodyProgress.displayUnit(readings, preferred: preferred)
        let perDay = Dictionary(grouping: readings, by: \.day).mapValues(\.count)
        let thisWeek = today.weekStart(weekday: weekday, calendar: calendar)
        return BodyProgress.weighInWeeks(readings, weekday: weekday, calendar: calendar).map { week in
            let title = week.start == thisWeek ? "This week"
                : week.start == thisWeek.adding(days: -7, calendar: calendar) ? "Last week"
                : "Week of \(Format.shortDate(week.start, calendar: calendar, locale: locale))"
            let rows = week.items.map { item in
                let reading = item.reading
                let clock = Format.clock(reading.measuredAt, calendar: calendar)
                let time = reading.source.map { "\(clock) · from \($0)" } ?? clock
                let sub = !item.counts ? "\(time) · after the first, not counted"
                    : (perDay[reading.day] ?? 0) > 1 ? "\(time) · the day's weight" : time
                let shown = preferred ?? reading.enteredUnit
                return WeighInRow(reading: reading, label: Format.weekday(reading.day, wide: true, calendar: calendar, locale: locale), sub: sub,
                                  value: weight(reading.kilograms, shown, locale: locale), unit: shown.rawValue,
                                  counts: item.counts)
            }
            return WeighInSection(title: title, mean: "average \(weight(week.kilograms, unit, locale: locale))", rows: rows)
        }
    }
}
