import Foundation
import SystemConfiguration

// Upload-Server (optional, die Schnittstelle steht in der README) wie Uploader.cs in Control:
//   GET /api/ping, POST /api/upload (multipart, Feld "file"), DELETE /api/files/<id>,
//   POST /api/shorten (url, slug), DELETE /api/links/<code>, POST /api/admin-link
// Antworten als JSON; Fehler mit verstaendlichem Text (dieselben Saetze wie in Control).

struct ShotUpload {
    var id = "", url = "", raw = "", delete = "", type = "", name = ""
    var size = 0, width = 0, height = 0
}

struct ShotShort {
    var id = "", url = "", target = ""
}

struct ShotError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// Fortschritt beim Hochladen (0 bis 1), kommt auf einem Hintergrund-Thread
final class UploadProgress: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let report: @Sendable (Double) -> Void

    init(_ report: @escaping @Sendable (Double) -> Void) {
        self.report = report
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64, totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        if totalBytesExpectedToSend > 0 { report(Double(totalBytesSent) / Double(totalBytesExpectedToSend)) }
    }
}

struct ShotServer {
    let base: String
    let token: String

    init(url: String, token: String) {
        var u = url.trimmed
        while u.hasSuffix("/") { u.removeLast() }
        if !u.isEmpty && !u.lowercased().hasPrefix("http://") && !u.lowercased().hasPrefix("https://") { u = "https://" + u }
        base = u
        self.token = token.trimmed
    }

    var configured: Bool { !base.isEmpty && !token.isEmpty }

