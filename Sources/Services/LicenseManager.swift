import Foundation

enum LicenseState: Equatable, Sendable {
    case licensed
    case unlicensed
    case gracePeriod(daysLeft: Int)
}

protocol LicenseProviding: Sendable {
    var state: LicenseState { get }
    func activate(key: String) async throws
    func revalidate() async
}

final class DevLicenseProvider: LicenseProviding {
    var state: LicenseState { .licensed }

    func activate(key: String) async throws {}
    func revalidate() async {}
}
