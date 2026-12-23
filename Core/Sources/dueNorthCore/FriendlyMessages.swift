import Foundation

extension ActionOutcome {
    /// The library's own wording, lightly framed. We don't guess at causes.
    public var friendlyFailures: [String] {
        return failures.map { raw in
            switch raw.uppercased() {
            case "ON HOLD": return "Can't renew — other people are waiting in line for this one."
            default: return raw
            }
        }
    }
}
