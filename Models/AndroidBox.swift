import Foundation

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
        return (n ?? -1) >= 0 ? n : nil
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
        return Int(ceil(diff / 86_400))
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
        var service: BoxServiceType? = nil

        // 1. Ưu tiên dịch vụ trong ngoặc đơn: VD stv(sakura), itv(nhật)
        if let m = firstMatch(#"\(([^)]+)\)"#, in: low) {
            let inner = m.group1
            if inner.contains("sakura") { service = .sakura }
            else if inner.contains("newhome") || inner.contains("new home") { service = .newhome }
            else if inner.contains("itv") || inner.contains("nhật") || inner.contains("nhat") || inner.contains("japan") { service = .japanese }
            else if inner.contains("quốc tế") || inner.contains("quoc te") || inner.contains("qt") || inner.contains("international") { service = .international }
        }

        // 2. Xác định theo nhãn id <dịch vụ>
        if service == nil {
            if firstMatch(#"\bid\s*sakura\b"#, in: low) != nil { service = .sakura }
            else if firstMatch(#"\bid\s*(?:itv|nhật|nhat|japan)\b"#, in: low) != nil { service = .japanese }
            else if firstMatch(#"\bid\s*newhome\b"#, in: low) != nil { service = .newhome }
        }

        // 3. Từ khóa dịch vụ (itv = truyền hình nhật)
        if service == nil {
            if low.contains("sakura") { service = .sakura }
            else if low.contains("newhome") || low.contains("new home") { service = .newhome }
            else if low.contains("truyền hình nhật") || low.contains("truyen hinh nhat")
                        || firstMatch(#"\bitv\b"#, in: low) != nil
                        || low.contains("nhật") || low.contains("nhat") || low.contains("japan") {
                service = .japanese
            } else if low.contains("quốc tế") || low.contains("quoc te") || low.contains("international") {
                service = .international
            }
        }

        // Xóa cụm mở đầu "kích hoạt dv ..."
        work = replaceRegex(#"kích\s+hoạt\s+(?:dv|dịch\s+vụ)\s+(?:truyền\s+hình\s+(?:quốc\s+tế|nhật)|truyen\s+hinh\s+(?:quoc\s+te|nhat)|\S+(?:\s*\([^)]*\))?)"#, in: work)
        work = replaceRegex(#"truyền\s+hình\s+(?:quốc\s+tế|nhật)|truyen\s+hinh\s+(?:quoc\s+te|nhat)"#, in: work)

        // MAC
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

        // ID dịch vụ trước
        var serviceId = ""
        if let m = firstMatch(#"\bid\s*(?:sakura|itv|nhật|nhat|japan|stv|newhome)\s*[:\-]?\s*([A-Za-z0-9_\-]+)"#, in: work) {
            serviceId = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // ID quốc tế
        var intlId = ""
        if let m = firstMatch(#"\bid\s*(?:quốc\s*tế|quoc\s*te|qt)?\s*[:\-]?\s*([A-Za-z0-9_\-]+)"#, in: work) {
            intlId = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // Email
        var email = ""
        if let m = firstMatch(#"(?:email\s*[:\-]?\s*)?([A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,})"#, in: work) {
            email = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // Hạn sử dụng dạng "còn 74 ngày stv"
        var expiryDays = ""
        let note = ""
        if let m = firstMatch(#"\b(còn\s+\d+\s*ngày(?:\s+(?!tầng|tang|phòng|phong|số|so|ngõ|ngo|ngách|ngach|đường|duong|phố|pho)[A-Za-z0-9À-ỹ]+){0,2})"#, in: work) {
            expiryDays = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        // Phòng / Tầng
        var room = ""
        if let m = firstMatch(#"\b((?:tầng|tang|phòng|phong)\s*[A-Za-z0-9]+|p\.?\s*\d+[A-Za-z]?)"#, in: work) {
            room = m.group1.trimmingCharacters(in: .whitespacesAndNewlines)
            work = work.replacingOccurrences(of: m.full, with: " ")
        }

        let address = replaceRegex(#"\s+"#, in: work).trimmingCharacters(in: CharacterSet(charactersIn: " ,;-"))
        return ParsedActivationMessage(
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
