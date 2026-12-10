import Foundation

// Compile with Sources/IncomingClip/App/ClipInvocation.swift and run the executable.
@main
enum SpectatorInvocationChecks {
    static func main() {
        let base = URL(string: "https://incoming.example")!
        let token = "AbCdEf0123456789_-Test"
        let call = SpectatorInvocation.call(ClipInvocation(
            shortToken: token, publicUserId: nil, publicConfigId: nil, capability: nil))
        func check(_ path: String, _ expected: SpectatorInvocation?) {
            let url = URL(string: path, relativeTo: base)!.absoluteURL
            precondition(SpectatorInvocation(url: url, publicBaseURL: base) == expected,
                         "Unexpected route for \(path)")
        }

        check("/c/\(token)", call)
        check("/c/\(token)?utm_source=tag", call)
        for effect in [SpectatorEffect.calculator, .notes] {
            let invocation = SpectatorInvocation.effect(EffectInvocation(effect: effect, token: token))
            check("/\(effect.rawValue)/\(token)", invocation)
            check("/c/\(effect.rawValue)/\(token)", invocation)
            check("/c/\(effect.rawValue)/\(token)?t=xyz", .call(ClipInvocation(
                shortToken: nil, publicUserId: effect.rawValue, publicConfigId: token, capability: "xyz")))
            check("/c/\(effect.rawValue)/\(token)?t=", nil)
            check("/\(effect.rawValue)/short", nil)
        }
        check("/c/user/config?t=signed", .call(ClipInvocation(
            shortToken: nil, publicUserId: "user", publicConfigId: "config", capability: "signed")))
        check("/c/user/config", nil)
        check("/other/\(token)", nil)
        check("/other/c/\(token)", nil)
        check("/calculator/\(token)/extra", nil)
        check("/notes", nil)
        check("http://incoming.example/notes/\(token)", nil)
        check("https://wrong.example/notes/\(token)", nil)
        check("https://incoming.example:8443/c/\(token)", nil)
        check("https://other@incoming.example/calculator/\(token)", nil)
        print("Call, Notes Peek and Calculator invocation checks passed.")
    }
}
