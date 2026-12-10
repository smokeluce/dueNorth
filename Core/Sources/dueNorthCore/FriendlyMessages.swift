import Foundation

extension ActionOutcome {
    /// The library's own wording, lightly framed. We don't guess at causes.
    public var friendlyFailures: [String] {
        return failures.map { raw in
            switch raw.uppercased() {
            case "ON HOLD": return "The library wouldn't renew this one (it said: ON HOLD)."
            default: return raw
            }
        }
    }
}
