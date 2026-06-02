import Foundation

actor DockerClient {
    private let socketPath: String
    private let baseURL: String

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let dockerSocket = "\(home)/.docker/run/docker.sock"
        let defaultSocket = "/var/run/docker.sock"

        if FileManager.default.fileExists(atPath: dockerSocket) {
            self.socketPath = dockerSocket
        } else {
            self.socketPath = defaultSocket
        }
        self.baseURL = "http://localhost"
    }

    private func createRequest(path: String, method: String = "GET") throws -> URLRequest {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw DockerError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func execute<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.urlCache = nil

        let protocolClass: AnyClass = DockerURLProtocol.self
        sessionConfig.protocolClasses = [protocolClass]

        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw DockerError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw DockerError.apiError(statusCode: httpResponse.statusCode, message: body)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw DockerError.decodingError(error)
        }
    }

    private func executeRaw(_ request: URLRequest) async throws -> Data {
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.urlCache = nil
        sessionConfig.protocolClasses = [DockerURLProtocol.self]

        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw DockerError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw DockerError.apiError(statusCode: httpResponse.statusCode, message: body)
        }

        return data
    }

    func ping() async throws -> Bool {
        let request = try createRequest(path: "/_ping")
        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.protocolClasses = [DockerURLProtocol.self]
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else { return false }
        return httpResponse.statusCode == 200
    }

    func listContainers(all: Bool = true) async throws -> [DockerContainer] {
        let request = try createRequest(path: "/containers/json?all=\(all)")
        return try await execute(request, as: [DockerContainer].self)
    }

    func startContainer(id: String) async throws {
        let request = try createRequest(path: "/containers/\(id)/start", method: "POST")
        _ = try await executeRaw(request)
    }

    func stopContainer(id: String) async throws {
        let request = try createRequest(path: "/containers/\(id)/stop", method: "POST")
        _ = try await executeRaw(request)
    }

    func restartContainer(id: String) async throws {
        let request = try createRequest(path: "/containers/\(id)/restart", method: "POST")
        _ = try await executeRaw(request)
    }

    func removeContainer(id: String) async throws {
        let request = try createRequest(path: "/containers/\(id)?force=true", method: "DELETE")
        _ = try await executeRaw(request)
    }

    func inspectContainer(id: String) async throws -> ContainerInspect {
        let request = try createRequest(path: "/containers/\(id)/json")
        return try await execute(request, as: ContainerInspect.self)
    }

    func getContainerLogs(id: String, tail: Int = 200) async throws -> String {
        let request = try createRequest(path: "/containers/\(id)/logs?stdout=true&stderr=true&tail=\(tail)")
        let data = try await executeRaw(request)
        return Self.parseDockerLogStream(data)
    }

    func getContainerStats(id: String) async throws -> ContainerStats {
        let request = try createRequest(path: "/containers/\(id)/stats?stream=false")
        return try await execute(request, as: ContainerStats.self)
    }

    func listImages() async throws -> [DockerImage] {
        let request = try createRequest(path: "/images/json")
        return try await execute(request, as: [DockerImage].self)
    }

    func removeImage(id: String) async throws {
        let request = try createRequest(path: "/images/\(id)?force=false", method: "DELETE")
        _ = try await executeRaw(request)
    }

    func pruneImages() async throws -> PruneResult {
        let request = try createRequest(path: "/images/prune", method: "POST")
        let data = try await executeRaw(request)
        return try JSONDecoder().decode(PruneResult.self, from: data)
    }

    func listNetworks() async throws -> [DockerNetwork] {
        let request = try createRequest(path: "/networks")
        return try await execute(request, as: [DockerNetwork].self)
    }

    func removeNetwork(id: String) async throws {
        let request = try createRequest(path: "/networks/\(id)", method: "DELETE")
        _ = try await executeRaw(request)
    }

    func listVolumes() async throws -> [DockerVolume] {
        let request = try createRequest(path: "/volumes")
        let response = try await execute(request, as: VolumesResponse.self)
        return response.volumes ?? []
    }

    func removeVolume(name: String) async throws {
        let request = try createRequest(path: "/volumes/\(name)", method: "DELETE")
        _ = try await executeRaw(request)
    }

    func pruneVolumes() async throws -> VolumePruneResult {
        let request = try createRequest(path: "/volumes/prune", method: "POST")
        let data = try await executeRaw(request)
        return try JSONDecoder().decode(VolumePruneResult.self, from: data)
    }

    static func parseDockerLogStream(_ data: Data) -> String {
        var result = [String]()
        var offset = 0

        while offset + 8 <= data.count {
            _ = data[offset]
            offset += 4

            let length = Int(data[offset]) << 24 |
                         Int(data[offset + 1]) << 16 |
                         Int(data[offset + 2]) << 8 |
                         Int(data[offset + 3])
            offset += 4

            guard offset + length <= data.count else { break }

            if let line = String(data: data[offset..<(offset + length)], encoding: .utf8) {
                result.append(line)
            }
            offset += length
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

final class DockerURLProtocol: URLProtocol {
    private var streamTask: URLSessionStreamTask?
    private static var socketPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let dockerSocket = "\(home)/.docker/run/docker.sock"
        let defaultSocket = "/var/run/docker.sock"
        return FileManager.default.fileExists(atPath: dockerSocket) ? dockerSocket : defaultSocket
    }

    override class func canInit(with request: URLRequest) -> Bool {
        guard let url = request.url,
              let scheme = url.scheme,
              scheme == "http" else { return false }
        return url.host == "localhost" || url.host == "127.0.0.1"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Task {
            do {
                let socket = try await SocketConnection.connect(unixSocket: Self.socketPath)
                let httpRequest = try buildHTTPRequest(from: request)
                try await socket.write(Data(httpRequest.utf8))

                var responseData = Data()

                while true {
                    let chunk = try await socket.read(count: 8192)
                    if chunk.isEmpty { break }
                    responseData.append(chunk)
                }

                await socket.close()

                let (headerData, bodyData) = Self.parseHTTPResponse(responseData)

                if let headerStr = String(data: headerData, encoding: .utf8),
                   let response = Self.buildHTTPResponse(from: headerStr, body: bodyData) {
                    client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
                    client?.urlProtocol(self, didLoad: bodyData)
                } else {
                    let error = NSError(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse,
                                        userInfo: [NSLocalizedDescriptionKey: "Failed to parse HTTP response"])
                    client?.urlProtocol(self, didFailWithError: error)
                }
                client?.urlProtocolDidFinishLoading(self)
            } catch {
                client?.urlProtocol(self, didFailWithError: error)
            }
        }
    }

    override func stopLoading() {}

    private func buildHTTPRequest(from request: URLRequest) throws -> String {
        guard let url = request.url else { throw DockerError.invalidURL }
        var path = url.path
        if let query = url.query, !query.isEmpty {
            path += "?\(query)"
        }
        let method = request.httpMethod ?? "GET"
        var httpReq = "\(method) \(path) HTTP/1.1\r\n"
        httpReq += "Host: localhost\r\n"
        httpReq += "Connection: close\r\n"

        if let body = request.httpBody, !body.isEmpty {
            httpReq += "Content-Length: \(body.count)\r\n"
            httpReq += "\r\n"
            httpReq += String(data: body, encoding: .utf8) ?? ""
        } else {
            httpReq += "\r\n"
        }

        return httpReq
    }

    private static func parseHTTPResponse(_ data: Data) -> (Data, Data) {
        guard let headerEndRange = data.range(of: Data("\r\n\r\n".utf8)) else {
            return (data, Data())
        }
        let headerData = data[data.startIndex..<headerEndRange.lowerBound]
        let bodyData = data[headerEndRange.upperBound..<data.endIndex]
        return (Data(headerData), Data(bodyData))
    }

    private static func buildHTTPResponse(from headerStr: String, body: Data) -> HTTPURLResponse? {
        let lines = headerStr.components(separatedBy: "\r\n")
        guard let statusLine = lines.first else { return nil }

        let statusParts = statusLine.components(separatedBy: " ")
        guard statusParts.count >= 3,
              let statusCode = Int(statusParts[1]) else { return nil }

        var headers = [String: String]()
        for line in lines.dropFirst() {
            let parts = line.components(separatedBy: ": ")
            if parts.count == 2 {
                headers[parts[0]] = parts[1]
            }
        }

        return HTTPURLResponse(
            url: URL(string: "http://localhost")!,
            statusCode: statusCode,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        )
    }
}

actor SocketConnection {
    private let socket: Int32

    private init(socket: Int32) {
        self.socket = socket
    }

    static func connect(unixSocket path: String) async throws -> SocketConnection {
        let socketFd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard socketFd >= 0 else {
            throw NSError(domain: "DockerKit", code: Int(errno),
                          userInfo: [NSLocalizedDescriptionKey: "Failed to create socket: \(String(cString: strerror(errno)))"])
        }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        guard path.withCString({ ptr in
            strncpy(&addr.sun_path, ptr, MemoryLayout.size(ofValue: addr.sun_path) - 1) != nil
        }) else {
            Darwin.close(socketFd)
            throw NSError(domain: "DockerKit", code: -1,
                          userInfo: [NSLocalizedDescriptionKey: "Invalid socket path"])
        }

        let connectResult = withUnsafePointer(to: addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { rebound in
                Darwin.connect(socketFd, rebound, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }

        guard connectResult == 0 else {
            let err = errno
            Darwin.close(socketFd)
            throw NSError(domain: "DockerKit", code: Int(err),
                          userInfo: [NSLocalizedDescriptionKey: "Failed to connect to Docker socket: \(String(cString: strerror(err)))"])
        }

        return SocketConnection(socket: socketFd)
    }

    func write(_ data: Data) async throws {
        var remaining = data
        while !remaining.isEmpty {
            let written = remaining.withUnsafeBytes { ptr in
                Darwin.write(socket, ptr.baseAddress!, remaining.count)
            }
            guard written >= 0 else {
                throw NSError(domain: "DockerKit", code: Int(errno),
                              userInfo: [NSLocalizedDescriptionKey: "Write failed: \(String(cString: strerror(errno)))"])
            }
            remaining = remaining.advanced(by: Int(written))
        }
    }

    func read(count: Int) async throws -> Data {
        var buffer = [UInt8](repeating: 0, count: count)
        let bytesRead = buffer.withUnsafeMutableBufferPointer { ptr in
            Darwin.read(socket, ptr.baseAddress, count)
        }
        guard bytesRead >= 0 else {
            throw NSError(domain: "DockerKit", code: Int(errno),
                          userInfo: [NSLocalizedDescriptionKey: "Read failed: \(String(cString: strerror(errno)))"])
        }
        return Data(buffer[0..<Int(bytesRead)])
    }

    func close() {
        Darwin.close(socket)
    }
}
