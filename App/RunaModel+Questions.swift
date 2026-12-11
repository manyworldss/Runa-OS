import Foundation

/// Runa's one kind of question: how hard is this kind of event? Asked only when an
/// answer would change how a day reads (`WorthAsking`), at most once a day, and never
/// about private events. Your answer is saved like any event rating you set yourself:
/// it counts straight away for every event with that name, and Coming up and the day
/// sheet show it, where you can change it.
extension RunaModel {
    /// Answered or put off today: no new question until tomorrow.
    var askedToday: Bool {
        settings.lastQuestion.map { Calendar.current.isDate($0, inSameDayAs: now) } ?? false
    }

    func answer(_ question: WorthAsking.EventQuestion, _ difficulty: Todo.Difficulty) {
        let before = settings.lastQuestion
        setDifficulty(difficulty, for: question.event)
        settings.lastQuestion = now
        self.question = nil
        show(RecentQuestion(question: question, answer: difficulty, lastQuestionBefore: before,
                            summary: question.outcome(of: difficulty, now: now, calendar: .current)))
        scheduleInsightsUpdate()
    }

    /// "Not now": Runa doesn't ask about this kind of event for two weeks, and asks
    /// nothing else today.
    func notNow(_ question: WorthAsking.EventQuestion) {
        let before = settings.lastQuestion
        settings.questionSkips = settings.questionSkips.filter { $0.value > now }
            .merging([question.kindKey: now.addingTimeInterval(14 * 86_400)]) { $1 }
        settings.lastQuestion = now
        self.question = nil
        show(RecentQuestion(question: question, answer: nil, lastQuestionBefore: before,
                            summary: "Runa won't ask about “\(question.title)” for two weeks."))
        scheduleInsightsUpdate()
    }

    /// Puts the question back as it was: an answer is cleared (the event counts as it
    /// did before you said), a "Not now" forgotten.
    func undoQuestion() {
        guard let recent = recentQuestion else { return }
        recentQuestion = nil
        if recent.answer != nil {
            setDifficulty(nil, for: recent.question.event)
        } else {
            settings.questionSkips[recent.question.kindKey] = nil
        }
        settings.lastQuestion = recent.lastQuestionBefore
        updateInsights()
    }

    private func show(_ recent: RecentQuestion) {
        recentQuestion = recent
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(6))
            if self?.recentQuestion == recent { self?.recentQuestion = nil }
        }
    }
}

/// The question you just answered or put off, with what it changed, for Undo.
struct RecentQuestion: Equatable {
    let id = UUID()
    let question: WorthAsking.EventQuestion
    /// nil for "Not now".
    let answer: Todo.Difficulty?
    let lastQuestionBefore: Date?
    let summary: String
}
