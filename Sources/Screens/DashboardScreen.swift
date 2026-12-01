import SwiftUI

enum DashboardSheet: Identifiable {
    case newIdentity
    case resign(ImportedPackage)
    case install(SignedBuild)

    var id: String {
        switch self {
        case .newIdentity: return "identity"
        case .resign(let package): return "resign-\(package.id)"
        case .install(let build): return "install-\(build.id)"
        }
    }
}

struct DashboardScreen: View {
    @EnvironmentObject private var workspace: Workspace
    @State private var sheet: DashboardSheet?
    @State private var choosingArchive = false
    @State private var reading = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            List {
                identitySection
                packageSection
                buildSection
            }
            .navigationTitle("SimpleSign")
            .overlay {
                if reading {
                    ProgressView("Reading IPA…")
                        .padding(22)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .fileImporter(isPresented: $choosingArchive, allowedContentTypes: [.item]) { outcome in
                switch outcome {
                case .success(let url): read(url)
                case .failure(let error): problem = error.localizedDescription
                }
            }
            .sheet(item: $sheet) { current in
                switch current {
                case .newIdentity:
                    NewIdentitySheet()
                case .resign(let package):
                    ResignSheet(package: package) { build in
                        sheet = .install(build)
                    }
                case .install(let build):
                    InstallSheet(build: build)
                }
            }
            .alert("Couldn't read that file", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
    }

    private var identitySection: some View {
        Section("Certificate") {
            if let identity = workspace.activeIdentity {
                NavigationLink {
                    IdentityListScreen()
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(identity.label).font(.headline)
                        Text(identity.team).font(.caption).foregroundStyle(.secondary)
                        Text(identity.hasExpired ? "Expired" : "Valid until \(identity.validUntil.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption2)
                            .foregroundStyle(identity.hasExpired ? .red : .secondary)
                    }
                }
            } else {
                Button { sheet = .newIdentity } label: {
                    Label("Add certificate", systemImage: "key.fill")
                }
            }
        }
    }

    private var packageSection: some View {
        Section("Packages") {
            Button { choosingArchive = true } label: {
                Label("Upload IPA", systemImage: "square.and.arrow.down")
            }
            ForEach(workspace.packages) { package in
                Button { sheet = .resign(package) } label: {
                    HStack(spacing: 12) {
                        ArtworkView(file: package.artwork)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(package.title).font(.headline).foregroundStyle(.primary)
                            Text("\(package.bundleID) • \(package.version)").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Sign").font(.subheadline.bold()).foregroundStyle(.tint)
                    }
                }
                .swipeActions {
                    Button(role: .destructive) { workspace.remove(package) } label: { Label("Delete", systemImage: "trash") }
                }
            }
        }
    }

    @ViewBuilder
    private var buildSection: some View {
        if !workspace.builds.isEmpty {
            Section("Signed") {
                ForEach(workspace.builds) { build in
                    HStack(spacing: 12) {
                        ArtworkView(file: build.artwork)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(build.title).font(.headline)
                            Text("\(build.bundleID) • \(build.version)").font(.caption).foregroundStyle(.secondary)
                            Text(build.identityLabel).font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Install") { sheet = .install(build) }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                    }
                    .swipeActions {
                        Button(role: .destructive) { workspace.remove(build) } label: { Label("Delete", systemImage: "trash") }
                        ShareLink(item: build.archive) { Label("Share", systemImage: "square.and.arrow.up") }
                            .tint(.blue)
                    }
                }
            }
        }
    }

    private func read(_ url: URL) {
        reading = true
        Task {
            do {
                let package = try await Task.detached(priority: .userInitiated) {
                    try PackageReader.ingest(archive: url)
                }.value
                try workspace.register(package)
            } catch {
                problem = error.localizedDescription
            }
            reading = false
        }
    }
}
