import SwiftUI
import UIKit

/// Écrire, coller ou modifier un script.
struct ScriptEditorView: View {
    @EnvironmentObject private var store: ScriptStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Script

    init(script: Script) {
        _draft = State(initialValue: script)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TextField("Titre", text: $draft.title)
                    .font(.title3.weight(.semibold))
                    .padding()
                Divider()
                TextEditor(text: $draft.text)
                    .font(.body)
                    .padding(.horizontal, 12)
            }
            .navigationTitle(draft.title.isEmpty ? "Nouveau script" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        var script = draft
                        if script.title.trimmingCharacters(in: .whitespaces).isEmpty {
                            script.title = String(script.text.prefix(40))
                                .trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                        store.upsert(script)
                        dismiss()
                    }
                    .disabled(draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        if let pasted = UIPasteboard.general.string {
                            draft.text = draft.text.isEmpty ? pasted : draft.text + "\n" + pasted
                        }
                    } label: {
                        Label("Coller", systemImage: "doc.on.clipboard")
                    }
                }
            }
        }
    }
}
