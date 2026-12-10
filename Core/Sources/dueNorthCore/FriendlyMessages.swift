import Foundation

extension ActionOutcome {
    /// Library error text turned into something readable in the widget.
    public var friendlyFailures: [String] {
        return failures.map { raw in
            switch raw.uppercased() {
            case "ON HOLD": return "Someone else has this on hold, so it can't be renewed."
            default: return raw
            }
        }
    }
}
