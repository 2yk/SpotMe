import RepCoachCore

extension PlanDay {
    /// "Push A": the day's focus before its " · ".
    var headline: String {
        focus.components(separatedBy: " · ")[0]
    }

    /// Lines for the headline as a large title: "Calisthenics A" shrinks to fit one, so the letter isn't left
    /// alone on a second line.
    var headlineLines: Int {
        headline.range(of: #" \w$"#, options: .regularExpression) == nil ? 2 : 1
    }

    /// "Chest & Shoulders + Core A": what's after it, or the plan's time when the focus has nothing more.
    var subtitle: String {
        let parts = focus.components(separatedBy: " · ")
        return parts.count > 1 ? parts.dropFirst().joined(separator: " · ") : time
    }
}
