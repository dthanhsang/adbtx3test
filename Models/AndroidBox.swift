import Foundation
import AuthenticationServices
import UIKit

struct AndroidBox: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var nickname: String
    var isCustomName: Bool = false
    var host: String
    var port: UInt16 = 5555
    var lastSeen: Date = .now

    // Định danh MAC, vị trí GPS & theo dõi trạng thái làm việc
    var macAddress: String?
    var latitude: Double?
    var longitude: Double?
    var locationName: String?
    var isCompleted: Bool = false
    var completedAt: Date?
    var note: String?
    var airDroidEmail: String?

    var address: String { "\(host):\(port)" }

    /// Tên hiển thị ưu tiên: tên người dùng tự sửa -> địa chỉ MAC -> IP
    var displayTitle: String {
        if isCustomName {
            let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let mac = macAddress?.trimmingCharacters(in: .whitespacesAndNewlines), !mac.isEmpty {
            return mac.uppercased()
        }
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? host : trimmed
    }

    var hasLocation: Bool {
        latitude != nil && longitude != nil
    }

    var coordinateText: String? {
        guard let latitude, let longitude else { return nil }
        return String(format: "%.5f, %.5f", latitude, longitude)
    }

    var mapsURL: URL? {
        guard let latitude, let longitude else { return nil }
        return URL(string: "https://maps.google.com/?q=\(latitude),\(longitude)")
    }

    enum CodingKeys: String, CodingKey {
        case id, nickname, isCustomName, host, port, lastSeen
        case macAddress, latitude, longitude, locationName
        case isCompleted, completedAt, note, airDroidEmail
    }

    init(
        id: UUID = UUID(),
        nickname: String,
        isCustomName: Bool = false,
        host: String,
        port: UInt16 = 5555,
        lastSeen: Date = .now,
        macAddress: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        locationName: String? = nil,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        note: String? = nil,
        airDroidEmail: String? = nil
    ) {
        self.id = id
        self.nickname = nickname
        self.isCustomName = isCustomName
        self.host = host
        self.port = port
        self.lastSeen = lastSeen
        self.macAddress = macAddress
        self.latitude = latitude
        self.longitude = longitude
        self.locationName = locationName
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.note = note
        self.airDroidEmail = airDroidEmail
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        nickname = try c.decode(String.self, forKey: .nickname)
        host = try c.decode(String.self, forKey: .host)
        port = try c.decodeIfPresent(UInt16.self, forKey: .port) ?? 5555
        lastSeen = try c.decodeIfPresent(Date.self, forKey: .lastSeen) ?? .now
        macAddress = try c.decodeIfPresent(String.self, forKey: .macAddress)
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        locationName = try c.decodeIfPresent(String.self, forKey: .locationName)
        isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        completedAt = try c.decodeIfPresent(Date.self, forKey: .completedAt)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        airDroidEmail = try c.decodeIfPresent(String.self, forKey: .airDroidEmail)
        if let explicitCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustomName) {
            isCustomName = explicitCustom
        } else {
            let autoIP = "Box \(host)"
            isCustomName = (nickname != host && nickname != autoIP && nickname != macAddress)
        }
    }
}

enum BoxServiceType: String, CaseIterable, Identifiable, Codable {
    case international = "Truyền hình quốc tế"
    case japanese = "Truyền hình nhật"
    case newhome = "Newhome"
    case sakura = "Sakura"

    var id: String { rawValue }
}

enum InstallationActionType: String, CaseIterable, Identifiable, Codable {
    case newInstall = "Lắp đặt mới"
    case retrieve = "Thu hồi box"
    case replaceFaulty = "Thay thế box lỗi"
    case switchService = "Chuyển đổi dịch vụ"
    case reinstall = "Cài lại"

    var id: String { rawValue }
}

