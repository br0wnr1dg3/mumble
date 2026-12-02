import Foundation

public enum TextRules {
    /// Plain filler removal. Runs before the model, and is the fallback if the model fails.
    public static func stripFillers(_ s: String) -> String {
        var t = s.replacingOccurrences(
            of: #"(?i)(?<![\w'-])(?:u+h+|a+h+|u+m+|uhm+|e+r+m+|h+m+|mm+)(?![\w'-])[,.]?\s*"#,
            with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\s+([,.!?])"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: #"^[\s,.]+"#, with: "", options: .regularExpression)
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if let f = t.first, f.isLowercase, let o = s.first(where: { $0.isLetter }), o.isUppercase {
            t = f.uppercased() + t.dropFirst()
        }
        return t
    }

    static func words(_ s: String) -> [String] {
        s.lowercased().split { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "’") }
            .map { $0.replacingOccurrences(of: "’", with: "'") }
    }

    /// True when the model's output still looks like the speaker's words,
    /// not an answer, a summary, or made-up text.
    public static func isFaithful(original: String, cleaned: String) -> Bool {
        let o = words(original), c = words(cleaned)
        if c.isEmpty { return o.isEmpty }
        if o.count > 8 && Double(c.count) < Double(o.count) * 0.3 { return false }
        let source = Set(o)
        let new = c.filter { !source.contains($0) }.count
        return new < 3 || Double(new) / Double(c.count) <= 0.35
    }

    /// Splits long speech at sentence ends so each piece fits the model.
    public static func chunks(_ s: String, limit: Int = 1200) -> [String] {
        var out: [String] = [], cur = ""
        s.enumerateSubstrings(in: s.startIndex..., options: .bySentences) { sub, _, _, _ in
            guard let sub else { return }
            if !cur.isEmpty && cur.count + sub.count > limit { out.append(cur); cur = "" }
            cur += sub
        }
        if !cur.isEmpty { out.append(cur) }
        return out.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}
