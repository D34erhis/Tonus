import SwiftUI
import TonusCore

/// Bausteine für das Profil. Einführung und Einstellungen nutzen dieselben.
struct BodyDataForm: View {
    @Binding var profile: UserProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row("Name") { TextField("Wie dürfen wir dich nennen?", text: $profile.name).multilineTextAlignment(.trailing).textContentType(.givenName) }
            Hairline()
            row("Alter", unit: "Jahre") { NumberField(placeholder: "–", value: age, digits: 0) }
            Hairline()
            row("Größe", unit: "cm") { NumberField(placeholder: "–", value: $profile.heightCm, digits: 0) }
            Hairline()
            row("Gewicht", unit: "kg") { NumberField(placeholder: "–", value: $profile.weightKg, digits: 1) }
            Hairline()
            row("Referenzwerte") {
                Picker("Referenzwerte", selection: $profile.nutrientReference) { ForEach(NutrientReference.allCases) { Text($0.title).tag($0) } }.tint(Palette.ink)
            }
            Text(unhyphenated: "Alles ist freiwillig. Das Alter sorgt für passende Belastung, die Größe für passende Geräte und Höhen. Größe und Gewicht zusammen ergeben den Eiweiß-Referenzwert, aber nie ein Kalorienziel. Vitamine und Mineralstoffe haben bei Frauen und Männern teils andere Referenzwerte.")
                .font(.footnote).foregroundStyle(Palette.inkSecondary).padding(.top, 14)
            if profile.isMinor {
                Text(unhyphenated: "Unter 18 plant der Coach mit moderaten Gewichten, mehr Technik und genug Pausen. Abnehmziele gibt es in dieser App nicht.")
                    .font(.footnote).foregroundStyle(Palette.ink).padding(.top, 10)
            }
        }
    }

    private var age: Binding<Double?> {
        Binding(get: { profile.ageYears.map(Double.init) }, set: { new in
            profile.age = new.flatMap { (6 ... 110).contains($0) ? AgeRecord(years: Int($0)) : nil }
        })
    }

    private func row<Content: View>(_ title: LocalizedStringKey, unit: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 16)
            content().foregroundStyle(Palette.ink).font(.system(.body, weight: .semibold)).accessibilityLabel(title)
            if let unit { Text(unit).foregroundStyle(Palette.inkSecondary) }
        }
        .frame(minHeight: 52)
    }
}

struct LevelForm: View {
    @Binding var profile: UserProfile
    private static let experience: [(months: Int, title: LocalizedStringKey)] = [(0, "Neu dabei"), (6, "Unter 1 Jahr"), (24, "1 bis 3 Jahre"), (60, "Über 3 Jahre")]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(spacing: 0) {
                ForEach(TrainingLevel.allCases) { level in
                    Button {
                        Haptics.tap()
                        profile.level = level
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(level.title).font(.system(.body, weight: profile.level == level ? .semibold : .regular)).foregroundStyle(Palette.ink)
                                Text(level.explanation).font(.footnote).foregroundStyle(Palette.inkSecondary)
                            }
                            Spacer()
                            SelectionDot(isOn: profile.level == level)
                        }
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.row)
                    .accessibilityAddTraits(profile.level == level ? .isSelected : [])
                    if level != TrainingLevel.allCases.last { Hairline() }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Wie lange trainierst du schon?").font(.system(.body, weight: .semibold))
                FlowLayout {
                    ForEach(Self.experience, id: \.months) { option in
                        Button {
                            Haptics.tap()
                            profile.experienceMonths = profile.experienceMonths == option.months ? nil : option.months
                        } label: { ChipLabel(title: Text(option.title), isOn: profile.experienceMonths == option.months) }
                        .buttonStyle(.plain)
                    }
                }
                if profile.planningLevel < profile.level {
                    Text(unhyphenated: "Der Coach richtet sich auch nach deiner Trainingszeit und plant zuerst wie beim Level „\(profile.planningLevel.title)“.")
                        .font(.footnote).foregroundStyle(Palette.inkSecondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

struct ChipLabel: View {
    let title: Text
    let isOn: Bool

    var body: some View {
        title.font(.system(.subheadline, weight: isOn ? .semibold : .regular))
            .padding(.horizontal, 14).frame(minHeight: 42)
            .foregroundStyle(isOn ? Palette.onInk : Palette.ink)
            .background(isOn ? Palette.ink : Palette.control, in: .capsule)
            .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct StyleForm: View {
    @Binding var profile: UserProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SelectionChips(items: TrainingStyle.allCases, title: \.title, selection: $profile.styles)
            Text(unhyphenated: "Mehrere sind möglich. Sie bestimmen Wiederholungen, Pausen und Übungsauswahl.").font(.footnote).foregroundStyle(Palette.inkSecondary)
        }
    }
}

struct ScheduleForm: View {
    @Binding var profile: UserProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                Text("An welchen Tagen passt es?").font(.system(.body, weight: .semibold))
                WeekdayPicker(count: $profile.daysPerWeek, weekdays: $profile.weekdays)
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Wie lange pro Einheit?").font(.system(.body, weight: .semibold))
                MinutePicker(minutes: $profile.minutesPerSession)
            }
        }
    }
}

struct LimitationsForm: View {
    @Environment(AppModel.self) private var app
    @Binding var profile: UserProfile
    @State private var showsPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Was soll geschont werden?").font(.system(.body, weight: .semibold))
                SelectionChips(items: Joint.allCases, title: \.title, selection: $profile.limitations)
                Text(unhyphenated: "Übungen mit hoher Belastung für diese Gelenke plant der Coach nicht ein. Bei Schmerzen oder Verletzungen ersetzt das keine ärztliche Einschätzung.").font(.footnote).foregroundStyle(Palette.inkSecondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Übungen, die du nicht machen willst").font(.system(.body, weight: .semibold))
                ForEach(profile.avoidedExercises.compactMap { app.library[$0] }.sorted { $0.name < $1.name }) { exercise in
                    HStack {
                        Text(exercise.name)
                        Spacer()
                        Button { profile.avoidedExercises.remove(exercise.id) } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }
                            .foregroundStyle(Palette.inkSecondary)
                            .accessibilityLabel("\(exercise.name) wieder zulassen")
                    }
                    Hairline()
                }
                Button("Übung ausschließen", systemImage: "plus") { showsPicker = true }.buttonStyle(.secondaryCompact).padding(.top, 4)
            }
        }
        .sheet(isPresented: $showsPicker) { ExercisePicker(title: "Übung ausschließen", equipment: profile.equipment) { profile.avoidedExercises.insert($0.id) } }
    }
}
