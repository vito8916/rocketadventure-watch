import Foundation

enum RocketSkin: String, CaseIterable {
    case classic, blue

    var title: String { self == .classic ? "Classic" : "Blue Comet" }
    var purchasePrice: Int { self == .classic ? 0 : 300 }
    var image: String { self == .classic ? "main-rocket" : "blue-small-rocket" }
    var flame: String { self == .classic ? "rocket-flames" : "blue-rocket-flames" }
    var particles: [String] {
        self == .classic
            ? ["flame-particle-small", "flame-particle-large"]
            : ["blue-flame-small", "blue-flame-large", "blue-flame-dark"]
    }
}
