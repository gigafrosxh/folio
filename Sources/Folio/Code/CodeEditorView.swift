import AppKit
import SwiftUI
import FolioCore

final class CodeTextView: NSTextView {
    var blockID: UUID?
    var onHeightChange: ((CGFloat) -> Void)?
    var onRun: (() -> Void)?
    var onFocus: (() -> Void)?
    var onFormat: (() -> Void)?
    var indentUnit = "    "
    var language = "plain"
    var predictionsEnabled: () -> Bool = { false }
    var ghostColor: NSColor = .tertiaryLabelColor
    var completionEnabled: () -> Bool = { true }
    /// Code of earlier linked blocks (same note and language), so completion knows their names.
    var linkedPrelude: () -> String = { "" }
    /// Live session of the note for this language, asked for the names it currently holds.
    var liveKernel: () -> Kernel? = { nil }
    var accentColor: NSColor = .controlAccentColor
    /// The IDE's language server (#401): its items replace the built-in sources; nil means no server for this file.
    var externalCompletions: ((CompletionContext) async -> [CompletionItem]?)?

    func contentHeight(forWidth width: CGFloat) -> CGFloat {
        guard let lm = layoutManager, let tc = textContainer else { return 20 }
        // SwiftUI may ask for a size while the text storage is between beginEditing and endEditing (find and
        // replace all); layout then throws, so answer with the last height until the edit ends (#223).
        if let storage = lm.textStorage, !storage.editedMask.isEmpty { return lastContentHeight ?? 20 }
        // SwiftUI asks again and again at the same few widths (ViewThatFits in the block header measures several
        // times per pass). Measuring rewraps the live text container, which invalidates the layout and asks
        // SwiftUI for yet another pass; on slow Macs that never settled (#223). Same text, same width: same answer.
        let key = HeightKey(
            width: Int(width.rounded()), text: lm.textStorage?.string.hashValue ?? 0,
            length: lm.textStorage?.length ?? 0, font: font?.pointSize ?? 0, ghost: suggestion?.count ?? 0)
        if let cached = heightCache[key] { return cached }
        let h = measureContentHeight(forWidth: width, lm: lm, tc: tc)
        if heightCache.count > 16 { heightCache.removeAll() }
        heightCache[key] = h
        lastContentHeight = h
        return h
    }

    private struct HeightKey: Hashable {
        var width: Int
        var text: Int
        var length: Int
        var font: CGFloat
        var ghost: Int
    }

    private var heightCache: [HeightKey: CGFloat] = [:]
    private var lastContentHeight: CGFloat?

