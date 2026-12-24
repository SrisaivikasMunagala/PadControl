import Foundation

enum Templates {
    static func loadAll() -> [Layout] {
        var urls: [URL] = []
        if let sub = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: "Templates") {
            urls.append(contentsOf: sub)
        }
        if urls.isEmpty,
           let root = Bundle.main.urls(forResourcesWithExtension: "json", subdirectory: nil) {
            urls.append(contentsOf: root.filter {
                $0.lastPathComponent.hasPrefix("app-") || $0.lastPathComponent.hasPrefix("everyday-")
            })
        }

        let decoder = JSONDecoder()
        var loaded: [Layout] = []
        for url in urls {
            do {
                let data = try Data(contentsOf: url)
                let layout = try decoder.decode(Layout.self, from: data)
                loaded.append(layout)
            } catch {
                Log.layouts.error("Failed to decode template \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return loaded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
