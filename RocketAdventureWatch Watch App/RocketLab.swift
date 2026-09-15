import Foundation

enum RocketUpgrade: String, CaseIterable {
    case hull, laser, shield
    static let maxLevel = 3

    var title: String {
        switch self {
        case .hull: "Hull"
        case .laser: "Laser"
        case .shield: "Shield"
        }
    }
    var detail: String {
        switch self {
        case .hull: "+1 heart"
        case .laser: "Faster auto-fire"
        case .shield: "Faster recharge"
        }
    }
    var symbol: String {
        switch self {
        case .hull: "heart.fill"
        case .laser: "scope"
        case .shield: "shield.fill"
        }
    }
    func price(for level: Int) -> Int? {
        guard (0..<Self.maxLevel).contains(level) else { return nil }
        return (level + 1) * 60
    }
}
