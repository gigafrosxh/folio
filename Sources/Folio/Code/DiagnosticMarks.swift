import AppKit
import FolioCore

/// Error and warning lines of a code editor (red or orange background, message as tooltip); used by code blocks
/// and the IDE (#30, #401).
@MainActor
enum DiagnosticMarks {
    static func apply(_ block: BlockModel) {
        guard let tv = FormattingController.shared.codeView(for: block.id), tv.textStorage === block.storage,
            let lm = tv.layoutManager
        else { return }
        let ns = tv.string as NSString
        let all = NSRange(location: 0, length: ns.length)
        lm.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
        lm.removeTemporaryAttribute(.toolTip, forCharacterRange: all)
        for d in block.diagnostics {
            guard let r = lineRange(d.line, in: ns) else { continue }
            let color = d.severity == .error ? NSColor.systemRed : NSColor.systemOrange
            lm.addTemporaryAttributes([.backgroundColor: color.withAlphaComponent(0.22), .toolTip: d.message], forCharacterRange: r)
        }
    }

    /// The range of a 1-based line, or nil past the end.
    static func lineRange(_ line: Int, in ns: NSString) -> NSRange? {
        var current = 1, start = 0
        while current < line {
            let r = ns.range(of: "\n", range: NSRange(location: start, length: ns.length - start))
            guard r.location != NSNotFound else { return nil }
            start = r.location + 1
            current += 1
        }
        guard start <= ns.length else { return nil }
        return ns.lineRange(for: NSRange(location: start, length: 0))
    }
}