    private func measureContentHeight(forWidth width: CGFloat, lm: NSLayoutManager, tc: NSTextContainer) -> CGFloat {
        let w = max(width - textContainerInset.width * 2, 10)
        // SwiftUI also asks for sizes at widths the view never gets; measure at that width, then put the
        // container back to the real width so the visible text never stays wrapped at a probe width.
        let live = bounds.width > 1 ? max(bounds.width - textContainerInset.width * 2, 10) : w
        defer {
            if abs(tc.containerSize.width - live) > 0.5 { tc.containerSize = NSSize(width: live, height: .greatestFiniteMagnitude) }
        }
        if tc.containerSize.width != w { tc.containerSize = NSSize(width: w, height: .greatestFiniteMagnitude) }
        lm.ensureLayout(for: tc)
        var h = lm.usedRect(for: tc).height
        if lm.extraLineFragmentTextContainer != nil { h = max(h, lm.extraLineFragmentRect.maxY) }
        let lineHeight = (font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)).boundingRectForFont.height
        // Room for the extra lines of a multi-line suggestion.
        let ghostLines = CGFloat(max((suggestion?.components(separatedBy: "\n").count ?? 1) - 1, 0))
        return ceil(max(h, lineHeight) + ghostLines * lm.defaultLineHeight(for: font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)) + textContainerInset.height * 2)
    }

    func reportHeight() { onHeightChange?(contentHeight(forWidth: bounds.width)) }

    override func setFrameSize(_ newSize: NSSize) {
        let old = frame.width
        super.setFrameSize(newSize)
        if abs(old - newSize.width) > 0.5 { reportHeight() }
    }

    override func didChangeText() {
        super.didChangeText()
        reportHeight()
    }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { onFocus?() }
        return ok
    }

    override func resignFirstResponder() -> Bool {
        clearSuggestion()
        hideCompletion()
        return super.resignFirstResponder()
    }

    /// Focusing via accessibility (VoiceOver, automation) must move the real keyboard focus here too.
    override func setAccessibilityFocused(_ focused: Bool) {
        super.setAccessibilityFocused(focused)
        if focused, window?.firstResponder !== self { window?.makeFirstResponder(self) }
    }

    // MARK: Helpers

    private var ns: NSString { string as NSString }
    private func char(at i: Int) -> Character? {
        guard i >= 0, i < ns.length else { return nil }
        return Character(ns.substring(with: NSRange(location: i, length: 1)))
    }
    private var currentLineIndent: String {
        let loc = selectedRange().location
        let para = ns.paragraphRange(for: NSRange(location: loc, length: 0))
        return String(ns.substring(with: para).prefix { $0 == " " || $0 == "\t" })
    }
    private var textBeforeCaretOnLine: String {
        let loc = selectedRange().location
        let para = ns.paragraphRange(for: NSRange(location: loc, length: 0))
        return ns.substring(with: NSRange(location: para.location, length: loc - para.location))
    }

    // MARK: Auto-formatting while typing

    /// Closes brackets and quotes, steps over closers that are already there, wraps a selection in a pair
    /// and pulls a closing bracket typed on an empty line back to the matching indentation.
    override func insertText(_ string: Any, replacementRange: NSRange) {
        let sel = selectedRange()
        guard let ch = singleTypedCharacter(string), replacementRange.location == NSNotFound || replacementRange == sel else {
            super.insertText(string, replacementRange: replacementRange)
            return
        }
        if stepOverCloser(ch, selection: sel) || insertPair(ch, selection: sel, replacementRange: replacementRange) || dedentCloser(ch, selection: sel) { return }
        super.insertText(string, replacementRange: replacementRange)
    }

    private func singleTypedCharacter(_ string: Any) -> Character? {
        guard let s = (string as? String) ?? (string as? NSAttributedString)?.string, s.count == 1 else { return nil }
        return s.first
    }

    private func stepOverCloser(_ ch: Character, selection sel: NSRange) -> Bool {
        guard sel.length == 0, char(at: sel.location) == ch, ")]}\"'`".contains(ch) else { return false }
        setSelectedRange(NSRange(location: sel.location + 1, length: 0))
        return true
    }

    private func quoteMayOpen(_ ch: Character, close: Character, selection sel: NSRange) -> Bool {
        guard ch == close else { return true }
        let afterBoundary = char(at: sel.location - 1).map { !$0.isLetter && !$0.isNumber } ?? true
        return afterBoundary && (ch != "'" || CodeStyle.autoClosesSingleQuote(language))
    }

    /// Wraps a selection in the pair, or inserts both halves when what follows allows it.
    private func insertPair(_ ch: Character, selection sel: NSRange, replacementRange: NSRange) -> Bool {
        guard let close = CodeStyle.pairs[ch], quoteMayOpen(ch, close: close, selection: sel) else { return false }
        if sel.length > 0 {
            let inner = ns.substring(with: sel)
            super.insertText(String(ch) + inner + String(close), replacementRange: sel)
            setSelectedRange(NSRange(location: sel.location + 1, length: (inner as NSString).length))
            return true
        }
        guard char(at: sel.location).map({ $0.isWhitespace || ")]},;:".contains($0) }) ?? true else { return false }
        super.insertText(String(ch) + String(close), replacementRange: replacementRange)
        setSelectedRange(NSRange(location: selectedRange().location - 1, length: 0))
        return true
    }

    /// A closing bracket typed on an empty line moves back one level.
    private func dedentCloser(_ ch: Character, selection sel: NSRange) -> Bool {
        let before = textBeforeCaretOnLine
        guard "}])".contains(ch), sel.length == 0, !before.isEmpty, before.allSatisfy({ $0 == " " || $0 == "\t" }) else { return false }
        let lineStart = sel.location - (before as NSString).length
        let newIndent = String(before.dropLast(min(indentUnit.count, before.count)))
        super.insertText(newIndent + String(ch), replacementRange: NSRange(location: lineStart, length: sel.location - lineStart))
        return true
    }

    override func deleteBackward(_ sender: Any?) {
        let sel = selectedRange()
        if sel.length == 0, let prev = char(at: sel.location - 1), let next = char(at: sel.location),
            CodeStyle.pairs[prev] == next
        {
            // Remove an empty pair in one go.
            let range = NSRange(location: sel.location - 1, length: 2)
            if shouldChangeText(in: range, replacementString: "") {
                textStorage?.replaceCharacters(in: range, with: "")
                didChangeText()
                setSelectedRange(NSRange(location: sel.location - 1, length: 0))
            }
            return
        }
        // Backspace in leading whitespace removes a whole indentation unit.
        let before = textBeforeCaretOnLine
        if sel.length == 0, !before.isEmpty, before.allSatisfy({ $0 == " " }), indentUnit != "\t" {
            let n = ((before.count - 1) % indentUnit.count) + 1
            let range = NSRange(location: sel.location - n, length: n)
            if shouldChangeText(in: range, replacementString: "") {
                textStorage?.replaceCharacters(in: range, with: "")
                didChangeText()
            }
            return
        }
        super.deleteBackward(sender)
    }

    override func insertNewline(_ sender: Any?) {
        // ⇧↩ runs the block (like a notebook cell).
        if NSApp.currentEvent?.type == .keyDown, NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
            hideCompletion()
            onRun?()
            return
        }
        if acceptCompletion() { return }
        let loc = selectedRange().location
        let before = textBeforeCaretOnLine
        let indent = String(before.prefix { $0 == " " || $0 == "\t" })
        let trimmed = before.trimmingCharacters(in: .whitespaces)
        var inner = indent
        if let last = trimmed.last, "{[(:".contains(last) { inner += indentUnit }
        // Python: a block ends after return/pass/break/continue/raise.
        if language == "python", let word = trimmed.split(separator: " ").first,
            ["return", "pass", "break", "continue", "raise"].contains(String(word))
        {
            inner = String(inner.dropLast(min(indentUnit.count, inner.count)))
        }
        if let prev = char(at: loc - 1), let next = char(at: loc), CodeStyle.pairs[prev] == next, "{[(".contains(prev) {
            // Between a pair: put the closer on its own line.
            super.insertNewline(sender)
            insertText(inner + "\n" + indent, replacementRange: selectedRange())
            setSelectedRange(NSRange(location: selectedRange().location - 1 - (indent as NSString).length, length: 0))
            return
        }
        super.insertNewline(sender)
        insertText(inner, replacementRange: selectedRange())
    }

    override func insertTab(_ sender: Any?) {
        if acceptCompletion() { return }
        if acceptSuggestion() { return }
        let sel = selectedRange()
        if sel.length > 0 {
            shiftLines(by: 1)
            return
        }
        insertText(indentUnit, replacementRange: sel)
    }

    override func insertBacktab(_ sender: Any?) { shiftLines(by: -1) }

    override func cancelOperation(_ sender: Any?) {
        if completion.isVisible {
            hideCompletion()
            return
        }
        if suggestion != nil {
            clearSuggestion()
            return
        }
        super.cancelOperation(sender)
    }

    /// Esc arrives as `complete(_:)` in NSTextView: close our list or suggestion, or open the list.
    override func complete(_ sender: Any?) {
        if completion.isVisible {
            hideCompletion()
            return
        }
        if suggestion != nil {
            clearSuggestion()
            return
        }
        triggerCompletion(manual: true)
    }

    override func moveUp(_ sender: Any?) {
        if completion.isVisible {
            completion.move(-1)
            return
        }
        super.moveUp(sender)
    }

    override func moveDown(_ sender: Any?) {
        if completion.isVisible {
            completion.move(1)
            return
        }
        super.moveDown(sender)
    }

    private func shiftLines(by direction: Int) {
        let para = ns.paragraphRange(for: selectedRange())
        var out: [String] = []
        ns.substring(with: para).components(separatedBy: "\n").forEach { line in
            if direction > 0 {
                out.append(line.isEmpty ? line : indentUnit + line)
            } else {
                var l = Substring(line)
                var removed = 0
                while removed < indentUnit.count, l.first == " " {
                    l = l.dropFirst()
                    removed += 1
                }
                if removed == 0, l.first == "\t" { l = l.dropFirst() }
                out.append(String(l))
            }
        }
        let replacement = out.joined(separator: "\n")
        guard shouldChangeText(in: para, replacementString: replacement) else { return }
        textStorage?.replaceCharacters(in: para, with: replacement)
        didChangeText()
        setSelectedRange(NSRange(location: para.location, length: (replacement as NSString).length))
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command), event.keyCode == 36 {  // ⌘↩
            onRun?()
            return true
        }
        if event.modifierFlags.contains(.control), event.charactersIgnoringModifiers == " " {  // ⌃Space
            triggerCompletion(manual: true)
            return true
        }
        if event.modifierFlags.contains([.option, .shift]), event.charactersIgnoringModifiers?.lowercased() == "f" {  // ⌥⇧F
            onFormat?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    // MARK: Code prediction (Apple Intelligence)

    private(set) var suggestion: String?
    private var suggestionLocation = 0
    private var predictionTask: Task<Void, Never>?

    func clearSuggestion() {
        predictionTask?.cancel()
        if suggestion != nil {
            suggestion = nil
            needsDisplay = true
            reportHeight()
        }
    }

    /// Asks the on-device model how the code continues once typing pauses at the end of a line.
    func schedulePrediction() {
        clearSuggestion()
        guard predictionsEnabled(), window?.firstResponder === self, !hasMarkedText(), !completion.isVisible else { return }
        let sel = selectedRange()
        guard sel.length == 0, sel.location > 0 else { return }
        let atLineEnd = sel.location == ns.length || char(at: sel.location) == "\n"
        guard atLineEnd else { return }
        let before = ns.substring(to: sel.location)
        guard before.trimmingCharacters(in: .whitespacesAndNewlines).count >= 3 else { return }
        let after = ns.substring(from: sel.location)
        let lang = language
        let location = sel.location
        let linePrefix = textBeforeCaretOnLine
        predictionTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled,
                let text = await TextPredictor.suggestCode(before: before, after: after, language: lang, linePrefix: linePrefix),
                !Task.isCancelled, let self, self.selectedRange() == NSRange(location: location, length: 0)
            else { return }
            self.suggestion = text
            self.suggestionLocation = location
            self.needsDisplay = true
            self.reportHeight()
        }
    }

    var isSuggestionAnchoredAtCursor: Bool { selectedRange() == NSRange(location: suggestionLocation, length: 0) }

    private func acceptSuggestion() -> Bool {
        guard let s = suggestion, isSuggestionAnchoredAtCursor else { return false }
        suggestion = nil
        // Continuation lines follow the indentation of the line being completed, using this language's unit.
        var text = CodeStyle.reindent(s, baseIndent: currentLineIndent)
        if indentUnit != "\t" { text = text.replacingOccurrences(of: "\t", with: indentUnit) }
        insertTextWithoutPairing(text)
        return true
    }

    private func insertTextWithoutPairing(_ text: String) {
        let sel = selectedRange()
        guard shouldChangeText(in: sel, replacementString: text) else { return }
        textStorage?.replaceCharacters(in: sel, with: NSAttributedString(string: text, attributes: typingAttributes))
        didChangeText()
        setSelectedRange(NSRange(location: sel.location + (text as NSString).length, length: 0))
    }

    // MARK: Autocomplete list (IDE-style)

    let completion = CompletionPopup()
    private var completionTask: Task<Void, Never>?
    private var completionAnchor = 0

    /// Called after every edit: opens the list after `.`/`::`/`->` or once an identifier has 2+ characters,
    /// and refines it while it is open.
    func textChangedForCompletion() {
        guard completionEnabled() else { return }
        let ctx = CompletionContext(code: string, offset: selectedRange().location, language: language)
        if completion.isVisible { narrowVisibleCompletion() }
        if ctx.opensCompletionList(whileVisible: completion.isVisible) { triggerCompletion(manual: false) }
    }

    /// Narrows the visible list right away, so a fast Enter never takes an entry that no longer matches.
    private func narrowVisibleCompletion() {
        let caret = selectedRange().location
        guard caret >= completionAnchor, caret - completionAnchor <= ns.length else {
            hideCompletion()
            return
        }
        let typed = ns.substring(with: NSRange(location: completionAnchor, length: caret - completionAnchor))
        let narrowed = CompletionFilter.filter(completion.model.items, prefix: typed)
        if narrowed.isEmpty || !CompletionContext.isIdentifierText(typed) {
            hideCompletion()
        } else {
            completion.model.items = narrowed
            completion.model.prefix = typed
            completion.model.selection = 0
        }
    }

    func triggerCompletion(manual: Bool) {
        completionTask?.cancel()
        let sel = selectedRange()
        guard sel.length == 0 else {
            hideCompletion()
            return
        }
        let ctx = CompletionContext(code: string, offset: sel.location, language: language)
        // Typing a non-identifier character (space, operator) closes the list.
        if !manual, ctx.prefix.isEmpty, ctx.receiver == nil {
            hideCompletion()
            return
        }
        let location = sel.location
        completionTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(manual ? 0 : 90))
            guard !Task.isCancelled else { return }
            var items = await self?.completions(for: ctx) ?? []
            if items.isEmpty, ctx.receiver != nil, !Task.isCancelled {
                // Language servers may still be parsing imports right after start; ask once more.
                try? await Task.sleep(for: .milliseconds(900))
                guard !Task.isCancelled else { return }
                items = await self?.completions(for: ctx) ?? []
            }
            guard !Task.isCancelled, let self, self.selectedRange().location == location else { return }
            self.showCompletion(items, prefix: ctx.prefix, anchor: location - (ctx.prefix as NSString).length)
        }
    }

    /// Completion sources plus what linked blocks define: the live session's names first, then the
    /// engine run on the earlier blocks' code followed by this block.
    private func completions(for ctx: CompletionContext) async -> [CompletionItem] {
        if let external = externalCompletions, let items = await external(ctx) {
            return CompletionFilter.filter(items, prefix: ctx.prefix)
        }
        let prelude = linkedPrelude()
        var combined = ctx
        if !prelude.isEmpty {
            combined = CompletionContext(code: prelude + "\n" + ctx.code, offset: (prelude as NSString).length + 1 + ctx.offset, language: ctx.language)
        }
        var items = await CompletionEngine.shared.complete(combined)
        if let kernel = liveKernel() {
            let names = await kernel.complete(receiver: ctx.receiver)
            let live = names.map { CompletionItem(label: $0, kind: ctx.receiver == nil ? .variable : .property, detail: "Sitzung") }
            items = CompletionFilter.filter(live + items, prefix: ctx.prefix)
        }
        return items
    }

    private func showCompletion(_ items: [CompletionItem], prefix: String, anchor: Int) {
        guard let window, !items.isEmpty else {
            hideCompletion()
            return
        }
        completionAnchor = anchor
        clearSuggestion()
        completion.model.accent = Color(nsColor: accentColor)
        completion.model.font = font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
        completion.model.onAccept = { [weak self] item in self?.accept(item) }
        // Anchor the list under the start of the word being completed.
        let measureFont = font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
        let lineStart = ns.paragraphRange(for: NSRange(location: anchor, length: 0)).location
        let lineText = ns.substring(with: NSRange(location: lineStart, length: anchor - lineStart)).replacingOccurrences(of: "\t", with: "    ")
        let x =
            textContainerOrigin.x + (textContainer?.lineFragmentPadding ?? 0)
            + (lineText as NSString).size(withAttributes: [.font: measureFont]).width
        var lineBottom = textContainerOrigin.y
        if let lm = layoutManager, ns.length > 0 {
            let glyph = lm.glyphIndexForCharacter(at: max(min(anchor, ns.length - 1), 0))
            lineBottom += lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).maxY
            if anchor >= ns.length, ns.hasSuffix("\n") { lineBottom = textContainerOrigin.y + lm.extraLineFragmentRect.maxY }
        }
        let inWindow = convert(NSPoint(x: x, y: lineBottom), to: nil)
        completion.show(items: items, prefix: prefix, at: window.convertPoint(toScreen: inWindow), in: window)
    }

    func hideCompletion() {
        completionTask?.cancel()
        completion.hide()
    }

    private func acceptCompletion() -> Bool {
        guard completion.isVisible, let item = completion.selectedItem else { return false }
        // Only accept an entry that still matches what was typed since the list opened.
        let caret = selectedRange().location
        let typed = caret >= completionAnchor ? ns.substring(with: NSRange(location: completionAnchor, length: caret - completionAnchor)) : ""
        guard typed.isEmpty || item.label.lowercased().contains(typed.lowercased()) else {
            hideCompletion()
            return false
        }
        accept(item)
        return true
    }

    private func accept(_ item: CompletionItem) {
        hideCompletion()
        let caret = selectedRange().location
        let range = NSRange(location: min(completionAnchor, caret), length: max(caret - completionAnchor, 0))
        var text = item.insertText
        var caretBack = 0
        // Methods: add the closing parenthesis and place the cursor inside when arguments are expected.
        if text.hasSuffix("(") {
            text += ")"
            caretBack = 1
        }
        guard shouldChangeText(in: range, replacementString: text) else { return }
        textStorage?.replaceCharacters(in: range, with: NSAttributedString(string: text, attributes: typingAttributes))
        didChangeText()
        setSelectedRange(NSRange(location: range.location + (text as NSString).length - caretBack, length: 0))
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let s = suggestion, isSuggestionAnchoredAtCursor, let lm = layoutManager else { return }
        // Code is monospaced: the caret sits after the line's text, measured with the editor font.
        let measureFont = self.font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
        let left = textContainerOrigin.x + (textContainer?.lineFragmentPadding ?? 0)
        let lineBefore = textBeforeCaretOnLine.replacingOccurrences(of: "\t", with: "    ")
        let caretX = left + (lineBefore as NSString).size(withAttributes: [.font: measureFont]).width
        let font = self.font ?? .monospacedSystemFont(ofSize: 13, weight: .regular)
        let lineHeight = lm.defaultLineHeight(for: font)
        var top: CGFloat
        if suggestionLocation > 0, char(at: suggestionLocation - 1) != "\n" {
            let glyph = lm.glyphIndexForCharacter(at: suggestionLocation - 1)
            top = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).minY + textContainerOrigin.y
        } else {
            top = lm.extraLineFragmentRect.minY + textContainerOrigin.y
        }
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ghostColor]
        let base = currentLineIndent
        for (i, line) in CodeStyle.reindent(s, baseIndent: base).components(separatedBy: "\n").enumerated() {
            let x = i == 0 ? caretX : left
            NSAttributedString(string: line, attributes: attrs).draw(at: NSPoint(x: x, y: top + CGFloat(i) * lineHeight))
        }
    }
}

