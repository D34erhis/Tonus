import Foundation
import Observation
import OSLog
import TonusCore

enum AppTab: String, Hashable { case today, training, nutrition, progress }

/// Fehler, den der Nutzer sehen soll.
struct AppProblem: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

/// Zentraler Zustand: lädt und speichert Profil, Einstellungen, Pläne und Trainings
/// und hält Coach und Auswertungen nach jeder Änderung aktuell.
@MainActor
@Observable
final class AppModel {
    private(set) var profile = UserProfile()
    private(set) var settings = AppSettings()
    private(set) var local = LocalState()
    private(set) var plans: [TrainingPlan] = []
    /// Abgeschlossene Trainings, älteste zuerst.
    private(set) var workouts: [WorkoutLog] = []

    private(set) var library: ExerciseLibrary
    private(set) var coach: CoachModel
    private(set) var stats: ProgressStats
    private(set) var suggestions: [CoachSuggestion] = []
    private(set) var today = DayKey.today()

    var tab: AppTab = .today
    var toast: Toast?
    var problem: AppProblem?
    var active: ActiveWorkout?
    var showsWorkout = false

    let health = HealthService()
    let nutrition: NutritionStore

    @ObservationIgnored let store: DocumentStore
    @ObservationIgnored private let bundledLibrary: ExerciseLibrary
    @ObservationIgnored let log = Logger(subsystem: "de.tonus.app", category: "model")

    init(store: DocumentStore, library: ExerciseLibrary, references: ReferenceValues) {
        self.store = store
        self.library = library
        bundledLibrary = library
        coach = CoachModel(workouts: [], library: library, profile: UserProfile())
        stats = ProgressStats(workouts: [], library: library)
        nutrition = NutritionStore(store: store, references: references)
        nutrition.report = { [weak self] in self?.report($0) }
        reload()
    }

    // MARK: Laden

    /// Liest alles neu ein, z. B. nach Wiederherstellung oder Abgleich.
    func reload() {
        attempt {
            profile = try store.load(UserProfile.self)
            settings = try store.load(AppSettings.self)
            local = try store.load(LocalState.self)
            plans = try store.all(TrainingPlan.self)
            let all = try store.all(WorkoutLog.self)
            workouts = all.filter(\.isFinished).sorted { $0.startedAt < $1.startedAt }
            if active == nil, let open = all.filter({ !$0.isFinished }).max(by: { $0.startedAt < $1.startedAt }) {
                active = ActiveWorkout(resuming: open, app: self)
            }
        }
        nutrition.reload()
        rebuild()
    }

    /// Beim Herunterziehen der Startseite.
    func refreshAll() async {
        refresh()
        await syncNow(silently: true)
    }

    /// Nach Tageswechsel oder Rückkehr in die App.
    func refresh() {
        let now = DayKey.today()
        if now != today {
            today = now
            updateSuggestions()
        }
        nutrition.dayChanged(to: now)
        if showsActivity { Task { await refreshActivity() } }
    }

    private func rebuild() {
        library = bundledLibrary.adding(settings.customExercises)
        rebuildCoach()
    }

    private func rebuildCoach() {
        coach = CoachModel(workouts: workouts, library: library, profile: profile)
        stats = ProgressStats(workouts: workouts, library: library)
        updateSuggestions()
    }

    private func updateSuggestions() {
        suggestions = PlanAdvisor(library: library, profile: profile, settings: settings, model: coach).suggestions(plan: activePlan, workouts: workouts, today: today)
    }

    // MARK: Fehler

    /// Führt eine Speicheraktion aus und meldet Fehler sichtbar, statt sie zu verschlucken.
    @discardableResult
    func attempt(_ work: () throws -> Void) -> Bool {
        do { try work(); return true } catch { report(error); return false }
    }

    func report(_ error: Error) {
        log.error("\(error.localizedDescription, privacy: .public)")
        problem = AppProblem(title: String(localized: "Das hat nicht geklappt"), message: error.localizedDescription)
    }

