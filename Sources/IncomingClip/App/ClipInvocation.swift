import Foundation

/// The body accepted by the existing Call bootstrap endpoint.
struct ClipInvocation: Encodable, Equatable {
    let shortToken: String?
    let publicUserId: String?
    let publicConfigId: String?
    let capability: String?
}

enum SpectatorEffect: String {
    case calculator, notes
}

struct EffectInvocation: Equatable, Encodable {
    let effect: SpectatorEffect
    private let shortToken: String?
    private let invocation: ClipInvocation?

    // The effect goes in the API path. The body carries either an older
    // effect-specific token or the complete original Incoming credentials.
    private enum CodingKeys: String, CodingKey { case shortToken, invocation }

    init(effect: SpectatorEffect, token: String) {
        self.effect = effect
        self.shortToken = token
        self.invocation = nil
    }

    init(effect: SpectatorEffect, invocation: ClipInvocation) {
        self.effect = effect
        self.shortToken = nil
        self.invocation = invocation
    }
}

enum SpectatorInvocation: Equatable {
    case call(ClipInvocation)
    case effect(EffectInvocation)

    static var publicBaseURL: URL? {
        (Bundle.main.object(forInfoDictionaryKey: "PUBLIC_BASE_URL") as? String)
            .flatMap(URL.init(string:))
    }

    init?(url: URL, publicBaseURL: URL? = Self.publicBaseURL) {
        guard let base = publicBaseURL, let host = base.host,
              url.scheme?.lowercased() == "https", url.host?.lowercased() == host.lowercased(),
              url.port == base.port, url.user == nil, url.password == nil,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let parts = url.pathComponents.filter { $0 != "/" }

        // A signed Call tag can contain an account named "calculator" or "notes".
        let signature = components.queryItems?.first { $0.name == "t" }
        if parts.first == "c", parts.count == 3, let signature {
            guard let token = signature.value, !token.isEmpty else { return nil }
            self = .call(ClipInvocation(shortToken: nil, publicUserId: parts[1],
                                        publicConfigId: parts[2], capability: token))
            return
        }

        guard let token = parts.last, token.utf8.count == 22,
              token.utf8.allSatisfy({ (65...90).contains($0) || (97...122).contains($0) ||
                  (48...57).contains($0) || $0 == 45 || $0 == 95 }) else { return nil }
        if parts.count == 2, parts[0] == "c" {
            self = .call(ClipInvocation(shortToken: token, publicUserId: nil,
                                        publicConfigId: nil, capability: nil))
            return
        }

        // Both the independent experience prefixes and previously written effect tags work.
        let route = parts.first == "c" ? parts.dropFirst() : parts[...]
        guard signature == nil, route.count == 2, let name = route.first,
              let effect = SpectatorEffect(rawValue: name) else { return nil }
        self = .effect(EffectInvocation(effect: effect, token: token))
    }
}