struct BoxInstallation: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var actionType: InstallationActionType = .newInstall
    var address: String
    var macAddress: String
    var oldMacAddress: String?
    var service: BoxServiceType
    var previousService: BoxServiceType?
    var room: String?
    var email: String?
    var internationalId: String?
    var serviceId: String?
    var expiryDays: String?
    var expiryAt: Date?
    var note: String?
    var latitude: Double?
    var longitude: Double?
    var installedAt: Date = .now

    var hasLocation: Bool {
        latitude != nil && longitude != nil
    }

    var mapsURL: URL? {
        guard let latitude, let longitude else { return nil }
        return URL(string: "https://maps.google.com/?q=\(latitude),\(longitude)")
    }

    func parsedInitialExpiryDays() -> Int? {
        guard let raw = expiryDays?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let range = raw.range(of: #"\d+"#, options: .regularExpression) else { return nil }
        let n = Int(raw[range])
        guard let n, n >= 0, n <= 36_500 else { return nil }
        return n
    }

    func effectiveExpiryAt() -> Date? {
        if let expiryAt { return expiryAt }
        guard let days = parsedInitialExpiryDays() else { return nil }
        return installedAt.addingTimeInterval(Double(days) * 86_400)
    }

    func remainingExpiryDays(now: Date = .now) -> Int? {
        guard let target = effectiveExpiryAt() else { return nil }
        let diff = target.timeIntervalSince(now)
        if diff <= 0 { return 0 }
        let d = ceil(diff / 86_400)
        guard d.isFinite, d >= 0, d <= 36_500 else { return 0 }
        return Int(d)
    }

    func isExpiringSoon(now: Date = .now) -> Bool {
        guard let rem = remainingExpiryDays(now: now) else { return false }
        return rem <= 3
    }

    func expiryDisplayText(now: Date = .now) -> String? {
        guard let rem = remainingExpiryDays(now: now) else {
            let trimmed = expiryDays?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return trimmed.isEmpty ? nil : trimmed
        }
        if rem <= 0 { return "Đã hết hạn" }
        if rem <= 3 { return "Còn \(rem) ngày (sắp hết hạn)" }
        return "Còn \(rem) ngày"
    }

    var activationMessage: String {
        var tokens: [String] = []
        let svcKey: String
        switch service {
        case .international: svcKey = "stv"
        case .japanese: svcKey = "itv"
        case .sakura: svcKey = "stv(sakura)"
        case .newhome: svcKey = "newhome"
        }
        let actionPrefix: String
        switch actionType {
        case .newInstall:
            actionPrefix = "lắp mới dv \(svcKey)"
        case .switchService:
            let prevKey: String
            switch previousService {
            case .international: prevKey = "stv"
            case .japanese: prevKey = "itv"
            case .sakura: prevKey = "stv(sakura)"
            case .newhome: prevKey = "newhome"
            case nil: prevKey = ""
            }
            actionPrefix = prevKey.isEmpty ? "đổi dịch vụ \(svcKey)" : "đổi dịch vụ \(prevKey) -> \(svcKey)"
        case .retrieve:
            actionPrefix = "thu hồi box dv \(svcKey)"
        case .replaceFaulty:
            actionPrefix = "thay thế box lỗi dv \(svcKey)"
        case .reinstall:
            actionPrefix = "cài lại dv \(svcKey)"
        }
        tokens.append(actionPrefix)
        let macClean = macAddress
            .replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if !macClean.isEmpty { tokens.append("mac: \(macClean)") }
        if let iid = internationalId?.trimmingCharacters(in: .whitespacesAndNewlines), !iid.isEmpty {
            tokens.append("id: \(iid)")
        }
        if service != .international,
           let sid = serviceId?.trimmingCharacters(in: .whitespacesAndNewlines), !sid.isEmpty {
            let sidKey = service == .sakura ? "sakura" : (service == .japanese ? "itv" : "newhome"); tokens.append("id \(sidKey): \(sid)")
        }
        if let em = email?.trimmingCharacters(in: .whitespacesAndNewlines), !em.isEmpty {
            tokens.append("email: \(em)")
        }
        if let rem = remainingExpiryDays() {
            tokens.append(rem <= 0 ? "đã hết hạn" : "còn \(rem) ngày")
        } else if let ex = expiryDays?.trimmingCharacters(in: .whitespacesAndNewlines), !ex.isEmpty {
            tokens.append(ex)
        }
        if let n = note?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty {
            tokens.append(n)
        }
        if let r = room?.trimmingCharacters(in: .whitespacesAndNewlines), !r.isEmpty {
            tokens.append(r)
        }
        let addr = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if !addr.isEmpty { tokens.append(addr) }
        return tokens.joined(separator: " ")
    }

    enum CodingKeys: String, CodingKey {
        case id, actionType, address, macAddress, oldMacAddress, service, previousService, room, email, internationalId, serviceId, expiryDays, expiryAt, note, latitude, longitude, installedAt
    }

    init(
        id: UUID = UUID(),
        actionType: InstallationActionType = .newInstall,
        address: String,
        macAddress: String,
        oldMacAddress: String? = nil,
        service: BoxServiceType,
        previousService: BoxServiceType? = nil,
        room: String? = nil,
        email: String? = nil,
        internationalId: String? = nil,
        serviceId: String? = nil,
        expiryDays: String? = nil,
        expiryAt: Date? = nil,
        note: String? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        installedAt: Date = .now
    ) {
        self.id = id
        self.actionType = actionType
        self.address = address
        self.macAddress = macAddress
        self.oldMacAddress = oldMacAddress
        self.service = service
        self.previousService = previousService
        self.room = room
        self.email = email
        self.internationalId = internationalId
        self.serviceId = serviceId
        self.expiryDays = expiryDays
        self.expiryAt = expiryAt
        self.note = note
        self.latitude = latitude
        self.longitude = longitude
        self.installedAt = installedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        actionType = try c.decodeIfPresent(InstallationActionType.self, forKey: .actionType) ?? .newInstall
        address = try c.decode(String.self, forKey: .address)
        macAddress = try c.decode(String.self, forKey: .macAddress)
        oldMacAddress = try c.decodeIfPresent(String.self, forKey: .oldMacAddress)
        service = try c.decode(BoxServiceType.self, forKey: .service)
        previousService = try c.decodeIfPresent(BoxServiceType.self, forKey: .previousService)
        room = try c.decodeIfPresent(String.self, forKey: .room)
        email = try c.decodeIfPresent(String.self, forKey: .email)
        internationalId = try c.decodeIfPresent(String.self, forKey: .internationalId)
        serviceId = try c.decodeIfPresent(String.self, forKey: .serviceId)
        expiryDays = try c.decodeIfPresent(String.self, forKey: .expiryDays)
        expiryAt = try c.decodeIfPresent(Date.self, forKey: .expiryAt)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        installedAt = try c.decodeIfPresent(Date.self, forKey: .installedAt) ?? .now
    }
}

