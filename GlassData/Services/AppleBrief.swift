import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Why Apple Intelligence can or cannot write a brief on this iPhone.
enum AppleAIStatus: Equatable, Sendable {
    case available
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unsupportedOS
    case other

    var isAvailable: Bool { self == .available }

    var label: String {
        switch self {
        case .available: return "Ready"
        case .deviceNotEligible: return "Not supported on this iPhone"
        case .appleIntelligenceNotEnabled: return "Apple Intelligence is off"
        case .modelNotReady: return "Model is not ready"
        case .unsupportedOS: return "Needs iOS 26"
        case .other: return "Not available"
        }
    }

    var detail: String {
        switch self {
        case .available:
            return "Apple Intelligence is on. Briefs are written on this iPhone. No data leaves it."
        case .deviceNotEligible:
            return "This iPhone does not support Apple Intelligence. GlassData shows its own plain summary instead."
        case .appleIntelligenceNotEnabled:
            return "Turn on Apple Intelligence in iPhone Settings to get AI briefs. Until then, GlassData shows its own plain summary."
        case .modelNotReady:
            return "Apple Intelligence is still getting ready. GlassData shows its own plain summary for now."
        case .unsupportedOS:
            return "On-device Apple Intelligence needs iOS 26. GlassData shows its own plain summary instead."
        case .other:
            return "Apple Intelligence is not available right now. GlassData shows its own plain summary instead."
        }
    }
}

/// The three parts of a brief written by Apple Intelligence.
struct BriefDraft: Equatable, Sendable {
    var headline: String
    var summary: String
    var suggestion: String
}

#if canImport(FoundationModels)
/// The structured reply the on-device model fills in. Every field is plain text.
@available(iOS 26.0, *)
@Generable
struct GeneratedBrief {
    @Guide(description: "A short headline of at most eight words. Plain text, no emoji.")
    var headline: String

    @Guide(description: "Two or three short sentences that only restate figures from the prompt. No new numbers.")
    var summary: String

    @Guide(description: "One concrete suggestion of at most twenty words that uses only the figures from the prompt.")
    var suggestion: String
}
#endif

/// Apple's on-device model. It runs on the phone, and nothing is sent anywhere.
enum AppleBrief {
    static let instructions = """
    You write short, calm briefs about one iPhone data plan.
    Use only the figures in the prompt. Never add a number, a date, a fact or a reason that is not in the prompt.
    If a figure is missing, do not mention it.
    Keep the headline to eight words or fewer, the summary to three short sentences, and the suggestion to one sentence.
    Use plain words. No markdown, no lists, no headings, no emoji.
    """

    /// The current state of the on-device model, with a reason when it is not ready.
    static var status: AppleAIStatus {
        guard #available(iOS 26.0, *) else { return .unsupportedOS }
        #if canImport(FoundationModels)
        switch SystemLanguageModel.default.availability {
        case .available:
            return .available
        case .unavailable(let reason):
            switch reason {
            case .deviceNotEligible:
                return .deviceNotEligible
            case .appleIntelligenceNotEnabled:
                return .appleIntelligenceNotEnabled
            case .modelNotReady:
                return .modelNotReady
            @unknown default:
                return .other
            }
        }
        #else
        return .other
        #endif
    }

    static var isAvailable: Bool { status == .available }

    /// Writes a structured brief. Returns nil when the model is off or fails, so the caller
    /// can use the deterministic template. The plain-text retry covers a failed guided reply.
    static func generate(prompt: String) async -> BriefDraft? {
        guard #available(iOS 26.0, *) else { return nil }
        #if canImport(FoundationModels)
        guard case .available = SystemLanguageModel.default.availability else { return nil }

        let session = LanguageModelSession(instructions: instructions)
        let options = GenerationOptions(temperature: 0.35, maximumResponseTokens: 260)

        do {
            let response = try await session.respond(to: prompt,
                                                     generating: GeneratedBrief.self,
                                                     options: options)
            let brief = clean(response.content)
            if brief.summary.isEmpty == false {
                return brief
            }
        } catch {
            // Fall through to one plain-text try.
        }

        do {
            let plainPrompt = prompt + "\n\nWrite two or three short plain-text sentences with only the figures above. No markdown, no lists, no headings, no emoji."
            let response = try await session.respond(to: plainPrompt, options: options)
            let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            guard text.isEmpty == false else { return nil }
            return BriefDraft(headline: "", summary: text, suggestion: "")
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    #if canImport(FoundationModels)
    @available(iOS 26.0, *)
    private static func clean(_ brief: GeneratedBrief) -> BriefDraft {
        BriefDraft(headline: brief.headline.trimmingCharacters(in: .whitespacesAndNewlines),
                   summary: brief.summary.trimmingCharacters(in: .whitespacesAndNewlines),
                   suggestion: brief.suggestion.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    #endif
}
