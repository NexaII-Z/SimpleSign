import SwiftUI

struct IdentityListScreen: View {
    @EnvironmentObject private var workspace: Workspace
    @State private var adding = false

    var body: some View {
        List {
            ForEach(workspace.identities) { identity in
                Button { workspace.activeIdentityID = identity.id } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(identity.label).font(.headline).foregroundStyle(.primary)
                            Text("\(identity.team) • \(identity.profileName)").font(.caption).foregroundStyle(.secondary)
                            Text(identity.hasExpired ? "Expired" : "Valid until \(identity.validUntil.formatted(date: .abbreviated, time: .omitted))")
                                .font(.caption2)
                                .foregroundStyle(identity.hasExpired ? .red : .secondary)
                        }
                        Spacer()
                        if workspace.activeIdentity?.id == identity.id {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                        }
                    }
                }
                .swipeActions {
                    Button(role: .destructive) { workspace.remove(identity) } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
        .navigationTitle("Certificates")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { adding = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $adding) { NewIdentitySheet() }
    }
}

struct NewIdentitySheet: View {
    private enum Slot { case key, profile }

    @EnvironmentObject private var workspace: Workspace
    @Environment(\.dismiss) private var dismiss

    @State private var label = ""
    @State private var secret = ""
    @State private var keyData: Data?
    @State private var keyName: String?
    @State private var profileData: Data?
    @State private var profileFile: String?
    @State private var slot: Slot = .key
    @State private var choosing = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Files") {
                    Button { slot = .key; choosing = true } label: {
                        pickerRow("Certificate (.p12)", chosen: keyName)
                    }
                    Button { slot = .profile; choosing = true } label: {
                        pickerRow("Profile (.mobileprovision)", chosen: profileFile)
                    }
                }
                Section("Details") {
                    SecureField("Password", text: $secret)
                    TextField("Label (optional)", text: $label)
                }
                if let problem {
                    Section { Text(problem).foregroundStyle(.red) }
                }
            }
            .navigationTitle("New certificate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(keyData == nil || profileData == nil)
                }
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.item]) { outcome in
                accept(outcome)
            }
        }
    }

    private func pickerRow(_ title: String, chosen: String?) -> some View {
        HStack {
            Text(title).foregroundStyle(.primary)
            Spacer()
            Text(chosen ?? "Choose").foregroundStyle(.secondary).lineLimit(1)
        }
    }

    private func accept(_ outcome: Result<URL, Error>) {
        switch outcome {
        case .success(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                problem = "That file could not be opened."
                return
            }
            problem = nil
            switch slot {
            case .key:
                keyData = data
                keyName = url.lastPathComponent
            case .profile:
                profileData = data
                profileFile = url.lastPathComponent
            }
        case .failure(let error):
            problem = error.localizedDescription
        }
    }

    private func save() {
        guard let keyData, let profileData else { return }
        do {
            let details = try ProfileInspector.inspect(profile: profileData)
            try ProfileInspector.confirmSecret(secret, for: keyData)
            let trimmed = label.trimmingCharacters(in: .whitespaces)
            try workspace.addIdentity(
                label: trimmed.isEmpty ? details.team : trimmed,
                details: details,
                secret: secret,
                keyData: keyData,
                profileData: profileData
            )
            dismiss()
        } catch {
            problem = error.localizedDescription
        }
    }
}