/// Line-number gutter drawn next to a `CodeTextView`, using the text view's line fragments so wrapped lines line up.
final class LineNumberGutter: NSView {
    weak var textView: CodeTextView?
    var color: NSColor = .tertiaryLabelColor
    var font: NSFont = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let tv = textView, let lm = tv.layoutManager, let tc = tv.textContainer else { return }
        let ns = tv.string as NSString
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let offset = tv.textContainerOrigin.y + tv.frame.minY - frame.minY
        var line = 1
        var charIndex = 0
        func drawNumber(_ n: Int, at y: CGFloat, height: CGFloat) {
            let s = "\(n)" as NSString
            let size = s.size(withAttributes: attrs)
            s.draw(at: NSPoint(x: bounds.width - size.width - 8, y: y + (height - size.height) / 2), withAttributes: attrs)
        }
        if ns.length == 0 {
            drawNumber(1, at: offset, height: tv.font?.boundingRectForFont.height ?? 16)
            return
        }
        while charIndex < ns.length {
            let glyphRange = lm.glyphRange(forCharacterRange: NSRange(location: charIndex, length: 1), actualCharacterRange: nil)
            let rect = lm.lineFragmentRect(forGlyphAt: glyphRange.location, effectiveRange: nil)
            drawNumber(line, at: rect.minY + offset, height: rect.height)
            charIndex = NSMaxRange(ns.paragraphRange(for: NSRange(location: charIndex, length: 0)))
            line += 1
        }
        if ns.hasSuffix("\n") {
            let rect = lm.extraLineFragmentRect
            if rect.height > 0 { drawNumber(line, at: rect.minY + offset, height: rect.height) }
        }
        _ = tc
    }
}

