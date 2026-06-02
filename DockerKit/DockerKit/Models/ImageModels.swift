import Foundation

struct DockerImage: Codable, Identifiable {
    let id: String
    let repoTags: [String]?
    let repoDigests: [String]?
    let created: Int64
    let size: Int64
    let virtualSize: Int64?
    let sharedSize: Int64
    let containers: Int64
    let labels: [String: String]?

    var displayName: String {
        if let tag = repoTags?.first, tag != "<none>:<none>" {
            return tag
        }
        return shortID
    }

    var shortID: String {
        let sha = id.hasPrefix("sha256:") ? String(id.dropFirst(7)) : id
        return String(sha.prefix(12))
    }

    var sizeGB: Double {
        Double(size) / (1024 * 1024 * 1024)
    }

    var sizeMB: Double {
        Double(size) / (1024 * 1024)
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var isDangling: Bool {
        guard let tags = repoTags else { return true }
        return tags.isEmpty || tags.contains("<none>:<none>")
    }

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case repoTags = "RepoTags"
        case repoDigests = "RepoDigests"
        case created = "Created"
        case size = "Size"
        case virtualSize = "VirtualSize"
        case sharedSize = "SharedSize"
        case containers = "Containers"
        case labels = "Labels"
    }
}
