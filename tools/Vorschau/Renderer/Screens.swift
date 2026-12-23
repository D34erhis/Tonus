import Foundation
import SwiftUI
@testable import Tonus
import TonusCore

@MainActor
struct Screen {
    let name: String
    let app: AppModel
    var height = 852.0
    let make: @MainActor () -> AnyView

    init<V: View>(_ name: String, _ app: AppModel, _ height: Double = 852, @ViewBuilder make: @escaping @MainActor () -> V) {
        self.name = name; self.app = app; self.height = height; self.make = { AnyView(make()) }
    }
}

@MainActor
enum Screens {
    static func all() async throws -> [Screen] {
        let empty = try PreviewData.empty(), full = try await PreviewData.filled(), training = try await PreviewData.filled()
        PreviewData.startWorkout(training)
        let workout = training.active!
        let resting = try await PreviewData.filled()
        PreviewData.startWorkout(resting, resting: true)
        let plan = full.activePlan!, exercise = full.library["squat_back_barbell"]!
        let food = full.nutrition.catalog!.search("haferflocken").generic[0]
        return [
            Screen("01-einfuehrung", empty) { OnboardingView() },
            Screen("02-profil", empty, 900) { NavigationStack { ScrollView { BodyDataForm(profile: .constant(full.profile)).padding(Space.page) }.navigationTitle("Über dich") } },
            Screen("03-heute", full, 2050) { TodayView() },
            Screen("03-heute-leer", empty, 1250) { TodayView() },
            Screen("04-training", full, 1500) { TrainingView() },
            Screen("05-muskeln", full, 960) { NavigationStack { MusclePickerView() } },
            Screen("05-muskeln-gewaehlt", full, 960) { NavigationStack { MusclePickerView(selection: [.chestUpper, .chestMid, .chestLower, .deltFront, .biceps, .quads]) } },
            Screen("06-vorschlag", full, 1500) { NavigationStack { SessionProposalView(request: SessionRequest(muscles: [.lats, .biceps, .upperBack])) } },
            Screen("07-planbau", full, 1500) { PlanBuilderView() },
            Screen("08-plan", full, 1900) { NavigationStack { PlanView(planID: plan.id) } },
            Screen("09-einheit", full, 1350) { NavigationStack { SessionView(planID: plan.id, sessionID: plan.sessions[0].id) } },
            Screen("10-uebungen", full) { NavigationStack { ExerciseLibraryView() } },
            Screen("11-uebung", full, 2600) { NavigationStack { ExerciseDetailView(exercise: exercise) } },
            Screen("12-tagesform", full) { ReadinessSheet(session: plan.sessions[0], planID: plan.id) },
            Screen("13-training-aktiv", training, 900) { WorkoutView(workout: workout) },
            Screen("14-pause", resting, 900) { WorkoutView(workout: resting.active!) },
            Screen("15-auswertung", training, 1700) { NavigationStack { WorkoutSummaryView(workout: workout) } },
            Screen("16-ernaehrung", full, 1700) { NutritionView() },
            Screen("17-eintragen", full, 1100) { AddFoodSheet(target: MealTarget(mealID: "breakfast", day: .today())) },
            Screen("18-menge", full, 1050) { NavigationStack { FoodAmountView(food: food, confirmTitle: "Eintragen") { _ in } } },
            Screen("19-naehrstoffe", full, 2600) { NavigationStack { NutrientDetailView(day: .today()) } },
            Screen("20-rueckblick", full, 2100) { NavigationStack { NutritionReviewView() } },
            Screen("21-foto", full) { PhotoMealView { _ in } },
            Screen("21-foto-vorschlag", full, 1500) { NavigationStack { ScrollView { PhotoSuggestions(candidates: .constant(PreviewData.photoCandidates(full))) {}.padding(Space.page) }.page().navigationTitle("Foto").navigationBarTitleDisplayMode(.inline) } },
            Screen("22-barcode", full) { BarcodeScanView { _ in } createOwn: { _ in } },
            Screen("23-eigenes", full, 1200) { CustomFoodEditor(food: CustomFood()) { _ in } },
            Screen("24-fortschritt", full, 2300) { ProgressOverview() },
            Screen("25-verlauf", full, 1500) { NavigationStack { ExerciseProgressView(exercise: PreviewData.tracked(full)) } },
            Screen("26-gleichgewicht", full, 1700) { NavigationStack { MuscleBalanceView() } },
            Screen("26-aktivitaet", full, 1900) { NavigationStack { ActivityHistoryView() } },
            Screen("27-einstellungen", full) { SettingsView() },
            Screen("28-daten", full, 1500) { NavigationStack { DataSettingsView() } },
            Screen("29-trainingseinstellungen", full, 1500) { NavigationStack { TrainingSettingsView() } },
            Screen("30-coach", full, 1900) { NavigationStack { CoachInfoView() } },
            Screen("31-protokoll", full, 1700) { NavigationStack { WorkoutDetailView(workoutID: full.workouts.last!.id) } },
            Screen("32-uebung-anlegen", full, 1500) { ExerciseEditor(exercise: nil) },
            Screen("33-ernaehrung-einstellungen", full, 1300) { NavigationStack { NutritionSettingsView() } },
        ]
    }
}