final class CodeEditorContainer: NSView {
    let textView: CodeTextView
    let gutter = LineNumberGutter()
    var showsGutter = true {
        didSet {
            needsLayout = true
            gutter.isHidden = !showsGutter
        }
    }
    var gutterWidth: CGFloat = 36

    init(textView: CodeTextView) {
        self.textView = textView
        super.init(frame: .zero)
        gutter.textView = textView
        addSubview(gutter)
        addSubview(textView)
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        let g = showsGutter ? gutterWidth : 0
        gutter.frame = NSRect(x: 0, y: 0, width: g, height: bounds.height)
        textView.frame = NSRect(x: g, y: 0, width: bounds.width - g, height: bounds.height)
        gutter.needsDisplay = true
    }

    func contentHeight(forWidth width: CGFloat) -> CGFloat {
        textView.contentHeight(forWidth: width - (showsGutter ? gutterWidth : 0))
    }
}

struct CodeEditorView: NSViewRepresentable {
    @ObservedObject var block: BlockModel
    @Binding var height: CGFloat
    var codeTheme: CodeTheme
    var font: NSFont
    var showLineNumbers: Bool
    var onChange: () -> Void
    var onRun: () -> Void
    var onFocus: () -> Void
    var onFormat: () -> Void = {}
    /// Read-only files in the IDE (#397): selectable and searchable, not editable.
    var editable = true
    /// Completions from the project's language server (#401).
    var externalCompletions: ((CompletionContext) async -> [CompletionItem]?)? = nil
    var linkedPrelude: () -> String = { "" }
    var liveKernel: () -> Kernel? = { nil }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> CodeEditorContainer {
        let lm = NSLayoutManager()
        block.storage.addLayoutManager(lm)
        let tc = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        tc.widthTracksTextView = true
        lm.addTextContainer(tc)
        let tv = CodeTextView(frame: NSRect(x: 0, y: 0, width: 100, height: 30), textContainer: tc)
        tv.isRichText = false
        tv.allowsUndo = true
        tv.drawsBackground = false
        tv.isVerticallyResizable = false
        tv.isHorizontallyResizable = false
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false
        tv.isGrammarCheckingEnabled = false
        tv.smartInsertDeleteEnabled = false
        if #available(macOS 14.0, *) { tv.inlinePredictionType = .no }
        tv.usesFindBar = true
        tv.textContainerInset = NSSize(width: 6, height: 10)
        tv.setAccessibilityLabel("Code-Editor")
        if #available(macOS 15.0, *) { tv.writingToolsBehavior = .none }
        tv.setAccessibilityRole(.textArea)
        tv.delegate = context.coordinator
        tv.blockID = block.id
        FormattingController.shared.registerCode(tv, for: block.id)
        let container = CodeEditorContainer(textView: tv)
        apply(to: container, context: context, force: true)
        DispatchQueue.main.async { tv.reportHeight() }
        return container
    }