    func show(_ text: String) { toast = Toast(text: text) }

    // MARK: Profil und Einstellungen

    func updateProfile(_ change: (inout UserProfile) -> Void) {
        var copy = profile
        change(&copy)
        guard copy != profile, attempt({ try store.save(copy) }) else { return }
        profile = copy
        rebuildCoach()
    }

    /// `rebuilds`: eigene Übungen haben sich geändert (ihre Gleichheit vergleicht nur Kennung und Name).
    func updateSettings(rebuilds: Bool = false, _ change: (inout AppSettings) -> Void) {
        var copy = settings
        change(&copy)
        guard rebuilds || copy != settings, attempt({ try store.save(copy) }) else { return }
        let old = settings
        settings = copy
        if rebuilds { rebuild() } else if old.dismissed != copy.dismissed { updateSuggestions() }
        if old.reminderMinute != copy.reminderMinute { updateReminders() }
    }

    func updateLocal(_ change: (inout LocalState) -> Void) {
        var copy = local
        change(&copy)
        guard copy != local, attempt({ try store.save(copy) }) else { return }
        local = copy
    }

    func updateReminders() {
        NotificationService.updateReminders(minute: settings.reminderMinute, weekdays: activePlan?.weekdays ?? TrainingRules(profile).defaultWeekdays)
    }

    // MARK: Pläne

    var activePlan: TrainingPlan? { plans.last { $0.isActive } }
    var generator: PlanGenerator { PlanGenerator(library: library, settings: settings, model: coach) }
    var advisor: LoadAdvisor { LoadAdvisor(profile: profile, settings: settings, library: library) }

    var trainedToday: Bool { workouts.last?.day == today }
    var nextSession: PlannedSession? { activePlan?.nextSession(after: workouts) }
    var nextTrainingDay: DayKey? { activePlan?.nextTrainingDay(from: today, trainedToday: trainedToday) }

    /// Speichert einen Plan. Ein neuer aktiver Plan löst den bisherigen ab, der als Vorlage erhalten bleibt.
    func save(_ plan: TrainingPlan) {
        var changed: [TrainingPlan] = [plan]
        if plan.isActive { changed += plans.filter { $0.isActive && $0.id != plan.id }.map { var old = $0; old.isActive = false; return old } }
        guard attempt({ try store.save(changed) }) else { return }
        for item in changed {
            if let index = plans.firstIndex(where: { $0.id == item.id }) { plans[index] = item } else { plans.append(item) }
        }
        updateSuggestions()
        updateReminders()
    }

    func delete(_ plan: TrainingPlan) {
        guard attempt({ try store.delete(plan) }) else { return }
        plans.removeAll { $0.id == plan.id }
        updateSuggestions()
        updateReminders()
    }

    // MARK: Coach

    func apply(_ suggestion: CoachSuggestion) {
        switch suggestion.action {
        case let .raiseLevel(level):
            updateProfile { $0.raise(to: level) }
            show(String(localized: "Level auf „\(level.title)“ gesetzt"))
        case let .fewerDays(days):
            updateProfile { $0.daysPerWeek = days; $0.weekdays = TrainingRules.weekdays(for: days) }
            applyToPlan(suggestion.action)
        case .swapExercise, .reduceSets, .lighterWeek:
            applyToPlan(suggestion.action)
        case .openMusclePicker: tab = .training
        case .logFood: tab = .nutrition
        case .none: break
        }
        dismiss(suggestion)
    }

    func dismiss(_ suggestion: CoachSuggestion) { updateSettings { $0.dismissed[suggestion.id] = today } }

    private func applyToPlan(_ action: CoachAction) {
        guard let plan = activePlan else { return }
        let advisor = PlanAdvisor(library: library, profile: profile, settings: settings, model: coach)
        var changed = advisor.apply(action, to: plan, generator: generator)
        if case .fewerDays = action {
            save(changed)
        } else {
            changed.id = plan.id
            changed.isActive = true
            save(changed)
        }
        show(String(localized: "Plan angepasst"))
    }

