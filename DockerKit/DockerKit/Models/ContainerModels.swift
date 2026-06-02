import Foundation

struct DockerContainer: Codable, Identifiable {
    let id: String
    let names: [String]
    let image: String
    let imageID: String
    let command: String
    let created: Int64
    let state: String
    let status: String
    let ports: [Port]?
    let labels: [String: String]?
    let networkSettings: NetworkSettings?

    var displayName: String {
        if let name = names.first {
            return name.hasPrefix("/") ? String(name.dropFirst()) : name
        }
        return id.prefix(12).lowercased()
    }

    var shortID: String {
        String(id.prefix(12)).lowercased()
    }

    var isRunning: Bool {
        state == "running"
    }

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case names = "Names"
        case image = "Image"
        case imageID = "ImageID"
        case command = "Command"
        case created = "Created"
        case state = "State"
        case status = "Status"
        case ports = "Ports"
        case labels = "Labels"
        case networkSettings = "NetworkSettings"
    }

    struct Port: Codable {
        let ip: String?
        let privatePort: Int
        let publicPort: Int?
        let type: String

        enum CodingKeys: String, CodingKey {
            case ip = "IP"
            case privatePort = "PrivatePort"
            case publicPort = "PublicPort"
            case type = "Type"
        }
    }

    struct NetworkSettings: Codable {
        let networks: [String: NetworkEndpoint]?

        enum CodingKeys: String, CodingKey {
            case networks = "Networks"
        }
    }

    struct NetworkEndpoint: Codable {
        let ipAddress: String?
        let gateway: String?

        enum CodingKeys: String, CodingKey {
            case ipAddress = "IPAddress"
            case gateway = "Gateway"
        }
    }
}

struct ContainerStats: Codable {
    let precpuStats: CPUStats
    let cpuStats: CPUStats
    let memoryStats: MemoryStats
    let networks: [String: NetworkStats]?

    var cpuPercent: Double {
        let cpuDelta = Double(cpuStats.cpuUsage.totalUsage) - Double(precpuStats.cpuUsage.totalUsage)
        let systemDelta = Double(cpuStats.systemCpuUsage) - Double(precpuStats.systemCpuUsage)
        let numCores = Double(cpuStats.onlineCpus ?? 1)
        guard systemDelta > 0, cpuDelta > 0 else { return 0 }
        return (cpuDelta / systemDelta) * numCores * 100.0
    }

    var memoryUsageMB: Double {
        Double(memoryStats.usage ?? 0) / (1024 * 1024)
    }

    var memoryLimitMB: Double {
        Double(memoryStats.limit ?? 0) / (1024 * 1024)
    }

    var memoryPercent: Double {
        guard let limit = memoryStats.limit, limit > 0 else { return 0 }
        return Double(memoryStats.usage ?? 0) / Double(limit) * 100.0
    }

    enum CodingKeys: String, CodingKey {
        case precpuStats = "precpu_stats"
        case cpuStats = "cpu_stats"
        case memoryStats = "memory_stats"
        case networks = "networks"
    }

    struct CPUStats: Codable {
        let cpuUsage: CPUUsage
        let systemCpuUsage: Int64
        let onlineCpus: Int?

        enum CodingKeys: String, CodingKey {
            case cpuUsage = "cpu_usage"
            case systemCpuUsage = "system_cpu_usage"
            case onlineCpus = "online_cpus"
        }
    }

    struct CPUUsage: Codable {
        let totalUsage: Int64

        enum CodingKeys: String, CodingKey {
            case totalUsage = "total_usage"
        }
    }

    struct MemoryStats: Codable {
        let usage: Int64?
        let limit: Int64?

        enum CodingKeys: String, CodingKey {
            case usage = "usage"
            case limit = "limit"
        }
    }

    struct NetworkStats: Codable {
        let rxBytes: Int64
        let txBytes: Int64

        enum CodingKeys: String, CodingKey {
            case rxBytes = "rx_bytes"
            case txBytes = "tx_bytes"
        }
    }
}

struct ContainerInspect: Codable {
    let id: String
    let name: String
    let created: String
    let path: String?
    let args: [String]?
    let state: ContainerState?
    let config: ContainerConfig?
    let networkSettings: InspectNetworkSettings?

    var displayName: String {
        name.hasPrefix("/") ? String(name.dropFirst()) : name
    }

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case created = "Created"
        case path = "Path"
        case args = "Args"
        case state = "State"
        case config = "Config"
        case networkSettings = "NetworkSettings"
    }

    struct ContainerState: Codable {
        let status: String
        let running: Bool
        let startedAt: String?
        let finishedAt: String?
        let exitCode: Int?

        enum CodingKeys: String, CodingKey {
            case status = "Status"
            case running = "Running"
            case startedAt = "StartedAt"
            case finishedAt = "FinishedAt"
            case exitCode = "ExitCode"
        }
    }

    struct ContainerConfig: Codable {
        let image: String?
        let env: [String]?
        let labels: [String: String]?

        enum CodingKeys: String, CodingKey {
            case image = "Image"
            case env = "Env"
            case labels = "Labels"
        }
    }

    struct InspectNetworkSettings: Codable {
        let ipAddress: String?
        let gateway: String?
        let networks: [String: NetworkDetail]?

        enum CodingKeys: String, CodingKey {
            case ipAddress = "IPAddress"
            case gateway = "Gateway"
            case networks = "Networks"
        }
    }

    struct NetworkDetail: Codable {
        let ipAddress: String?
        let gateway: String?
        let macAddress: String?

        enum CodingKeys: String, CodingKey {
            case ipAddress = "IPAddress"
            case gateway = "Gateway"
            case macAddress = "MacAddress"
        }
    }
}
