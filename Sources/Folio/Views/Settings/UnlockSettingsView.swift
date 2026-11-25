import SwiftUI
import FolioCore

/// „Zusatzfunktionen“: enter, check and remove the unlock key (#395).
struct UnlockSettingsView: View {
    @ObservedObject private var access = ProAccess.shared
    @State private var input = ""
    @State private var message: String?
    @State private var failed = false

    private static let dateFormat: Date.FormatStyle = .dateTime.day().month(.wide).year()

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Zusatzfunktionen", systemImage: "key").font(.headline)
                    Text(
                        "Folio bleibt ohne Key voll nutzbar. Die Zusatzfunktionen ab Version 1.12 brauchen einen persönlichen Freischalt-Key. Er gilt für eine begrenzte Zeit und muss danach neu angefragt werden."
                    )
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }
            Section("Status") { statusRow }
            Section {
                TextField("Key einfügen (100 Zeichen)", text: $input, axis: .vertical)
                    .font(.system(.body, design: .monospaced))
                    .lineLimit(2...4)
                    .accessibilityLabel("Freischalt-Key")
                HStack {
                    Button("Freischalten") { unlock() }
                        .disabled(input.allSatisfy(\.isWhitespace))
                        .keyboardShortcut(.defaultAction)
                    if access.status != nil {
                        Button("Key entfernen", role: .destructive) { removeKey() }
                    }
                }
                if let message {
                    Text(message).font(.callout).foregroundStyle(failed ? .red : .green)
                }
            } header: {
                Text(access.status == nil ? "Key eingeben" : "Neuen Key eingeben")
            } footer: {
                Text("Der Key wird nur auf diesem Mac gespeichert und bleibt bei Updates erhalten.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { access.refresh() }
    }

    @ViewBuilder private var statusRow: some View {
        switch access.status {
        case nil:
            Label("Nicht freigeschaltet", systemImage: "lock").foregroundStyle(.secondary)
        case .valid(let key)?:
            Label("Freigeschaltet bis \(key.expires.formatted(Self.dateFormat))", systemImage: "lock.open").foregroundStyle(.green)
        case .expired(let key)?:
            Label("Abgelaufen am \(key.expires.formatted(Self.dateFormat)) – bitte einen neuen Key anfragen", systemImage: "clock.badge.exclamationmark")
                .foregroundStyle(.orange)
        case .revoked?:
            Label("Dieser Key wurde gesperrt", systemImage: "xmark.octagon").foregroundStyle(.red)
        case .invalid?:
            Label("Der gespeicherte Key ist ungültig", systemImage: "exclamationmark.triangle").foregroundStyle(.red)
        }
    }

    private func unlock() {
        do {
            switch try access.enter(input) {
            case .valid(let key):
                (message, failed) = ("Freigeschaltet bis \(key.expires.formatted(Self.dateFormat)).", false)
                input = ""
            case .expired(let key):
                (message, failed) = ("Dieser Key ist am \(key.expires.formatted(Self.dateFormat)) abgelaufen.", true)
            case .revoked:
                (message, failed) = ("Dieser Key wurde gesperrt.", true)
            case .invalid:
                (message, failed) = ("Das ist kein gültiger Key. Bitte genau so einfügen, wie du ihn bekommen hast.", true)
            }
        } catch {
            (message, failed) = ("Der Key konnte nicht gespeichert werden: \(error.localizedDescription)", true)
        }
    }

    private func removeKey() {
        do {
            try access.remove()
            (message, failed) = ("Key entfernt.", false)
        } catch {
            (message, failed) = ("Der Key konnte nicht entfernt werden: \(error.localizedDescription)", true)
        }
    }
}
