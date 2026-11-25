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
            Section("Status") {
                statusRow
                if access.state != .none {
                    Button("Jetzt online prüfen") { Task { await access.recheck() } }.disabled(access.isChecking)
                }
            }
            keySection
        }
        .formStyle(.grouped)
        .onAppear { access.evaluate() }
    }

    private var keySection: some View {
        Section {
            TextField("Key einfügen (100 Zeichen)", text: $input, axis: .vertical)
                .font(.system(.body, design: .monospaced))
                .lineLimit(2...4)
                .accessibilityLabel("Freischalt-Key")
            HStack {
                Button("Freischalten") { Task { await unlock() } }
                    .disabled(input.allSatisfy(\.isWhitespace) || access.isChecking)
                    .keyboardShortcut(.defaultAction)
                if access.state != .none {
                    Button("Key entfernen", role: .destructive) { removeKey() }
                }
                if access.isChecking { ProgressView().controlSize(.small) }
            }
            if let message {
                Text(message).font(.callout).foregroundStyle(failed ? .red : .green)
            }
        } header: {
            Text(access.state == .none ? "Key eingeben" : "Neuen Key eingeben")
        } footer: {
            Text(
                "Der Key wird nur auf diesem Mac gespeichert und bleibt bei Updates erhalten. Zur Prüfung geht nur ein Fingerabdruck des Keys an den Lizenzserver; ohne Internet gilt ein geprüfter Key bis zu seinem Ablauf."
            )
            .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func until(_ date: Date?) -> String { date.map { "bis \($0.formatted(Self.dateFormat))" } ?? "unbegrenzt" }

    @ViewBuilder private var statusRow: some View {
        switch access.state {
        case .none:
            Label("Nicht freigeschaltet", systemImage: "lock").foregroundStyle(.secondary)
        case .unlocked(_, let end, let checked):
            VStack(alignment: .leading, spacing: 2) {
                Label("Freigeschaltet \(until(end))", systemImage: "lock.open").foregroundStyle(.green)
                Text("Zuletzt online bestätigt: \(checked.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
            }
        case .expired(let end):
            Label("Abgelaufen\(end.map { " am \($0.formatted(Self.dateFormat))" } ?? "") – bitte einen neuen Key anfragen", systemImage: "clock.badge.exclamationmark")
                .foregroundStyle(.orange)
        case .revoked:
            Label("Dieser Key wurde gesperrt", systemImage: "xmark.octagon").foregroundStyle(.red)
        case .unknown:
            Label("Dieser Key ist beim Lizenzserver nicht bekannt", systemImage: "questionmark.circle").foregroundStyle(.red)
        case .invalid:
            Label("Der gespeicherte Key ist ungültig", systemImage: "exclamationmark.triangle").foregroundStyle(.red)
        case .unchecked:
            Label("Noch nicht online bestätigt", systemImage: "wifi.exclamationmark").foregroundStyle(.orange)
        }
    }

    private func unlock() async {
        do {
            switch try await access.enter(input) {
            case .offline:
                (message, failed) = ("Keine Verbindung zum Lizenzserver. Bitte mit Internet erneut versuchen.", true)
            case .done(let state):
                switch state {
                case .unlocked(_, let end, _):
                    (message, failed) = ("Freigeschaltet \(until(end)).", false)
                    input = ""
                case .expired(let end):
                    (message, failed) = ("Dieser Key ist\(end.map { " am \($0.formatted(Self.dateFormat))" } ?? "") abgelaufen.", true)
                case .revoked:
                    (message, failed) = ("Dieser Key wurde gesperrt.", true)
                case .unknown:
                    (message, failed) = ("Dieser Key ist beim Lizenzserver nicht bekannt.", true)
                case .invalid, .none, .unchecked:
                    (message, failed) = ("Das ist kein gültiger Key. Bitte genau so einfügen, wie du ihn bekommen hast.", true)
                }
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