    func updateNSView(_ container: CodeEditorContainer, context: Context) {
        context.coordinator.parent = self
        apply(to: container, context: context, force: false)
    }

    private func apply(to container: CodeEditorContainer, context: Context, force: Bool) {
        let tv = container.textView
        tv.onHeightChange = { h in if abs(h - height) > 0.5 { DispatchQueue.main.async { height = h } } }
        tv.onRun = onRun
        tv.onFocus = onFocus
        tv.onFormat = onFormat
        tv.language = block.language
        tv.indentUnit = CodeStyle.indentUnit(for: block.language)
        tv.predictionsEnabled = { [theme = ThemeManager.shared] in theme.settings.aiPredictions && theme.settings.codePredictions }
        tv.ghostColor = codeTheme.foregroundColor.withAlphaComponent(0.38)
        tv.completionEnabled = { ThemeManager.shared.settings.codeCompletion }
        tv.linkedPrelude = linkedPrelude
        tv.liveKernel = liveKernel
        tv.accentColor = ThemeManager.shared.accentNSColor
        container.showsGutter = showLineNumbers
        tv.externalCompletions = externalCompletions
        if tv.isEditable != editable { tv.isEditable = editable }
        container.gutter.font = .monospacedDigitSystemFont(ofSize: max(font.pointSize - 2, 9), weight: .regular)
        container.gutter.color = codeTheme.color(for: .comment).withAlphaComponent(0.7)
        let key = "\(codeTheme.id)|\(codeTheme.hashValue)|\(font.fontName)|\(font.pointSize)|\(block.language)|\(block.revision)"
        if force || key != context.coordinator.styleKey {
            context.coordinator.styleKey = key
            tv.font = font
            tv.textColor = codeTheme.foregroundColor
            tv.insertionPointColor = codeTheme.foregroundColor
            tv.selectedTextAttributes = [.backgroundColor: codeTheme.color(for: .keyword).withAlphaComponent(0.25)]
            tv.typingAttributes = [.font: font, .foregroundColor: codeTheme.foregroundColor]
            context.coordinator.highlight(tv, full: true)
            tv.reportHeight()
        }
        container.gutter.needsDisplay = true
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: CodeEditorContainer, context: Context) -> CGSize? {
        guard let w = proposal.width, w > 0, w.isFinite else { return nil }
        let h = nsView.contentHeight(forWidth: w)
        // Only measurements at the real width may drive the stored height; probes at other widths must not.
        if abs(w - nsView.bounds.width) < 1, abs(h - height) > 0.5 { DispatchQueue.main.async { height = h } }
        return CGSize(width: w, height: h)
    }

