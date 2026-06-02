import Foundation

struct DockerNetwork: Codable, Identifiable {
    let id: String
    let name: String
    let scope: String
    let driver: String
    let enableIPv6: Bool?
    let ipam: IPAM?
    let isInternal: Bool?
    let attachable: Bool?
    let ingress: Bool?
    let labels: [String: String]?
    let options: [String: String]?

    var shortID: String {
        String(id.prefix(12))
    }

    enum CodingKeys: String, CodingKey {
        case id = "Id"
        case name = "Name"
        case scope = "Scope"
        case driver = "Driver"
        case enableIPv6 = "EnableIPv6"
        case ipam = "IPAM"
        case isInternal = "Internal"
        case attachable = "Attachable"
        case ingress = "Ingress"
        case labels = "Labels"
        case options = "Options"
    }

    struct IPAM: Codable {
        let driver: String?
        let config: [IPAMConfig]?

        enum CodingKeys: String, CodingKey {
            case driver = "Driver"
            case config = "Config"
        }
    }

    struct IPAMConfig: Codable {
        let subnet: String?
        let gateway: String?

        enum CodingKeys: String, CodingKey {
            case subnet = "Subnet"
            case gateway = "Gateway"
        }
    }
}
