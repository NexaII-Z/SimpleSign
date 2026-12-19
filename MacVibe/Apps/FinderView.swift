import SwiftUI
import UniformTypeIdentifiers

struct FinderView: View {
    let startURL: URL?
    let opener: Opener

    @State private var current = FileStore.root
    @State private var backStack: [URL] = []
    @State private var forwardStack: [URL] = []
    @State private var items: [FileItem] = []
    @State private var selection: URL?
    @State private var listMode = false
    @State private var query = ""
    @State private var importing = false
    @State private var showPrompt = false
    @State private var promptKind: PromptKind = .newFolder
    @State private var promptText = ""
    @State private var notice: String?

    enum PromptKind { case newFolder, rename(URL) }

    private let places: [(name: String, icon: String, folder: String)] = [
        ("Files", "externaldrive.fill", ""),
        ("Desktop", "desktopcomputer", "Desktop"),
        ("Documents", "doc.fill", "Documents"),
        ("Downloads", "arrow.down.circle.fill", "Downloads"),
        ("Pictures", "photo.fill", "Pictures")
    ]

    private var visible: [FileItem] {
        query.isEmpty ? items : items.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var promptTitle: String {
        switch promptKind {
        case .newFolder: return "New Folder"
        case .rename: return "Rename"
        }
    }

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                if geo.size.width > 460 {
                    sidebar
                    Divider()
                }
                VStack(spacing: 0) {
                    toolbar
                    Divider()
                    content
                    Divider()
                    statusBar
                }
                .alert("MacVibe", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: { Text(notice ?? "") }
            }
        }
        .onAppear { start() }
        .onReceive(NotificationCenter.default.publisher(for: FileStore.changed)) { _ in reload() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for u in urls {
                let ok = u.startAccessingSecurityScopedResource()
                let dest = FileStore.uniqueURL(in: current, name: u.lastPathComponent)
                do { try FileManager.default.copyItem(at: u, to: dest) } catch { notice = error.localizedDescription }
                if ok { u.stopAccessingSecurityScopedResource() }
            }
            reload()
        }
        .alert(promptTitle, isPresented: $showPrompt) {
            TextField("Name", text: $promptText)
            Button("Cancel", role: .cancel) {}
            Button("OK") { commitPrompt() }
        }
    }

    // MARK: Layout

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Favorites").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 4)
            ForEach(places, id: \.name) { p in
                let url = p.folder.isEmpty ? FileStore.root : FileStore.root.appendingPathComponent(p.folder)
                Button { go(url) } label: {
                    Label(p.name, systemImage: p.icon)
                        .font(.system(size: 13))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(current == url ? Color.accentColor.opacity(0.22) : Color.clear,
                                    in: RoundedRectangle(cornerRadius: 7))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
        .padding(.horizontal, 6)
        .frame(width: 150)
        .background(Color(.secondarySystemBackground))
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Button { goBack() } label: { Image(systemName: "chevron.left") }.disabled(backStack.isEmpty)
            Button { goForward() } label: { Image(systemName: "chevron.right") }.disabled(forwardStack.isEmpty)
            Button { go(current.deletingLastPathComponent()) } label: { Image(systemName: "chevron.up") }
                .disabled(current == FileStore.root)
            Text(current == FileStore.root ? "Files" : current.lastPathComponent)
                .font(.headline).lineLimit(1)
            Spacer(minLength: 4)
            TextField("Search", text: $query)
                .textFieldStyle(.roundedBorder).frame(maxWidth: 120)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Picker("", selection: $listMode) {
                Image(systemName: "square.grid.2x2").tag(false)
                Image(systemName: "list.bullet").tag(true)
            }
            .pickerStyle(.segmented).frame(width: 84)
            Button {
                promptText = ""; promptKind = .newFolder; showPrompt = true
            } label: { Image(systemName: "folder.badge.plus") }
            Button { importing = true } label: { Image(systemName: "square.and.arrow.down") }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
    }

    private var content: some View {
        ScrollView {
            if visible.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray").font(.system(size: 36)).foregroundStyle(.secondary)
                    Text(query.isEmpty ? "This folder is empty" : "No matches").foregroundStyle(.secondary)
                    if query.isEmpty {
                        Text("Import files, or download something in the Browser.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity).padding(.top, 60)
            } else if listMode {
                LazyVStack(spacing: 0) {
                    ForEach(visible) { item in row(item) }
                }
                .padding(8)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                    ForEach(visible) { item in cell(item) }
                }
                .padding(10)
            }
        }
        .background(Color(.systemBackground))
        .contentShape(Rectangle())
        .onTapGesture { selection = nil }
    }

    private var statusBar: some View {
        HStack {
            Text(current.path.replacingOccurrences(of: FileStore.root.path, with: "Files"))
                .lineLimit(1).truncationMode(.head)
            Spacer()
            Text("\(visible.count) items")
        }
        .font(.caption).foregroundStyle(.secondary)
        .padding(.horizontal, 10).padding(.vertical, 5)
    }

    private func cell(_ item: FileItem) -> some View {
        let selected = selection == item.url
        return VStack(spacing: 4) {
            FileIcon(item: item, size: 56)
            Text(item.name)
                .font(.system(size: 12)).lineLimit(2).multilineTextAlignment(.center)
                .padding(.horizontal, 4).padding(.vertical, 1)
                .background(selected ? Color.accentColor : Color.clear, in: RoundedRectangle(cornerRadius: 5))
                .foregroundStyle(selected ? Color.white : Color.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(6)
        .background(selected ? Color.accentColor.opacity(0.18) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { open(item) }
        .onTapGesture { selection = item.url }
        .contextMenu { menu(item) }
    }

    private func row(_ item: FileItem) -> some View {
        let selected = selection == item.url
        return HStack(spacing: 10) {
            FileIcon(item: item, size: 26)
            Text(item.name).lineLimit(1)
            Spacer()
            if let m = item.modified {
                Text(m, format: .dateTime.day().month(.abbreviated).year()).foregroundStyle(.secondary)
            }
            Text(item.isDir ? "—" : ByteCountFormatter.string(fromByteCount: item.size, countStyle: .file))
                .foregroundStyle(.secondary).frame(width: 70, alignment: .trailing)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 8).padding(.vertical, 5)
        .background(selected ? Color.accentColor.opacity(0.22) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { open(item) }
        .onTapGesture { selection = item.url }
        .contextMenu { menu(item) }
    }

    @ViewBuilder
    private func menu(_ item: FileItem) -> some View {
        Button("Open") { open(item) }
        Button("Rename") { promptText = item.name; promptKind = .rename(item.url); showPrompt = true }
        Button("Duplicate") { duplicate(item) }
        if !item.isDir { ShareLink(item: item.url) }
        Divider()
        Button("Delete", role: .destructive) { delete(item) }
    }

    // MARK: Actions

    private func start() {
        if let s = startURL, (try? s.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            current = s
        }
        reload()
    }

    private func reload() { items = FileStore.list(current) }

    private func go(_ url: URL) {
        guard url != current else { return }
        backStack.append(current)
        forwardStack.removeAll()
        current = url
        selection = nil
        query = ""
        reload()
    }

    private func goBack() {
        guard let last = backStack.popLast() else { return }
        forwardStack.append(current)
        current = last; selection = nil; reload()
    }

    private func goForward() {
        guard let next = forwardStack.popLast() else { return }
        backStack.append(current)
        current = next; selection = nil; reload()
    }

    private func open(_ item: FileItem) {
        switch item.kind {
        case .folder: go(item.url)
        case .image, .pdf, .video, .audio: opener(.preview, item.url)
        case .text: opener(.textEdit, item.url)
        case .other: notice = "No built-in app opens .\(item.url.pathExtension) files. Use Share from the context menu."
        }
    }

    private func duplicate(_ item: FileItem) {
        let ext = item.url.pathExtension
        let base = item.url.deletingPathExtension().lastPathComponent + " copy"
        let name = ext.isEmpty ? base : base + "." + ext
        let dest = FileStore.uniqueURL(in: current, name: name)
        do { try FileManager.default.copyItem(at: item.url, to: dest) } catch { notice = error.localizedDescription }
        reload()
    }

    private func delete(_ item: FileItem) {
        do { try FileManager.default.removeItem(at: item.url) } catch { notice = error.localizedDescription }
        if selection == item.url { selection = nil }
        reload()
    }

    private func commitPrompt() {
        let name = promptText.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !name.isEmpty else { return }
        let fm = FileManager.default
        do {
            switch promptKind {
            case .newFolder:
                try fm.createDirectory(at: FileStore.uniqueURL(in: current, name: name), withIntermediateDirectories: false)
            case .rename(let url):
                let dest = url.deletingLastPathComponent().appendingPathComponent(name)
                if dest != url { try fm.moveItem(at: url, to: dest) }
            }
        } catch { notice = error.localizedDescription }
        reload()
    }
}
