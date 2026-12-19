import SwiftUI

struct TextEditView: View {
    let url: URL?
    @State private var fileURL: URL?
    @State private var text = ""
    @State private var saved = ""
    @State private var mono = true
    @State private var fontSize = 15.0
    @State private var askName = false
    @State private var name = "Untitled.txt"
    @State private var status = ""

    private var dirty: Bool { text != saved }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(fileURL?.lastPathComponent ?? "Untitled").font(.system(size: 13, weight: .medium))
                if dirty { Circle().fill(Color.orange).frame(width: 7, height: 7) }
                Text(status).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button { fontSize = max(10, fontSize - 1) } label: { Image(systemName: "textformat.size.smaller") }
                Button { fontSize = min(32, fontSize + 1) } label: { Image(systemName: "textformat.size.larger") }
                Button { mono.toggle() } label: { Image(systemName: mono ? "chevron.left.forwardslash.chevron.right" : "textformat") }
                Button { save() } label: { Label("Save", systemImage: "square.and.arrow.down") }
                    .disabled(!dirty && fileURL != nil)
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            Divider()
            TextEditor(text: $text)
                .font(.system(size: fontSize, design: mono ? .monospaced : .default))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(6)
        }
        .onAppear {
            guard fileURL == nil, let u = url else { return }
            fileURL = u
            text = (try? String(contentsOf: u, encoding: .utf8)) ?? (try? String(contentsOf: u)) ?? ""
            saved = text
        }
        .alert("Save As", isPresented: $askName) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let clean = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
                guard !clean.isEmpty else { return }
                write(to: FileStore.uniqueURL(in: FileStore.root.appendingPathComponent("Documents"), name: clean))
            }
        } message: { Text("Saved in Files/Documents") }
    }

    private func save() {
        if let f = fileURL { write(to: f) } else { askName = true }
    }

    private func write(to dest: URL) {
        do {
            try text.write(to: dest, atomically: true, encoding: .utf8)
            fileURL = dest
            saved = text
            status = "Saved"
            FileStore.notifyChanged()
        } catch {
            status = "Save failed: \(error.localizedDescription)"
        }
    }
}
