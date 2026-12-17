import AppKit

enum SisterLook: String, CaseIterable {
    case mochi, gel, plush, gentle, classic

    var title: String {
        switch self {
        case .mochi: return localized("小橘团", "Mochi")
        case .gel: return localized("奶油软胶", "Soft vinyl")
        case .plush: return localized("蜜桃短绒", "Peach plush")
        case .gentle: return localized("圆眼机械", "Round eyes")
        case .classic: return localized("初版机械", "Classic")
        }
    }

    var soft: Bool { self == .mochi || self == .gel || self == .plush }
}

struct MachineLoad: Equatable {
    let cpu: Int?, ram: Int?

    init(cpu: Int?, ram: Int?) {
        func reading(_ n: Int?) -> Int? {
            n.flatMap { (0...100).contains($0) ? $0 : nil }
        }
        self.cpu = reading(cpu)
        self.ram = reading(ram)
    }

    static func percent(_ value: Int?) -> String { value.map { "\($0)%" } ?? "—" }
    var summary: String { localized("本机 CPU \(Self.percent(cpu))，内存 \(Self.percent(ram))", "Mac CPU \(Self.percent(cpu)), RAM \(Self.percent(ram))") }
}
