import Foundation

enum RocketSkin: String, CaseIterable {
    case classic, blue, pink

    var title: String {
        switch self {
        case .classic: "Classic"
        case .blue: "Blue Comet"
        case .pink: "Pink Comet"
        }
    }
    var purchasePrice: Int {
        switch self {
        case .classic: 0
        case .blue: 2_000
        case .pink: 3_000
        }
    }
    var image: String {
        switch self {
        case .classic: "main-rocket"
        case .blue: "blue-small-rocket"
        case .pink: "pink-rocket"
        }
    }
    var flame: String {
        switch self {
        case .classic: "rocket-flames"
        case .blue: "blue-rocket-flames"
        case .pink: "pink-rocket-flames"
        }
    }
    var particles: [String] {
        switch self {
        case .classic: ["flame-particle-small", "flame-particle-large"]
        case .blue: ["blue-flame-small", "blue-flame-large", "blue-flame-dark"]
        case .pink: ["pink-flame-light", "pink-flame-dark"]
        }
    }
}
