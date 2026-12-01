import SwiftUI
import PhotosUI

struct ResignSheet: View {
    let package: ImportedPackage
    let onInstall: (SignedBuild) -> Void

    @EnvironmentObject private var workspace: Workspace
    @Environment(\.dismiss) private var dismiss

    @State private var plan: ResignPlan
    @State private var identityID: UUID?
    @State private var photo: PhotosPickerItem?
    @State private var working = false
    @State private var finished: SignedBuild?
    @State private var problem: String?

    init(package: ImportedPackage, onInstall: @escaping (SignedBuild) -> Void) {
        self.package = package
        self.onInstall = onInstall
        var starting = ResignPlan()
        starting.displayName = package.title
        starting.bundleID = package.bundleID
        starting.version = package.version
        _plan = State(initialValue: starting)
    }

    private var chosenIdentity: SigningIdentity? {
        workspace.identities.first { $0.id == identityID } ?? workspace.activeIdentity
    }

    var body: some View {
        NavigationStack {
            Form {
                certificateSection
                detailsSection
                artworkSection
                tweaksSection
                if let finished {
                    resultSection(finished)
                } else {
                    actionSection
                }
            }
            .navigationTitle(package.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(finished == nil ? "Cancel" : "Done") { dismiss() }
                }
            }
            .onChange(of: photo) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        plan.artwork = image
                    }
                }
            }
            .alert("Signing failed", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
        .interactiveDismissDisabled(working)
    }

    private var certificateSection: some View {
        Section("Certificate") {
            if workspace.identities.isEmpty {
                Text("Add a certificate from the main screen first.").foregroundStyle(.secondary)
            } else {
                Picker("Use", selection: Binding(
                    get: { chosenIdentity?.id ?? workspace.identities[0].id },
                    set: { identityID = $0 }
                )) {
                    ForEach(workspace.identities) { identity in
                        Text(identity.hasExpired ? "\(identity.label) (expired)" : identity.label).tag(identity.id)
                    }
                }
            }
        }
    }

    private var detailsSection: some View {
        Section("App") {
            TextField("Name", text: $plan.displayName)
            TextField("Bundle ID", text: $plan.bundleID)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Version", text: $plan.version)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
    }

    private var artworkSection: some View {
        Section("Icon") {
            HStack(spacing: 14) {
                if let artwork = plan.artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 50, height: 50)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                } else {
                    ArtworkView(file: package.artwork)
                }
                PhotosPicker(selection: $photo, matching: .images) {
                    Text(plan.artwork == nil ? "Pick a new icon" : "Pick another")
                }
                Spacer()
                if plan.artwork != nil {
                    Button("Reset", role: .destructive) {
                        plan.artwork = nil
                        photo = nil
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private var tweaksSection: some View {
        Group {
            Section("Behaviour") {
                Toggle("Show in Files app", isOn: $plan.exposeFiles)
                Toggle("ProMotion 120 Hz", isOn: $plan.promotion)
                Toggle("iPad fullscreen", isOn: $plan.padFullscreen)
            }
            Section("Clean up") {
                Toggle("Remove app extensions", isOn: $plan.dropExtensions)
                Toggle("Remove Watch app", isOn: $plan.dropWatch)
                Toggle("Remove URL schemes", isOn: $plan.dropURLSchemes)
                Toggle("Remove device restrictions", isOn: $plan.dropDeviceLimit)
            }
        }
    }

    private var actionSection: some View {
        Section {
            Button { start() } label: {
                HStack {
                    Spacer()
                    if working { ProgressView().padding(.trailing, 6) }
                    Text(working ? "Signing…" : "Sign").bold()
                    Spacer()
                }
            }
            .disabled(working || chosenIdentity == nil)
        } footer: {
            if chosenIdentity?.hasExpired == true {
                Text("This profile has expired, so the signed app won't install.")
            }
        }
    }

    private func resultSection(_ build: SignedBuild) -> some View {
        Section("Done") {
            Label("\(build.title) is signed", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Button { onInstall(build) } label: {
                Label("Install", systemImage: "arrow.down.app")
            }
            ShareLink(item: build.archive) {
                Label("Share IPA", systemImage: "square.and.arrow.up")
            }
        }
    }

    private func start() {
        guard let identity = chosenIdentity else { return }
        var cleaned = plan
        cleaned.displayName = plan.displayName.trimmingCharacters(in: .whitespaces)
        cleaned.bundleID = plan.bundleID.trimmingCharacters(in: .whitespaces)
        cleaned.version = plan.version.trimmingCharacters(in: .whitespaces)

        working = true
        let source = package
        let final = cleaned
        Task {
            do {
                let build = try await Task.detached(priority: .userInitiated) {
                    try ResignEngine.run(package: source, identity: identity, plan: final)
                }.value
                try workspace.register(build)
                finished = build
            } catch {
                problem = error.localizedDescription
            }
            working = false
        }
    }
}
