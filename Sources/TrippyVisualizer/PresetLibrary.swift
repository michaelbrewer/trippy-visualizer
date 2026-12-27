import Foundation

public enum PresetKind: String, Hashable, Sendable {
    case milkdrop
    case customShader
}

public enum PresetFilterMode: String, CaseIterable, Sendable {
    case all = "All"
    case custom = "Custom"
    case favorites = "★ Favs"
}

public struct PresetItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let url: URL
    public let kind: PresetKind

    public init(url: URL) {
        self.url = url
        self.id = url.path
        self.name = url.deletingPathExtension().lastPathComponent
        self.kind = url.pathExtension.lowercased() == "glsl" ? .customShader : .milkdrop
    }
}

/// Manages MilkDrop `.milk` presets and custom OpenGL `.glsl` shaders:
/// discovery, cycling vs stay/lock, shuffle, history, filtering, and favorites.
@MainActor
public final class PresetLibrary: ObservableObject {
    @Published public private(set) var presets: [PresetItem] = []
    @Published public private(set) var currentIndex: Int = 0
    @Published public private(set) var folderURL: URL?
    @Published public var favorites: Set<String> {
        didSet { saveFavorites() }
    }
    @Published public var filterMode: PresetFilterMode = .all

    private var history: [Int] = []
    private let favoritesKey = "TrippyVisualizer.FavoritePresetNames"
    private let customFolderKey = "TrippyVisualizer.CustomPresetFolder"

    public init() {
        let saved = UserDefaults.standard.stringArray(forKey: favoritesKey) ?? []
        self.favorites = Set(saved)

        if let savedPath = UserDefaults.standard.string(forKey: customFolderKey),
           FileManager.default.fileExists(atPath: savedPath) {
            loadFolder(URL(fileURLWithPath: savedPath), persist: false)
        }
        if presets.isEmpty, let defaultDir = Self.locateBundledPresetsDirectory() {
            loadFolder(defaultDir, persist: false)
        }
    }

    public var currentPreset: PresetItem? {
        guard presets.indices.contains(currentIndex) else { return nil }
        return presets[currentIndex]
    }

    public var customShaderCount: Int {
        presets.reduce(0) { $0 + ($1.kind == .customShader ? 1 : 0) }
    }

    public var isCurrentFavorite: Bool {
        guard let preset = currentPreset else { return false }
        return favorites.contains(preset.name)
    }

    public func toggleFavorite(_ preset: PresetItem? = nil) {
        guard let target = preset ?? currentPreset else { return }
        if favorites.contains(target.name) {
            favorites.remove(target.name)
        } else {
            favorites.insert(target.name)
        }
    }

    public func loadFolder(_ url: URL, persist: Bool = true) {
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var found: [PresetItem] = []
        for case let fileURL as URL in enumerator {
            let ext = fileURL.pathExtension.lowercased()
            if ext == "milk" || ext == "glsl" {
                found.append(PresetItem(url: fileURL))
            }
        }

        // Put custom .glsl shaders first so they're immediately discoverable, then sort alphabetically
        found.sort { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind == .customShader
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
        guard !found.isEmpty else { return }

        folderURL = url
        presets = found
        history.removeAll()

        if let preferred = found.firstIndex(where: { $0.name.localizedCaseInsensitiveContains("Geiss") || $0.name.localizedCaseInsensitiveContains("Flexi") }) {
            currentIndex = preferred
        } else {
            currentIndex = 0
        }
        if persist {
            UserDefaults.standard.set(url.path, forKey: customFolderKey)
        }
    }

    public func resetToBundledPresets() {
        UserDefaults.standard.removeObject(forKey: customFolderKey)
        if let dir = Self.locateBundledPresetsDirectory() {
            loadFolder(dir, persist: false)
        }
    }

    public func select(preset: PresetItem) -> PresetItem? {
        guard let idx = presets.firstIndex(of: preset) else { return nil }
        return select(index: idx)
    }

    @discardableResult
    public func select(index: Int) -> PresetItem? {
        guard presets.indices.contains(index) else { return nil }
        if presets.indices.contains(currentIndex) && currentIndex != index {
            history.append(currentIndex)
            if history.count > 100 { history.removeFirst() }
        }
        currentIndex = index
        return presets[currentIndex]
    }

    @discardableResult
    public func next(shuffle: Bool) -> PresetItem? {
        let pool = activeIndices()
        guard !pool.isEmpty else { return nil }

        if shuffle {
            if pool.count == 1 { return select(index: pool[0]) }
            var candidate = pool.randomElement() ?? pool[0]
            var tries = 0
            while candidate == currentIndex && tries < 8 {
                candidate = pool.randomElement() ?? pool[0]
                tries += 1
            }
            return select(index: candidate)
        } else {
            if let pos = pool.firstIndex(of: currentIndex) {
                return select(index: pool[(pos + 1) % pool.count])
            }
            return select(index: pool[0])
        }
    }

    @discardableResult
    public func previous() -> PresetItem? {
        if let prev = history.popLast(), presets.indices.contains(prev) {
            currentIndex = prev
            return presets[currentIndex]
        }
        let pool = activeIndices()
        guard !pool.isEmpty else { return nil }
        if let pos = pool.firstIndex(of: currentIndex) {
            let prevPos = (pos - 1 + pool.count) % pool.count
            currentIndex = pool[prevPos]
            return presets[currentIndex]
        }
        return currentPreset
    }

    @discardableResult
    public func randomPreset() -> PresetItem? {
        next(shuffle: true)
    }

    public func filteredPresets(query: String) -> [PresetItem] {
        let base: [PresetItem]
        switch filterMode {
        case .all:
            base = presets
        case .custom:
            base = presets.filter { $0.kind == .customShader }
        case .favorites:
            base = presets.filter { favorites.contains($0.name) }
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return base }
        return base.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }

    private func activeIndices() -> [Int] {
        switch filterMode {
        case .all:
            return Array(presets.indices)
        case .custom:
            let indices = presets.indices.filter { presets[$0].kind == .customShader }
            return indices.isEmpty ? Array(presets.indices) : indices
        case .favorites:
            let indices = presets.indices.filter { favorites.contains(presets[$0].name) }
            return indices.isEmpty ? Array(presets.indices) : indices
        }
    }

    private func saveFavorites() {
        UserDefaults.standard.set(Array(favorites), forKey: favoritesKey)
    }

    public static func locateBundledPresetsDirectory() -> URL? {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let resURL = Bundle.main.resourceURL {
            candidates.append(resURL.appendingPathComponent("Presets"))
        }
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        candidates.append(cwd.appendingPathComponent("Resources/Presets"))

        let exeDir = Bundle.main.executableURL?.deletingLastPathComponent()
        if let exeDir {
            candidates.append(exeDir.appendingPathComponent("../../../Resources/Presets").standardized)
            candidates.append(exeDir.appendingPathComponent("../Resources/Presets").standardized)
        }

        return candidates.first { url in
            var isDir: ObjCBool = false
            return fm.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
        }
    }
}
