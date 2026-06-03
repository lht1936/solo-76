import Foundation

actor DockerClient {
    private let socketPath: String

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let dockerSocket = "\(home)/.docker/run/docker.sock"
        let defaultSocket = "/var/run/docker.sock"

        if FileManager.default.fileExists(atPath: dockerSocket) {
            self.socketPath = dockerSocket
        } else {
            self.socketPath = defaultSocket
        }
    }

    private func sendRequest(path: String, method: String = "GET", body: Data? = nil) async throws -> (Data, HTTPURLResponse) {
        let socket = try await UnixSocket.connect(path: socketPath)

        var httpRequest = "\(method) \(path) HTTP/1.1\r\n"
        httpRequest += "Host: localhost\r\n"
        httpRequest += "Accept: */*\r\n"
        httpRequest += "Connection: close\r\n"

        if let body = body, !body.isEmpty {
            httpRequest += "Content-Type: application/json\r\n"
            httpRequest += "Content-Length: \(body.count)\r\n"
        }
        httpRequest += "\r\n"

        try await socket.write(Data(httpRequest.utf8))

        if let body = body, !body.isEmpty {
            try await socket.write(body)
        }

        var responseData = Data()
        while true {
            let chunk = try await socket.read(maxLength: 8192)
            if chunk.isEmpty { break }
            responseData.append(chunk)
        }

        socket.close()

        return try parseHTTPResponse(responseData)
    }

    private func parseHTTPResponse(_ data: Data) throws -> (Data, HTTPURLResponse) {
        guard let headerEndRange = data.range(of: Data("\r\n\r\n".utf8)) else {
            throw DockerError.invalidResponse
        }

        let headerData = data[data.startIndex..<headerEndRange.lowerBound]
        var bodyData = data[headerEndRange.upperBound..<data.endIndex]

        guard let headerStr = String(data: headerData, encoding: .utf8) else {
            throw DockerError.invalidResponse
        }

        let lines = headerStr.components(separatedBy: "\r\n")
        guard let statusLine = lines.first else {
            throw DockerError.invalidResponse
        }

        let statusParts = statusLine.components(separatedBy: " ")
        guard statusParts.count >= 2,
              let statusCode = Int(statusParts[1]) else {
            throw DockerError.invalidResponse
        }

        var headers = [String: String]()
        var contentLength: Int?
        var isChunked = false

        for line in lines.dropFirst() {
            let parts = line.components(separatedBy: ": ")
            if parts.count == 2 {
                let key = parts[0]
                let value = parts[1]
                headers[key] = value
                if key.lowercased() == "content-length" {
                    contentLength = Int(value)
                }
                if key.lowercased() == "transfer-encoding" && value.lowercased() == "chunked" {
                    isChunked = true
                }
            }
        }

        if isChunked {
            bodyData = try decodeChunked(bodyData)
        } else if let length = contentLength, bodyData.count > length {
            bodyData = bodyData.prefix(length)
        }

        guard let response = HTTPURLResponse(
            url: URL(string: "http://localhost")!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            throw DockerError.invalidResponse
        }

        return (Data(bodyData), response)
    }

    private func decodeChunked(_ data: Data) throws -> Data {
        var result = Data()
        var offset = data.startIndex

        while offset < data.endIndex {
            guard let newlineIndex = data[offset...].firstIndex(of: UInt8(ascii: "\n")) else {
                break
            }

            let sizeData = data[offset..<newlineIndex]
            guard let sizeStr = String(data: sizeData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let size = Int(sizeStr, radix: 16) else {
                break
            }

            if size == 0 { break }

            let chunkStart = data.index(after: newlineIndex)
            let chunkEnd = data.index(chunkStart, offsetBy: size)
            guard chunkEnd <= data.endIndex else { break }

            result.append(data[chunkStart..<chunkEnd])
            offset = data.index(chunkEnd, offsetBy: 2)

            guard offset <= data.endIndex else { break }
        }

        return result
    }

    private func execute<T: Decodable>(path: String, method: String = "GET", body: Data? = nil) async throws -> T {
        let (data, response) = try await sendRequest(path: path, method: method, body: body)

        guard (200...299).contains(response.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw DockerError.apiError(statusCode: response.statusCode, message: msg)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw DockerError.decodingError(error)
        }
    }

    private func executeRaw(path: String, method: String = "GET", body: Data? = nil) async throws -> Data {
        let (data, response) = try await sendRequest(path: path, method: method, body: body)

        guard (200...299).contains(response.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw DockerError.apiError(statusCode: response.statusCode, message: msg)
        }

        return data
    }

    func ping() async throws -> Bool {
        let (_, response) = try await sendRequest(path: "/_ping")
        return response.statusCode == 200
    }

    func listContainers(all: Bool = true) async throws -> [DockerContainer] {
        return try await execute(path: "/containers/json?all=\(all)")
    }

    func startContainer(id: String) async throws {
        _ = try await executeRaw(path: "/containers/\(id)/start", method: "POST")
    }

    func stopContainer(id: String) async throws {
        _ = try await executeRaw(path: "/containers/\(id)/stop", method: "POST")
    }

    func restartContainer(id: String) async throws {
        _ = try await executeRaw(path: "/containers/\(id)/restart", method: "POST")
    }

    func removeContainer(id: String) async throws {
        _ = try await executeRaw(path: "/containers/\(id)?force=true", method: "DELETE")
    }

    func inspectContainer(id: String) async throws -> ContainerInspect {
        return try await execute(path: "/containers/\(id)/json")
    }

    func getContainerLogs(id: String, tail: Int = 200) async throws -> String {
        let data = try await executeRaw(path: "/containers/\(id)/logs?stdout=true&stderr=true&tail=\(tail)")
        return Self.parseDockerLogStream(data)
    }

    func getContainerStats(id: String) async throws -> ContainerStats {
        return try await execute(path: "/containers/\(id)/stats?stream=false")
    }

    func listImages() async throws -> [DockerImage] {
        return try await execute(path: "/images/json")
    }

    func removeImage(id: String) async throws {
        _ = try await executeRaw(path: "/images/\(id)?force=false", method: "DELETE")
    }

    func pruneImages() async throws -> PruneResult {
        let data = try await executeRaw(path: "/images/prune", method: "POST")
        return try JSONDecoder().decode(PruneResult.self, from: data)
    }

    func listNetworks() async throws -> [DockerNetwork] {
        return try await execute(path: "/networks")
    }

    func removeNetwork(id: String) async throws {
        _ = try await executeRaw(path: "/networks/\(id)", method: "DELETE")
    }

    func listVolumes() async throws -> [DockerVolume] {
        let response: VolumesResponse = try await execute(path: "/volumes")
        return response.volumes ?? []
    }

    func removeVolume(name: String) async throws {
        _ = try await executeRaw(path: "/volumes/\(name)", method: "DELETE")
    }

    func pruneVolumes() async throws -> VolumePruneResult {
        let data = try await executeRaw(path: "/volumes/prune", method: "POST")
        return try JSONDecoder().decode(VolumePruneResult.self, from: data)
    }

    static func parseDockerLogStream(_ data: Data) -> String {
        var result = [String]()
        var offset = data.startIndex

        while data.distance(from: offset, to: data.endIndex) >= 8 {
            offset = data.index(offset, offsetBy: 4)

            let lengthData = data[offset..<data.index(offset, offsetBy: 4)]
            let length = Int(lengthData[0]) << 24 |
                         Int(lengthData[1]) << 16 |
                         Int(lengthData[2]) << 8 |
                         Int(lengthData[3])
            offset = data.index(offset, offsetBy: 4)

            guard data.distance(from: offset, to: data.endIndex) >= length else { break }

            let lineEnd = data.index(offset, offsetBy: length)
            if let line = String(data: data[offset..<lineEnd], encoding: .utf8) {
                result.append(line)
            }
            offset = lineEnd
        }

        if result.isEmpty, let fallback = String(data: data, encoding: .utf8) {
            return fallback
        }

        return result.joined(separator: "\n")
    }
}

