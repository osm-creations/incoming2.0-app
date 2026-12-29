import Foundation

enum ClipChoice: String, Codable, CaseIterable, Identifiable, Sendable {
    case incoming, notes, calculator

    var id: Self { self }
    var title: String {
        switch self {
        case .incoming: "Incoming"
        case .notes: "Notes"
        case .calculator: "Calculator"
        }
    }
}

struct ClipPreferences: Decodable, Sendable {
    let effects: [ClipChoice]
    let audioDurationMs: Int?
    let screenshotEnabled: Bool?
}

struct NoteDrawing: Codable, Equatable, Sendable {
    var aspectRatio: Double
    // A stroke is a list of [x, y] pairs in thousandths of the canvas size.
    var strokes: [[[Int]]]
}

enum RevealDelay {
    static let defaultSeconds = 5
    static let range = 0...60

    static func seconds(_ value: Int?) -> Int {
        min(max(value ?? defaultSeconds, range.lowerBound), range.upperBound)
    }
}

enum ClipMode: String, Codable, CaseIterable, Identifiable {
    case menu = "MENU"
    case staticNote = "STATIC"
    case directNotes = "DIRECT_NOTES"
    var id: String { rawValue }
    var title: String {
        switch self { case .menu: "Menu Options"; case .staticNote: "Static Note"; case .directNotes: "Direct Notes" }
    }
}

struct ClipConfigSummary: Decodable, Identifiable {
    let id: String
    let publicConfigId: String
    let name: String
    let mode: ClipMode
    let enabled: Int
    let staticText: String?
    let openOverflowInitially: Int
    let capabilityVersion: Int
    let createdAt: String
    let updatedAt: String
    let invocationUrl: String
}

struct ClipConfigsData: Decodable { let configs: [ClipConfigSummary] }
struct ClipConfigCreateRequest: Encodable { let name: String; let mode: ClipMode; let staticText: String?; let openOverflowInitially: Bool; let enabled: Bool }
struct ClipConfigCreateData: Decodable { let config: ClipConfigRaw; let invocationUrl: String }
struct ClipConfigRaw: Decodable {
    let id: String
    let publicConfigId: String
    let name: String
    let mode: ClipMode
    let enabled: Int
    let staticText: String?
    let callerName: String?
    let injectUserId: String?
    let revealDelaySeconds: Int?
    let usesPlainPresentation: Bool?
    let openOverflowInitially: Int
}
struct ClipConfigDetailData: Decodable { let config: ClipConfigRaw; let options: [ClipOptionAdmin]; let invocationUrl: String }
struct ClipOptionAdmin: Decodable, Identifiable { let id: String; let value: String; let displayOrder: Int; let enabled: Int }

struct ClipConfigPatchRequest: Encodable {
    let name: String?
    let mode: ClipMode?
    let staticText: String?
    let openOverflowInitially: Bool?
    let enabled: Bool?
}
struct ClipOptionCreateRequest: Encodable { let value: String; let displayOrder: Int; let enabled: Bool }


struct PrimaryClipData: Decodable {
    let config: ClipConfigRaw
    let invocationUrl: String
    let shortInvocationUrl: String?

    var linkToShare: String { shortInvocationUrl ?? invocationUrl }
}

struct PrimaryClipUpdateRequest: Encodable {
    var staticText: String? = nil
    var callerName: String? = nil
    var injectUserId: String? = nil
    var revealDelaySeconds: Int? = nil
}

struct InjectSelectionData: Decodable {
    let value: String
}

struct ClipBootstrapData: Decodable { let session: ClipSession; let configuration: SpectatorConfiguration }
struct ClipSession: Codable { let id: String; let token: String; let expiresAt: String }
struct SpectatorConfiguration: Decodable {
    let callerName: String?
    let hasInjectUserId: Bool?
    let screenshotEnabled: Bool?
    let revealDelaySeconds: Int?
    let usesPlainPresentation: Bool?
    let name: String
    let mode: ClipMode
    let staticText: String?
    let openOverflowInitially: Bool
    let options: [SpectatorOption]
}
struct SpectatorOption: Decodable, Identifiable { let id: String; let value: String }
struct ClipSelectionRequest: Encodable { let optionId: String }
struct ClipSelectionData: Decodable { let selectedValue: String }
struct ClipStatusRequest: Encodable { let status: String }
struct ClipStateData: Decodable { let revision: Int; let changed: Bool; let status: String; let payload: InjectionPayload? }
struct InjectionPayload: Decodable { let type: String; let text: String }
struct ConsumeRequest: Encodable { let result: String }