struct ADBMacro: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var command: String
}

struct InstallationHistoryEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var installationId: UUID
    var timestamp: Date = .now
    var actionType: InstallationActionType
    var summary: String
    var macAddress: String
    var oldMacAddress: String?
    var service: BoxServiceType
    var previousService: BoxServiceType?
    var address: String
    var room: String?
    var note: String?
    var updatedBy: String?
}

struct BoxBackupPayload: Codable {
    var app: String = "DTS ADB"
    var version: Int = 4
    var exportedAt: Date = .now
    var boxes: [AndroidBox]
    var macros: [ADBMacro]?
    var installations: [BoxInstallation]?
    var installationHistory: [InstallationHistoryEntry]?
}

struct CommandEntry: Identifiable {
    let id = UUID()
    let command: String
    let output: String
    let date = Date()
    let succeeded: Bool
    let exitCode: Int?
    let durationMs: Int

    var statusLabel: String {
        if let code = exitCode {
            return succeeded ? "OK (exit \(code))" : "Lỗi (exit \(code))"
        }
        return succeeded ? "Đã gửi" : "Thất bại"
    }
}

enum ADBLogLevel: String, CaseIterable {
    case info = "INFO"
    case command = "CMD"
    case output = "OUT"
    case warning = "WARN"
    case error = "ERR"
}

struct ADBLogEntry: Identifiable {
    let id = UUID()
    let timestamp = Date()
    let level: ADBLogLevel
    let message: String
    let command: String?

    init(level: ADBLogLevel, message: String, command: String? = nil) {
        self.level = level
        self.message = message
        self.command = command
    }

    var formattedTime: String {
        Self.formatter.string(from: timestamp)
    }

    var formattedLine: String {
        switch level {
        case .command:
            let cmd = (command?.isEmpty == false ? command! : message)
            return "[\(formattedTime)] C:\\> \(cmd)"
        case .output:
            return "[\(formattedTime)] \(message)"
        case .info:
            return "[\(formattedTime)] [INFO] \(message)"
        case .warning:
            return "[\(formattedTime)] [WARN] \(message)"
        case .error:
            if let command, !command.isEmpty {
                return "[\(formattedTime)] [ERR] \(command) — \(message)"
            }
            return "[\(formattedTime)] [ERR] \(message)"
        }
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()
}

struct ParsedActivationMessage {
    var actionType: InstallationActionType = .newInstall
    var service: BoxServiceType? = nil
    var mac: String = ""
    var internationalId: String = ""
    var serviceId: String = ""
    var email: String = ""
    var expiryDays: String = ""
    var note: String = ""
    var room: String = ""
    var address: String = ""
}

enum ActivationMessageParser {
    private static func firstMatch(_ pattern: String, in text: String, options: NSRegularExpression.Options = [.caseInsensitive]) -> (full: String, group1: String)? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let m = re.firstMatch(in: text, range: range),
              let fullR = Range(m.range, in: text) else { return nil }
        let full = String(text[fullR])
        let g1: String
        if m.numberOfRanges > 1, let g1R = Range(m.range(at: 1), in: text) {
            g1 = String(text[g1R])
        } else {
            g1 = full
        }
        return (full, g1)
    }