enum DockerError: LocalizedError {
    case invalidURL
    case invalidResponse
    case apiError(statusCode: Int, message: String)
    case decodingError(Error)
    case socketError(String)
    case notConnected

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid Docker API URL"
        case .invalidResponse:
            return "Invalid response from Docker daemon"
        case .apiError(let code, let msg):
            return "Docker API error (\(code)): \(msg)"
        case .decodingError(let err):
            return "Failed to parse Docker response: \(err.localizedDescription)"
        case .socketError(let msg):
            return "Socket error: \(msg)"
        case .notConnected:
            return "Cannot connect to Docker daemon. Is Docker Desktop running?"
        }
    }
}

struct PruneResult: Codable {
    let imagesDeleted: [DeletedImage]?
    let spaceReclaimed: Int64?

    enum CodingKeys: String, CodingKey {
        case imagesDeleted = "ImagesDeleted"
        case spaceReclaimed = "SpaceReclaimed"
    }

    struct DeletedImage: Codable {
        let untaged: String?
        let deleted: String?

        enum CodingKeys: String, CodingKey {
            case untaged = "Untagged"
            case deleted = "Deleted"
        }
    }
}

struct VolumePruneResult: Codable {
    let volumesDeleted: [String]?
    let spaceReclaimed: Int64?

    enum CodingKeys: String, CodingKey {
        case volumesDeleted = "VolumesDeleted"
        case spaceReclaimed = "SpaceReclaimed"
    }
}

actor UnixSocket {
    private let socketFd: Int32

    private init(socketFd: Int32) {
        self.socketFd = socketFd
    }

    static func connect(path: String) async throws -> UnixSocket {
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw DockerError.socketError("Failed to create socket: \(String(cString: strerror(errno)))")
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)

        var pathData = path.data(using: .utf8) ?? Data()
        if pathData.count > 103 {
            pathData = pathData.prefix(103)
        }
        pathData.append(0)

        withUnsafeMutableBytes(of: &addr.sun_path) { dst in
            dst.copyBytes(from: pathData)
        }

        let connectResult = withUnsafePointer(to: addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { rebound in
                Darwin.connect(fd, rebound, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard connectResult == 0 else {
            let err = errno
            Darwin.close(fd)
            throw DockerError.socketError("Failed to connect: \(String(cString: strerror(err)))")
        }

        return UnixSocket(socketFd: fd)
    }

    func write(_ data: Data) async throws {
        var remaining = data
        while !remaining.isEmpty {
            let written = remaining.withUnsafeBytes { ptr in
                Darwin.write(socketFd, ptr.baseAddress!, remaining.count)
            }
            guard written >= 0 else {
                throw DockerError.socketError("Write failed: \(String(cString: strerror(errno)))")
            }
            remaining = remaining.advanced(by: Int(written))
        }
    }

    func read(maxLength: Int) async throws -> Data {
        var buffer = [UInt8](repeating: 0, count: maxLength)
        let bytesRead = buffer.withUnsafeMutableBufferPointer { ptr in
            Darwin.read(socketFd, ptr.baseAddress, maxLength)
        }
        guard bytesRead >= 0 else {
            throw DockerError.socketError("Read failed: \(String(cString: strerror(errno)))")
        }
        return Data(buffer.prefix(Int(bytesRead)))
    }

    nonisolated func close() {
        Darwin.close(socketFd)
    }
}
