import Foundation

struct DockerVolume: Codable, Identifiable {
    let name: String
    let driver: String
    let mountpoint: String
    let createdAt: String?
    let labels: [String: String]?
    let options: [String: String]?
    let usageData: UsageData?

    var id: String { name }

    var formattedSize: String {
        guard let usage = usageData else { return "N/A" }
        return ByteCountFormatter.string(fromByteCount: usage.size, countStyle: .file)
    }

    enum CodingKeys: String, CodingKey {
        case name = "Name"
        case driver = "Driver"
        case mountpoint = "Mountpoint"
        case createdAt = "CreatedAt"
        case labels = "Labels"
        case options = "Options"
        case usageData = "UsageData"
    }

    struct UsageData: Codable {
        let size: Int64
        let refCount: Int64

        enum CodingKeys: String, CodingKey {
            case size = "Size"
            case refCount = "RefCount"
        }
    }
}

struct VolumesResponse: Codable {
    let volumes: [DockerVolume]?
    let warnings: [String]?

    enum CodingKeys: String, CodingKey {
        case volumes = "Volumes"
        case warnings = "Warnings"
    }
}