    // MARK: Übungen

    func isFavorite(_ exercise: Exercise) -> Bool { settings.favoriteExercises.contains(exercise.id) }

    func toggleFavorite(_ exercise: Exercise) {
        updateSettings { if $0.favoriteExercises.remove(exercise.id) == nil { $0.favoriteExercises.insert(exercise.id) } }
    }

    func setAvoided(_ exercise: Exercise, _ avoided: Bool) {
        updateProfile { if avoided { $0.avoidedExercises.insert(exercise.id) } else { $0.avoidedExercises.remove(exercise.id) } }
    }

    func saveCustom(_ exercise: Exercise) {
        updateSettings(rebuilds: true) {
            if let index = $0.customExercises.firstIndex(where: { $0.id == exercise.id }) { $0.customExercises[index] = exercise } else { $0.customExercises.append(exercise) }
        }
    }

    func deleteCustom(_ exercise: Exercise) {
        updateSettings(rebuilds: true) { $0.customExercises.removeAll { $0.id == exercise.id }; $0.favoriteExercises.remove(exercise.id) }
    }

    // MARK: Trainings

    /// Zwischenstand eines laufenden Trainings, damit nach einem Neustart nichts fehlt.
    func saveProgress(_ workout: WorkoutLog) { attempt { try store.save(workout) } }

    func finish(_ workout: WorkoutLog) {
        guard attempt({ try store.save(workout) }) else { return }
        replace(workout)
        active = nil
        rebuildCoach()
        guard local.writesWorkouts, workout.healthID == nil else { return }
        Task {
            if let id = await health.save(workout, library: library) {
                var copy = workouts.first { $0.id == workout.id } ?? workout
                copy.healthID = id
                if attempt({ try store.save(copy) }) { replace(copy) }
            }
        }
    }

    func discard(_ workout: WorkoutLog) {
        attempt { try store.delete(workout) }
        active = nil
    }

    func update(_ workout: WorkoutLog) {
        guard attempt({ try store.save(workout) }) else { return }
        replace(workout)
        rebuildCoach()
    }

    func delete(_ workout: WorkoutLog) {
        guard attempt({ try store.delete(workout) }) else { return }
        workouts.removeAll { $0.id == workout.id }
        rebuildCoach()
    }

    private func replace(_ workout: WorkoutLog) {
        workouts.removeAll { $0.id == workout.id }
        workouts.append(workout)
        workouts.sort { $0.startedAt < $1.startedAt }
    }

    // MARK: Training starten

    func start(_ session: PlannedSession, planID: UUID?, readiness: ReadinessCheck? = nil, adaptsLoad: Bool = true) {
        guard active == nil else { showsWorkout = true; return }
        let workout = ActiveWorkout(session: session, planID: planID, readiness: readiness, adaptsLoad: adaptsLoad, app: self)
        active = workout
        showsWorkout = true
        saveProgress(workout.log)
    }

    func readiness(_ check: ReadinessCheck?, focus: [Muscle]) -> Readiness {
        coach.readiness(check: check, sleepHours: local.healthConnected ? health.today?.sleepHours : nil, focus: focus)
    }

    // MARK: Alles löschen

    /// Löscht sämtliche Daten auf diesem iPhone, auf Wunsch auch die Datei im Abgleichsordner.
    func eraseEverything(includingSyncFile: Bool) {
        active?.stopTimers()
        active = nil
        showsWorkout = false
        if includingSyncFile, let bookmark = local.syncBookmark { attempt { try SyncService.removeFile(bookmark: bookmark) } }
        guard attempt({ try store.eraseEverything() }) else { return }
        if let domain = Bundle.main.bundleIdentifier { UserDefaults.standard.removePersistentDomain(forName: domain) }
        NotificationService.removeAll()
        health.reset()
        plans = []
        workouts = []
        reload()
        tab = .today
    }
}
