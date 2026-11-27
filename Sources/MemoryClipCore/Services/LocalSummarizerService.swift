import Foundation
import NaturalLanguage

public struct LocalSummarizerService: Sendable {
    public static let shared = LocalSummarizerService()

    public init() {}

    private static let stopWords: Set<String> = [
        "the", "a", "an", "and", "or", "but", "in", "on", "at", "to", "for",
        "of", "with", "by", "from", "as", "is", "was", "are", "were", "be",
        "been", "being", "have", "has", "had", "do", "does", "did", "this",
        "that", "these", "those", "it", "its", "they", "them", "their", "we",
        "you", "he", "she", "him", "her", "i", "me", "my", "so", "if", "not"
    ]

    /// Extracts the key sentences / bullet points from a piece of text
    public func summarize(text: String, maxSentences: Int = 3) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // 1. Split text into sentences using NLTokenizer
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = trimmed

        var sentences: [String] = []
        tokenizer.enumerateTokens(in: trimmed.startIndex..<trimmed.endIndex) { range, _ in
            let sentence = String(trimmed[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if sentence.count >= 15 {
                sentences.append(sentence)
            }
            return true
        }

        guard sentences.count > maxSentences else {
            return sentences
        }

        // 2. Count word frequencies (excluding stop words)
        var wordFreq: [String: Int] = [:]
        let wordTokenizer = NLTokenizer(unit: .word)
        wordTokenizer.string = trimmed
        wordTokenizer.enumerateTokens(in: trimmed.startIndex..<trimmed.endIndex) { range, _ in
            let word = String(trimmed[range]).lowercased()
            if !Self.stopWords.contains(word) && word.count > 2 {
                wordFreq[word, default: 0] += 1
            }
            return true
        }

        // 3. Score each sentence based on word frequencies and position
        var scored: [(sentence: String, score: Double, index: Int)] = []

        for (idx, sentence) in sentences.enumerated() {
            var score: Double = 0
            wordTokenizer.string = sentence
            var wordCount = 0

            wordTokenizer.enumerateTokens(in: sentence.startIndex..<sentence.endIndex) { range, _ in
                let word = String(sentence[range]).lowercased()
                if let freq = wordFreq[word] {
                    score += Double(freq)
                }
                wordCount += 1
                return true
            }

            // Normalize by length and slightly favor earlier sentences
            if wordCount > 0 {
                let positionBonus = idx == 0 ? 1.3 : (idx == 1 ? 1.15 : 1.0)
                let finalScore = (score / Double(wordCount)) * positionBonus
                scored.append((sentence, finalScore, idx))
            }
        }

        // 4. Select top scored sentences and restore original chronological order
        let topScored = scored.sorted(by: { $0.score > $1.score }).prefix(maxSentences)
        let ordered = topScored.sorted(by: { $0.index < $1.index }).map { $0.sentence }

        return ordered
    }
}
