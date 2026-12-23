import SwiftUI
import TonusCore

/// Ziele innerhalb der Navigation.
enum Route: Hashable {
    case library
    case exercise(String)
    case exerciseProgress(String)
    /// Muskelauswahl, auf Wunsch schon vorbelegt.
    case muscles([Muscle] = [])
    /// Vorschlag für eine einzelne Einheit.
    case proposal(SessionRequest)
    case plan(UUID)
    case session(plan: UUID, session: UUID)
    case history
    case workout(UUID)
    case nutrients(DayKey)
    case nutritionReview
    case myFoods
    case activity
    case muscleBalance
    case records
}

struct RouteView: View {
    @Environment(AppModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .library: ExerciseLibraryView()
        case let .exercise(id): if let exercise = app.library[id] { ExerciseDetailView(exercise: exercise) } else { missing }
        case let .exerciseProgress(id): if let exercise = app.library[id] { ExerciseProgressView(exercise: exercise) } else { missing }
        case let .muscles(muscles): MusclePickerView(selection: Set(muscles))
        case let .proposal(request): SessionProposalView(request: request)
        case let .plan(id): PlanView(planID: id)
        case let .session(plan, session): SessionView(planID: plan, sessionID: session)
        case .history: WorkoutHistoryView()
        case let .workout(id): WorkoutDetailView(workoutID: id)
        case let .nutrients(day): NutrientDetailView(day: day)
        case .nutritionReview: NutritionReviewView()
        case .myFoods: MyFoodsView()
        case .activity: ActivityHistoryView()
        case .muscleBalance: MuscleBalanceView()
        case .records: RecordsView()
        }
    }

    private var missing: some View {
        EmptyHint(title: "Nicht mehr vorhanden", text: "Dieser Eintrag wurde gelöscht.")
            .padding(Space.page)
            .frame(maxHeight: .infinity, alignment: .top)
            .page()
    }
}
