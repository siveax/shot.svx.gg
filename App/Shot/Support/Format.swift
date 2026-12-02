import Foundation

enum Fmt {
    static let de = Locale(identifier: "de_AT")

    private static func formatter(_ pattern: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = de
        f.dateFormat = pattern
        return f
    }

    private static let hm = formatter("HH:mm")
    private static let dayTime = formatter("d. MMM, HH:mm")
    private static let dayYear = formatter("d. MMM yyyy")

    // "gerade eben", "vor 5 Min.", "heute, 13:30", "gestern, 21:04", "3. Nov., 09:12"
    static func ago(_ date: Date?, now: Date = Date()) -> String {
        guard let t = date else { return "" }
        let s = now.timeIntervalSince(t)
        if s < 60 { return "gerade eben" }
        if s < 3600 { return "vor \(Int(s / 60)) Min." }
        let cal = Calendar.current
        if cal.isDateInToday(t) { return "heute, " + hm.string(from: t) }
        if cal.isDateInYesterday(t) { return "gestern, " + hm.string(from: t) }
        if cal.component(.year, from: t) == cal.component(.year, from: now) { return dayTime.string(from: t) }
        return dayYear.string(from: t)
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