    private static func replaceRegex(_ pattern: String, in text: String, with replacement: String = " ") -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return re.stringByReplacingMatches(in: text, range: range, withTemplate: replacement)
    }

    static func parse(_ raw: String) -> ParsedActivationMessage {
        var work = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let low = work.lowercased()

        // 0. Tác vụ
        var actionType: InstallationActionType = .newInstall
        if firstMatch(#"\b(cài\s*lại|cai\s*lai)\b"#, in: low) != nil {
            actionType = .reinstall
        } else if firstMatch(#"\b(thu\s*hồi|thu\s*hoi)\b"#, in: low) != nil {
            actionType = .retrieve
        } else if firstMatch(#"\b(đổi\s*dịch\s*vụ|doi\s*dich\s*vu|chuyển\s*dịch\s*vụ|chuyen\s*dich\s*vu)\b"#, in: low) != nil {
            actionType = .switchService
        } else if firstMatch(#"\b(thay\s*thế|thay\s*the|đổi\s*box|doi\s*box)\b"#, in: low) != nil {
            actionType = .replaceFaulty
        }

        // 1. Ưu tiên dịch vụ trong dấu ngoặc đơn: stv(itv), stv(sakura)
        var service: BoxServiceType? = nil
        if let m = firstMatch(#"\(([^)]+)\)"#, in: low) {
            let inner = m.group1
            if inner.contains("sakura") { service = .sakura }
            else if inner.contains("newhome") || inner.contains("new home") { service = .newhome }
            else if inner.contains("itv") || inner.contains("nhật") || inner.contains("nhat") || inner.contains("japan") { service = .japanese }
            else if inner.contains("quốc tế") || inner.contains("quoc te") || inner.contains("qt") || inner.contains("international") { service = .international }
        }

        // 2. Nhãn id <dịch vụ>
        if service == nil {
            if firstMatch(#"\bid\s*sakura\b"#, in: low) != nil { service = .sakura }
            else if firstMatch(#"\bid\s*(?:itv|nhật|nhat|japan)\b"#, in: low) != nil { service = .japanese }
            else if firstMatch(#"\bid\s*newhome\b"#, in: low) != nil { service = .newhome }
        }

        // 3. Từ khóa dịch vụ
        if service == nil {
            if low.contains("sakura") { service = .sakura }
            else if low.contains("newhome") || low.contains("new home") { service = .newhome }
            else if firstMatch(#"\bitv\b"#, in: low) != nil
                        || low.contains("truyền hình nhật") || low.contains("truyen hinh nhat")
                        || low.contains("nhật") || low.contains("nhat") || low.contains("japan") {
                service = .japanese
            } else if low.contains("quốc tế") || low.contains("quoc te") || low.contains("international") {
                service = .international
            }
        }

        // 4. Tách ghi chú sau dấu chấm ". "
        var note = ""
        if let m = firstMatch(#"\.\s+([A-ZÀ-Ỹa-zà-ỹ].+)$"#, in: work) {
            let cand = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            if firstMatch(#"^(mac|id|email|phòng|phong|tầng|tang)\b"#, in: cand) == nil {
                note = cand
                if let r = work.range(of: m.full) {
                    work = String(work[..<r.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
        }

        // 5. Xóa cụm mở đầu ("kích hoạt stv(itv)", "kích hoạt dv stv(sakura)", "Cài lại Newhome")
        work = replaceRegex(
            #"^\s*(?:kích\s+hoạt|kich\s+hoat|lắp\s+mới|lap\s+moi|cài\s+lại|cai\s+lai|thu\s+hồi|thu\s+hoi|đổi\s+dịch\s+vụ|chuyển\s+dịch\s+vụ|thay\s+thế(?:\s+box\s+lỗi)?)(?:\s+(?:dv|dịch\s+vụ|dich\s+vu))?(?:\s+(?:truyền\s+hình\s+(?:quốc\s+tế|nhật)|truyen\s+hinh\s+(?:quoc\s+te|nhat)|stv\s*\([^)]*\)|itv\s*\([^)]*\)|sakura|newhome|itv|stv))?"#,
            in: work
        )

        // 6. MAC
        var mac = ""
        if let m = firstMatch(#"\bmac\s*[:\-]?\s*([0-9a-f]{2}(?:[:\-][0-9a-f]{2}){5}|[0-9a-f]{12})\b"#, in: work) {
            let hex = m.group1.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").uppercased()
            var pairs: [String] = []
            var idx = hex.startIndex
            while idx < hex.endIndex {
                let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
                pairs.append(String(hex[idx..<next]))
                idx = next
            }
            mac = pairs.joined(separator: ":")
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // 7. ID dịch vụ trước
        var serviceId = ""
        if let m = firstMatch(#"\bid\s*(?:sakura|itv|nhật|nhat|japan|newhome)\s*[:\-]?\s*([A-Za-z0-9_\-]+)"#, in: work) {
            serviceId = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // 8. ID chung
        var intlId = ""
        if let m = firstMatch(#"\bid\s*(?:quốc\s*tế|quoc\s*te|qt|stv)?\s*[:\-]?\s*([A-Za-z0-9_\-]+)"#, in: work) {
            intlId = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // Quy tắc Newhome: nếu chỉ có 1 ID chung và không nhắc tới STV -> coi là ID Newhome, bỏ trống STV
        if service == .newhome && serviceId.isEmpty && !intlId.isEmpty && !low.contains("stv") {
            serviceId = intlId
            intlId = ""
        }

        // 9. Email
        var email = ""
        if let m = firstMatch(#"(?:email\s*[:\-]?\s*)?([A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,})"#, in: work) {
            email = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // 10. Hạn sử dụng (hỗ trợ "còn 9 ngày stv, 2 ngày itv" và "còn 314 ngày")
        var expiryDays = ""
        if let m = firstMatch(#"\b(còn\s+\d+\s*ngày(?:\s+(?:stv|itv|sakura|newhome|quốc\s*tế|nhật))?(?:\s*[,;/]\s*(?:còn\s+)?\d+\s*ngày(?:\s+(?:stv|itv|sakura|newhome|quốc\s*tế|nhật))?)*)"#, in: work) {
            expiryDays = m.group1.trimmingCharacters(in: CharacterSet(charactersIn: " ,;-"))
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // 11. Phòng / Tầng
        var room = ""
        if let m = firstMatch(#"\b((?:tầng|tang|phòng|phong)\s*[A-Za-z0-9]+|p\.?\s*\d+[A-Za-z]?)"#, in: work) {
            room = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        let cleaned = replaceRegex(#"\s*[-–—,;]+\s*"#, in: work)
        let address = replaceRegex(#"\s+"#, in: cleaned).trimmingCharacters(in: CharacterSet(charactersIn: " ,;-–—."))

        return ParsedActivationMessage(
            actionType: actionType,
            service: service,
            mac: mac,
            internationalId: intlId,
            serviceId: serviceId,
            email: email,
            expiryDays: expiryDays,
            note: note,
            room: room,
            address: address
        )
    }
}


// MARK: - Kho Box & Tài khoản (Dark Mode, tự trừ kho khi lắp mới)

enum WarehouseStatus: String, Codable, CaseIterable, Identifiable {
    case inStock = "Trong kho"
    case carried = "Mang đi"
    case installed = "Đã lắp"
    case faulty = "Lỗi / BH"

    var id: String { rawValue }
}

struct WarehouseBox: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var mac: String
    var model: String = "TX3 Mini 2/16"
    var source: String = "Lô mới"
    var status: WarehouseStatus = .inStock
    var note: String = ""
    var importedAt: Date = Date()
}

func normalizeWarehouseMac(_ raw: String) -> String {
    let hex = raw.uppercased().filter { ("0"..."9").contains($0) || ("A"..."F").contains($0) }
    guard hex.count == 12 else { return raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() }
    var pairs: [String] = []
    var idx = hex.startIndex
    for _ in 0..<6 {
        let next = hex.index(idx, offsetBy: 2)
        pairs.append(String(hex[idx..<next]))
        idx = next
    }
    return pairs.joined(separator: ":")
}

@MainActor
final class WarehouseStore: ObservableObject {
    @Published var boxes: [WarehouseBox] = []
    private let key = "dts_warehouse_boxes_v1"

    init() { load() }

    var totalCount: Int { boxes.count }
    var inStockCount: Int { boxes.filter { $0.status == .inStock }.count }
    var carriedCount: Int { boxes.filter { $0.status == .carried }.count }
    var installedCount: Int { boxes.filter { $0.status == .installed }.count }
    var faultyCount: Int { boxes.filter { $0.status == .faulty }.count }

    func findByMac(_ raw: String) -> WarehouseBox? {
        let norm = normalizeWarehouseMac(raw)
        guard !norm.isEmpty else { return nil }
        return boxes.first { normalizeWarehouseMac($0.mac) == norm }
    }

    @discardableResult
    func importBox(mac rawMac: String, model: String = "TX3 Mini 2/16", source: String = "Lô mới", note: String = "") -> (Bool, String) {
        let mac = normalizeWarehouseMac(rawMac)
        guard mac.count >= 11 else { return (false, "Địa chỉ MAC chưa hợp lệ") }
        if let existing = findByMac(mac) {
            return (false, "MAC \(mac) đã có trong kho (\(existing.status.rawValue))")
        }
        boxes.insert(
            WarehouseBox(
                mac: mac,
                model: model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "TX3 Mini 2/16" : model.trimmingCharacters(in: .whitespacesAndNewlines),
                source: source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nhập mới" : source.trimmingCharacters(in: .whitespacesAndNewlines),
                status: .inStock,
                note: note.trimmingCharacters(in: .whitespacesAndNewlines)
            ),
            at: 0
        )
        save()
        return (true, "Đã nhập kho (+1): \(mac)")
    }

    func setStatus(id: UUID, status: WarehouseStatus, note: String? = nil) {
        guard let idx = boxes.firstIndex(where: { $0.id == id }) else { return }
        boxes[idx].status = status
        if let n = note { boxes[idx].note = n }
        save()
    }

    func isPlaceholderMac(_ mac: String) -> Bool {
        mac.uppercased().hasPrefix("CHUA-MAC-")
    }

    func importBulkWithoutMac(quantity: Int, model: String = "TX3 Mini 2/16", source: String = "Nhập lô", note: String = "") -> (Bool, String) {
        guard quantity >= 1 else { return (false, "Số lượng phải lớn hơn 0") }
        let qty = min(quantity, 200)
        let cleanModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "TX3 Mini 2/16" : model.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanSource = source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Nhập lô" : source.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let df = DateFormatter()
        df.dateFormat = "ddMM-HHmm"
        let tag = df.string(from: .now)
        for i in 1...qty {
            let code = String(format: "CHUA-MAC-%@-%02d", tag, i)
            boxes.insert(WarehouseBox(mac: code, model: cleanModel, source: cleanSource, status: .inStock, note: cleanNote), at: 0)
        }
        save()
        return (true, "Đã nhập lô (+\(qty) box): \(cleanModel)")
    }

    func assignMacToBox(id: UUID, rawMac: String) -> (Bool, String) {
        let mac = normalizeWarehouseMac(rawMac)
        guard mac.count >= 11 else { return (false, "Địa chỉ MAC chưa hợp lệ") }
        if let dup = boxes.first(where: { $0.id != id && !isPlaceholderMac($0.mac) && normalizeWarehouseMac($0.mac) == mac }) {
            return (false, "MAC \(mac) đã có trong kho (\(dup.status.rawValue))")
        }
        guard let idx = boxes.firstIndex(where: { $0.id == id }) else {
            return (false, "Không tìm thấy box trong kho")
        }
        boxes[idx].mac = mac
        save()
        return (true, "Đã gắn MAC: \(mac)")
    }

    private func canonicalOcrMac(_ raw: String) -> String {
        let filtered = normalizeWarehouseMac(raw).filter { $0.isLetter || $0.isNumber }
        return String(filtered.map { ch -> Character in
            switch ch {
            case "O": return "0"
            case "I", "L": return "1"
            case "Z": return "2"
            case "S": return "5"
            case "G": return "6"
            case "B": return "8"
            default: return ch
            }
        })
    }

    @discardableResult
    func markInstalledIfInWarehouse(_ rawMac: String, locationNote: String = "") -> Bool {
        let norm = normalizeWarehouseMac(rawMac)
        guard !norm.isEmpty else { return false }
        var matchedIdx = boxes.firstIndex {
            ($0.status == .inStock || $0.status == .carried) &&
                !isPlaceholderMac($0.mac) &&
                normalizeWarehouseMac($0.mac) == norm
        }
        if matchedIdx == nil {
            let targetCanon = canonicalOcrMac(norm)
            if targetCanon.count == 12 {
                let candidates = boxes.indices.filter { i in
                    let b = boxes[i]
                    return (b.status == .inStock || b.status == .carried) &&
                        !isPlaceholderMac(b.mac) &&
                        canonicalOcrMac(b.mac) == targetCanon
                }
                if candidates.count == 1 {
                    matchedIdx = candidates.first
                }
            }
        }
        guard let idx = matchedIdx else { return false }
        boxes[idx].status = .installed
        if !locationNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            boxes[idx].note = locationNote.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        save()
        return true
    }

    @discardableResult
    func recallToStock(_ rawMac: String) -> Bool {
        let norm = normalizeWarehouseMac(rawMac)
        guard !norm.isEmpty, let idx = boxes.firstIndex(where: { normalizeWarehouseMac($0.mac) == norm }) else { return false }
        boxes[idx].status = .inStock
        boxes[idx].note = "Thu hồi về kho"
        save()
        return true
    }

    func deleteBox(id: UUID) {
        boxes.removeAll { $0.id == id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(boxes) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([WarehouseBox].self, from: data) else { return }
        boxes = decoded
    }
}

struct DtsAccount: Codable, Equatable {
    var name: String
    var email: String
}

@MainActor
final class DtsAuthStore: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var currentUser: DtsAccount? = nil
    @Published var lastOtpCode: String = ""

    private let loggedKey = "dts_auth_logged_in_v1"
    private let userKey = "dts_auth_current_user_v1"
    private let accountsKey = "dts_auth_accounts_v1"

    init() {
        isLoggedIn = UserDefaults.standard.bool(forKey: loggedKey)
        if let data = UserDefaults.standard.data(forKey: userKey),
           let u = try? JSONDecoder().decode(DtsAccount.self, from: data) {
            currentUser = u
        }
    }

    private struct StoredCred: Codable {
        var name: String
        var password: String
    }

    private func loadAccounts() -> [String: StoredCred] {
        guard let data = UserDefaults.standard.data(forKey: accountsKey),
              let dict = try? JSONDecoder().decode([String: StoredCred].self, from: data) else { return [:] }
        return dict
    }

    private func saveAccounts(_ dict: [String: StoredCred]) {
        if let data = try? JSONEncoder().encode(dict) {
            UserDefaults.standard.set(data, forKey: accountsKey)
        }
    }

    func register(name: String, email: String, password: String) -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let nm = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? (em.split(separator: "@").first.map(String.init) ?? "Kỹ thuật viên") : name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard em.contains("@"), em.contains(".") else { return (false, "Email chưa hợp lệ") }
        guard password.count >= 6 else { return (false, "Mật khẩu cần tối thiểu 6 ký tự") }
        var accounts = loadAccounts()
        if accounts[em] != nil { return (false, "Email này đã được đăng ký") }
        accounts[em] = StoredCred(name: nm, password: password)
        saveAccounts(accounts)
        setLoggedIn(DtsAccount(name: nm, email: em))
        return (true, "Đăng ký thành công")
    }

    func login(email: String, password: String) -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard em.contains("@") else { return (false, "Email chưa hợp lệ") }
        let accounts = loadAccounts()
        guard let cred = accounts[em] else { return (false, "Chưa có tài khoản cho email này. Hãy tạo tài khoản mới.") }
        guard cred.password == password else { return (false, "Mật khẩu không đúng") }
        setLoggedIn(DtsAccount(name: cred.name, email: em))
        return (true, "Đăng nhập thành công")
    }

    func loginQuick(name: String, email: String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let nm = name.trimmingCharacters(in: .whitespacesAndNewlines)
        setLoggedIn(DtsAccount(name: nm.isEmpty ? "Kỹ thuật viên" : nm, email: em.isEmpty ? "user@dts.local" : em))
    }

    func requestResetOtp(email: String) -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard em.contains("@") else { return (false, "Vui lòng nhập email hợp lệ") }
        let code = String(100000 + Int.random(in: 0...899999))
        lastOtpCode = code
        return (true, code)
    }

    func verifyResetOtp(_ entered: String) -> Bool {
        !lastOtpCode.isEmpty && entered.trimmingCharacters(in: .whitespacesAndNewlines) == lastOtpCode
    }

    func resetPassword(email: String, newPassword: String) -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard newPassword.count >= 6 else { return (false, "Mật khẩu mới cần tối thiểu 6 ký tự") }
        var accounts = loadAccounts()
        let nm = accounts[em]?.name ?? (em.split(separator: "@").first.map(String.init) ?? "Kỹ thuật viên")
        accounts[em] = StoredCred(name: nm, password: newPassword)
        saveAccounts(accounts)
        lastOtpCode = ""
        return (true, "Đổi mật khẩu thành công")
    }

    func logout() {
        isLoggedIn = false
        currentUser = nil
        UserDefaults.standard.set(false, forKey: loggedKey)
        UserDefaults.standard.removeObject(forKey: userKey)
    }

    private func setLoggedIn(_ user: DtsAccount) {
        currentUser = user
        isLoggedIn = true
        UserDefaults.standard.set(true, forKey: loggedKey)
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: userKey)
        }
    }

    private let firebaseApiKey = "AIzaSyCNUSzUGHwx95JL4JFTcLkd--ihWBRlqso"

    private func mapAuthError(_ code: String) -> String {
        if code.contains("EMAIL_EXISTS") { return "Email này đã được đăng ký" }
        if code.contains("INVALID_EMAIL") { return "Email chưa đúng định dạng" }
        if code.contains("WEAK_PASSWORD") { return "Mật khẩu cần tối thiểu 6 ký tự" }
        if code.contains("EMAIL_NOT_FOUND") || code.contains("INVALID_PASSWORD") || code.contains("INVALID_LOGIN_CREDENTIALS") {
            return "Email hoặc mật khẩu không đúng"
        }
        if code.contains("TOO_MANY_ATTEMPTS") { return "Thử quá nhiều lần, vui lòng đợi vài phút" }
        if code.contains("OPERATION_NOT_ALLOWED") { return "Chưa bật đăng nhập Email/Mật khẩu trong hệ thống" }
        return "Không thể kết nối (\(code))"
    }

    private func postIdentity(endpoint: String, body: [String: Any]) async -> (Bool, [String: Any]) {
        guard let url = URL(string: "https://identitytoolkit.googleapis.com/v1/\(endpoint)?key=\(firebaseApiKey)") else {
            return (false, ["error": ["message": "BAD_URL"]])
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 12
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let status = (resp as? HTTPURLResponse)?.statusCode ?? 500
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            return ((200...299).contains(status), json)
        } catch {
            return (false, ["error": ["message": error.localizedDescription]])
        }
    }

    func registerRemote(name: String, email: String, password: String) async -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let nm = name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (em.split(separator: "@").first.map(String.init) ?? "Kỹ thuật viên")
            : name.trimmingCharacters(in: .whitespacesAndNewlines)
        let (ok, res) = await postIdentity(endpoint: "accounts:signUp", body: [
            "email": em, "password": password, "returnSecureToken": true
        ])
        if !ok {
            let err = (res["error"] as? [String: Any])?["message"] as? String ?? "ERROR"
            return (false, mapAuthError(err))
        }
        if let token = res["idToken"] as? String, !token.isEmpty {
            UserDefaults.standard.set(token, forKey: "dts_id_token_v1")
            _ = await postIdentity(endpoint: "accounts:update", body: ["idToken": token, "displayName": nm])
        }
        if let rt = res["refreshToken"] as? String {
            UserDefaults.standard.set(rt, forKey: "dts_refresh_token_v1")
        }
        setLoggedIn(DtsAccount(name: nm, email: em))
        return (true, "Đăng ký thành công")
    }

    func loginRemote(email: String, password: String) async -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let (ok, res) = await postIdentity(endpoint: "accounts:signInWithPassword", body: [
            "email": em, "password": password, "returnSecureToken": true
        ])
        if !ok {
            let err = (res["error"] as? [String: Any])?["message"] as? String ?? "ERROR"
            return (false, mapAuthError(err))
        }
        let nm = (res["displayName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (em.split(separator: "@").first.map(String.init) ?? "Kỹ thuật viên")
        if let token = res["idToken"] as? String { UserDefaults.standard.set(token, forKey: "dts_id_token_v1") }
        if let rt = res["refreshToken"] as? String { UserDefaults.standard.set(rt, forKey: "dts_refresh_token_v1") }
        setLoggedIn(DtsAccount(name: nm, email: em))
        return (true, "Đăng nhập thành công")
    }

    func sendPasswordResetEmail(email: String) async -> (Bool, String) {
        let em = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard em.contains("@") else { return (false, "Vui lòng nhập email hợp lệ") }
        let (ok, res) = await postIdentity(endpoint: "accounts:sendOobCode", body: [
            "requestType": "PASSWORD_RESET", "email": em
        ])
        if !ok {
            let err = (res["error"] as? [String: Any])?["message"] as? String ?? "ERROR"
            return (false, mapAuthError(err))
        }
        return (true, "Đã gửi email khôi phục mật khẩu tới \(em). Hãy kiểm tra hộp thư (kể cả thư rác).")
    }

    private let googleClientID = "1080487133665-9g601775rlctnn4jl2t53hnjh2jfmldg.apps.googleusercontent.com"
    private let googleReversedScheme = "com.googleusercontent.apps.1080487133665-9g601775rlctnn4jl2t53hnjh2jfmldg"

    func signInWithGoogle() async -> (Bool, String) {
        let redirectURI = "\(googleReversedScheme):/oauth2redirect"
        var comps = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: googleClientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid email profile")
        ]
        guard let authURL = comps.url else {
            return (false, "Không tạo được liên kết đăng nhập Google")
        }

        let callbackURL: URL? = await withCheckedContinuation { cont in
            let session = ASWebAuthenticationSession(url: authURL, callbackURLScheme: googleReversedScheme) { url, _ in
                cont.resume(returning: url)
            }
            session.prefersEphemeralWebBrowserSession = false
            session.presentationContextProvider = GoogleAuthPresentationAnchor.shared
            if !session.start() {
                cont.resume(returning: nil)
            }
        }

        guard let cb = callbackURL,
              let code = URLComponents(url: cb, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "code" })?.value,
              !code.isEmpty else {
            return (false, "Đã huỷ đăng nhập Google")
        }

        // Exchange authorization code for id_token
        guard let tokenURL = URL(string: "https://oauth2.googleapis.com/token") else {
            return (false, "Lỗi URL đổi token Google")
        }
        var req = URLRequest(url: tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let encodedRedirect = redirectURI.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? redirectURI
        req.httpBody = "code=\(code)&client_id=\(googleClientID)&redirect_uri=\(encodedRedirect)&grant_type=authorization_code".data(using: .utf8)

        guard let (tokenData, _) = try? await URLSession.shared.data(for: req),
              let tokenJson = try? JSONSerialization.jsonObject(with: tokenData) as? [String: Any],
              let googleIdToken = tokenJson["id_token"] as? String else {
            return (false, "Không lấy được token từ Google")
        }

        // Sign into Firebase Auth with Google id_token
        let (ok, res) = await postIdentity(endpoint: "accounts:signInWithIdp", body: [
            "postBody": "id_token=\(googleIdToken)&providerId=google.com",
            "requestUri": "http://localhost",
            "returnIdpCredential": true,
            "returnSecureToken": true
        ])
        if !ok {
            let err = (res["error"] as? [String: Any])?["message"] as? String ?? "ERROR"
            return (false, mapAuthError(err))
        }
        let em = (res["email"] as? String) ?? "google-user@dts.local"
        let nm = (res["displayName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (em.split(separator: "@").first.map(String.init) ?? "Kỹ thuật viên")
        if let token = res["idToken"] as? String { UserDefaults.standard.set(token, forKey: "dts_id_token_v1") }
        if let rt = res["refreshToken"] as? String { UserDefaults.standard.set(rt, forKey: "dts_refresh_token_v1") }
        setLoggedIn(DtsAccount(name: nm, email: em))
        return (true, "Đăng nhập Google thành công")
    }
}

final class GoogleAuthPresentationAnchor: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = GoogleAuthPresentationAnchor()
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow }) ?? ASPresentationAnchor()
    }
}