    static func dismantleNSView(_ container: CodeEditorContainer, coordinator: Coordinator) {
        if let lm = container.textView.layoutManager { container.textView.textStorage?.removeLayoutManager(lm) }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: CodeEditorView

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = notification.object as? CodeTextView else { return }
            // Clicking elsewhere closes the list (typing keeps it, the text change refreshes it).
            if tv.completion.isVisible, NSApp.currentEvent?.type == .leftMouseDown { tv.hideCompletion() }
            guard tv.suggestion != nil else { return }
            if tv.selectedRange().length > 0 || !tv.isSuggestionAnchoredAtCursor { tv.clearSuggestion() }
        }
        var styleKey = ""
        init(_ parent: CodeEditorView) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? CodeTextView else { return }
            highlight(tv)
            (tv.superview as? CodeEditorContainer)?.gutter.needsDisplay = true
            parent.onChange()
            tv.textChangedForCompletion()
            tv.schedulePrediction()
        }

        /// Text and tokens of the last colouring, to recolour only what an edit changed (#221).
        private var lastText: NSString?
        private var lastTokens: [Token] = []
        private var lastStyle = ""

        /// Colours the block; after an edit only the changed lines (a full pass when language, theme or font changed).
        func highlight(_ tv: NSTextView, full forceFull: Bool = false) {
            guard let ts = tv.textStorage else { return }
            let theme = parent.codeTheme
            let text = ts.string as NSString
            let tokens = SyntaxHighlighter.tokens(in: ts.string, language: Languages.spec(for: parent.block.language))
            let style = parent.block.language + "|" + parent.font.description + "|" + theme.foregroundColor.description
            var span = NSRange(location: 0, length: ts.length)
            if !forceFull, style == lastStyle, let old = lastText {
                guard let changed = HighlightDiff.span(oldText: old, newText: text, oldTokens: lastTokens, newTokens: tokens) else {
                    lastText = text.copy() as? NSString
                    return
                }
                span = text.paragraphRange(for: changed)
            }
            lastText = text.copy() as? NSString
            lastTokens = tokens
            lastStyle = style
            ts.beginEditing()
            ts.setAttributes([.font: parent.font, .foregroundColor: theme.foregroundColor], range: span)
            let italic = NSFontManager.shared.convert(parent.font, toHaveTrait: .italicFontMask)
            for t in tokens where NSMaxRange(t.range) <= ts.length && NSIntersectionRange(t.range, span).length > 0 {
                let r = NSIntersectionRange(t.range, span)
                ts.addAttribute(.foregroundColor, value: theme.color(for: t.kind), range: r)
                if t.kind == .comment { ts.addAttribute(.font, value: italic, range: r) }
            }
            ts.endEditing()
        }
    }
}
