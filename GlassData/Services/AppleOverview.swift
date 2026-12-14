import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device model. It runs on the phone, and nothing is sent anywhere.
enum AppleOverview {
    /// True only when the model exists, Apple Intelligence is on, and the language is supported.
    static var isAvailable: Bool {
        guard #available(iOS 26.0, *) else { return false }
        #if canImport(FoundationModels)
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
        #else
        return false
        #endif
    }

    /// Writes the overview, or returns nil so the caller can use the template.
    @available(iOS 26.0, *)
    static func generate(facts: OverviewFacts) async -> (String, Bool)? {
        #if canImport(FoundationModels)
        guard case .available = SystemLanguageModel.default.availability else { return nil }

        let instructions = """
        You write short, calm summaries of one phone data plan.
        Use only the figures given. Never invent a number, a date or a fact.
        Match a quiet, plain style. Plain text only: no markdown, no lists, no headings, no emoji.
        Write three to five sentences and stay under 80 words.
        Finish with one concrete suggestion for the rest of the period.
        """

        let session = LanguageModelSession(instructions: instructions)
        do {
            let options = GenerationOptions(temperature: 0.4)
            let response = try await session.respond(to: facts.prompt, options: options)
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.isEmpty == false else { return nil }
            return (text, true)
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