    // Name des Macs wie in den Systemeinstellungen (etwa "MacBook Pro von ...")
    static let deviceName: String = (SCDynamicStoreCopyComputerName(nil, nil) as String?)?
        .replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "") ?? ""

    private static let session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false
        c.httpCookieAcceptPolicy = .never
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        c.timeoutIntervalForRequest = 30
        c.timeoutIntervalForResource = 600
        c.waitsForConnectivity = false
        return URLSession(configuration: c)
    }()

    private func request(_ method: String, _ path: String) throws -> URLRequest {
        guard configured else { throw ShotError("Kein Upload-Server eingerichtet. Adresse und Token in den Einstellungen eintragen.") }
        guard let url = URL(string: base + path) else { throw ShotError("Die Adresse des Servers ist ungültig.") }
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        r.httpMethod = method
        r.setValue("Shot/" + AppModel.version + " (macOS)", forHTTPHeaderField: "User-Agent")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        return r
    }

    // Antwort lesen; Fehler als ShotError mit verstaendlichem Text
    private func send(_ r: URLRequest, body: Data? = nil, progress: UploadProgress? = nil) async throws -> [String: Any] {
        let result: (Data, URLResponse)
        do {
            if let b = body {
                result = try await ShotServer.session.upload(for: r, from: b, delegate: progress)
            } else {
                result = try await ShotServer.session.data(for: r)
            }
        } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw ShotError(ShotServer.netMessage(e))
        }
        let (data, resp) = result
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if code >= 200 && code < 300, let d = d { return d }
        var msg = d?["error"] as? String ?? ""
        if msg.isEmpty {
            if code == 401 || code == 403 { msg = "Token abgelehnt. Bitte in den Einstellungen prüfen." }
            else if code == 404 { msg = "Unter dieser Adresse läuft kein Shot-Server." }
            else if code == 413 { msg = "Die Datei ist zu groß für den Server." }
            else if code >= 200 && code < 300 { msg = "Unerwartete Antwort vom Server." }
            else { msg = "Server-Fehler \(code)." }
        }
        throw ShotError(msg)
    }

    private static func netMessage(_ e: URLError) -> String {
        switch e.code {
        case .cannotFindHost, .dnsLookupFailed: return "Server nicht gefunden. Adresse oder Internetverbindung prüfen."
        case .cannotConnectToHost, .notConnectedToInternet, .networkConnectionLost: return "Keine Verbindung zum Server."
        case .timedOut: return "Zeitüberschreitung beim Server."
        case .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot, .secureConnectionFailed:
            return "Sichere Verbindung fehlgeschlagen (Zertifikat)."
        default: return e.localizedDescription
        }
    }

    private static func str(_ d: [String: Any], _ k: String, _ def: String = "") -> String {
        if let s = d[k] as? String { return s }
        if let n = d[k] as? NSNumber { return n.stringValue }
        return def
    }

    private static func int(_ d: [String: Any], _ k: String, _ def: Int = 0) -> Int {
        (d[k] as? NSNumber)?.intValue ?? def
    }

    private static func enc(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    func ping() async throws -> String {
        let d = try await send(try request("GET", "/api/ping"))
        let max = ShotServer.int(d, "max_upload")
        let name = ShotServer.str(d, "name", "Server")
        return max > 0 ? name + " erreichbar, Uploads bis " + ShotFiles.formatSize(max) : name + " erreichbar"
    }

    func delete(_ remoteId: String) async throws {
        _ = try await send(try request("DELETE", "/api/files/" + ShotServer.enc(remoteId)))
    }

    func shorten(_ url: String, slug: String?) async throws -> ShotShort {
        var body = "url=" + ShotServer.enc(url)
        if let s = slug?.trimmed, !s.isEmpty { body += "&slug=" + ShotServer.enc(s) }
        var r = try request("POST", "/api/shorten")
        r.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data(body.utf8)
        let d = try await send(r)
        let res = ShotShort(id: ShotServer.str(d, "id"), url: ShotServer.str(d, "url"), target: ShotServer.str(d, "target", url))
        if res.url.isEmpty { throw ShotError("Der Server hat keinen Kurzlink geliefert. Ist er schon auf dem neuesten Stand?") }
        return res
    }

    func deleteLink(_ code: String) async throws {
        _ = try await send(try request("DELETE", "/api/links/" + ShotServer.enc(code)))
    }

    // Einmal-Link, mit dem der Browser ohne Token in die Verwaltung kommt
    func adminLink() async throws -> String {
        var r = try request("POST", "/api/admin-link")
        r.httpBody = Data()
        let d = try await send(r)
        let u = ShotServer.str(d, "url")
        if u.isEmpty { throw ShotError("Der Server kennt die Verwaltung noch nicht.") }
        return u
    }

    func upload(name: String, data: Data, type: String, progress: (@Sendable (Double) -> Void)? = nil) async throws -> ShotUpload {
        let boundary = "----ShotBoundary" + UUID().uuidString.replacingOccurrences(of: "-", with: "")
        let safe = (name.isEmpty ? "datei" : name).replacingOccurrences(of: "\"", with: "'").replacingOccurrences(of: "\r", with: "").replacingOccurrences(of: "\n", with: "")
        var body = Data()
        // Herkunft (der Server kann danach filtern) und Name dieses Macs
        func field(_ key: String, _ value: String) -> Data {
            Data(("--" + boundary + "\r\nContent-Disposition: form-data; name=\"" + key + "\"\r\n\r\n" + value + "\r\n").utf8)
        }
        body.append(field("source", "mac"))
        if !ShotServer.deviceName.isEmpty { body.append(field("device", ShotServer.deviceName)) }
        body.append(Data(("--" + boundary + "\r\n" +
                          "Content-Disposition: form-data; name=\"file\"; filename=\"" + safe + "\"\r\n" +
                          "Content-Type: " + (type.isEmpty ? "application/octet-stream" : type) + "\r\n\r\n").utf8))
        body.append(data)
        body.append(Data(("\r\n--" + boundary + "--\r\n").utf8))
        var r = try request("POST", "/api/upload")
        r.timeoutInterval = 300
        r.setValue("multipart/form-data; boundary=" + boundary, forHTTPHeaderField: "Content-Type")
        let d = try await send(r, body: body, progress: progress.map { UploadProgress($0) })
        progress?(1)
        let res = ShotUpload(id: ShotServer.str(d, "id"), url: ShotServer.str(d, "url"), raw: ShotServer.str(d, "raw"), delete: ShotServer.str(d, "delete"),
                             type: ShotServer.str(d, "type"), name: ShotServer.str(d, "name", name), size: ShotServer.int(d, "size", data.count),
                             width: ShotServer.int(d, "width"), height: ShotServer.int(d, "height"))
        if res.url.isEmpty { throw ShotError("Der Server hat keinen Link geliefert.") }
        return res
    }

    func upload(file url: URL, progress: (@Sendable (Double) -> Void)? = nil) async throws -> ShotUpload {
        let data: Data
        do {
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            throw ShotError("Datei nicht lesbar: " + error.localizedDescription)
        }
        return try await upload(name: url.lastPathComponent, data: data, type: ShotFiles.mime(url.path), progress: progress)
    }
}
